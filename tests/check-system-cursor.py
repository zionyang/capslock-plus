# SPDX-License-Identifier: GPL-2.0-only
"""Opt-in Windows integration test. Briefly changes the 13 system pointers in this session."""
import argparse
import ctypes as c
from ctypes import wintypes as w
from contextlib import ExitStack
import hashlib
import os
from pathlib import Path
from queue import Queue
import struct
import subprocess
import tempfile
import threading
import winreg


def api(dll, name, result, *args):
    fn = getattr(dll, name)
    fn.argtypes, fn.restype = args, result
    return fn


user = c.WinDLL("user32", use_last_error=True)
gdi = c.WinDLL("gdi32", use_last_error=True)
load = api(user, "LoadCursorW", w.HANDLE, w.HANDLE, w.HANDLE)
load_file = api(user, "LoadImageW", w.HANDLE, w.HANDLE, w.LPCWSTR, w.UINT, c.c_int, c.c_int, w.UINT)
set_dpi = api(user, "SetThreadDpiAwarenessContext", w.HANDLE, w.HANDLE)
metric = api(user, "GetSystemMetrics", c.c_int, c.c_int)
copy = api(user, "CopyImage", w.HANDLE, w.HANDLE, w.UINT, c.c_int, c.c_int, w.UINT)
destroy = api(user, "DestroyCursor", w.BOOL, w.HANDLE)
install = api(user, "SetSystemCursor", w.BOOL, w.HANDLE, w.DWORD)
system_parameters = api(user, "SystemParametersInfoW", w.BOOL, w.UINT, w.UINT, w.LPVOID, w.UINT)
draw = api(user, "DrawIconEx", w.BOOL, w.HDC, c.c_int, c.c_int, w.HANDLE,
           c.c_int, c.c_int, w.UINT, w.HBRUSH, w.UINT)
create_dc = api(gdi, "CreateCompatibleDC", w.HDC, w.HDC)
delete_dc = api(gdi, "DeleteDC", w.BOOL, w.HDC)
create_dib = api(gdi, "CreateDIBSection", w.HBITMAP, w.HDC, c.c_void_p, w.UINT,
                 c.POINTER(c.c_void_p), w.HANDLE, w.DWORD)
select = api(gdi, "SelectObject", w.HANDLE, w.HDC, w.HANDLE)
delete = api(gdi, "DeleteObject", w.BOOL, w.HANDLE)
flush = api(gdi, "GdiFlush", w.BOOL)
roles = (32512, 32513, 32514, 32515, 32516, 32642, 32643, 32644, 32645, 32646, 32648, 32649, 32650)
names = dict(zip(roles, ("Arrow", "IBeam", "Wait", "Crosshair", "UpArrow", "SizeNWSE", "SizeNESW",
                         "SizeWE", "SizeNS", "SizeAll", "No", "Hand", "AppStarting")))


class IconInfo(c.Structure):
    _fields_ = [("icon", w.BOOL), ("x", w.DWORD), ("y", w.DWORD), ("mask", w.HBITMAP), ("color", w.HBITMAP)]


icon_info = api(user, "GetIconInfo", w.BOOL, w.HANDLE, c.POINTER(IconInfo))


def hotspot(cursor):
    info = IconInfo()
    checked(icon_info(cursor, c.byref(info)))
    for bitmap in (info.mask, info.color):
        if bitmap:
            delete(bitmap)
    return info.x, info.y


def checked(value):
    if not value:
        raise c.WinError(c.get_last_error())
    return value


def renderer(resources):
    # Draw on black and white. A fully transparent pointer leaves both surfaces intact.
    side = 64
    dc = checked(create_dc(None))
    resources.callback(delete_dc, dc)
    info = struct.pack("<IiiHHIIiiII", 40, side, -side, 1, 32, 0, 0, 0, 0, 0, 0)
    pixels = c.c_void_p()
    bitmap = checked(create_dib(dc, info, 0, c.byref(pixels), None, 0))
    resources.callback(delete, bitmap)
    resources.callback(select, dc, checked(select(dc, bitmap)))

    def image(cursor, frame=0):
        digest = hashlib.sha256()
        for background in (0, 255):
            c.memset(pixels, background, side * side * 4)
            if cursor:
                checked(draw(dc, 0, 0, cursor, side, side, frame, None, 3))  # DI_NORMAL
            checked(flush())
            raw = c.string_at(pixels, side * side * 4)
            for channel in range(3):  # GDI reserves the fourth byte.
                digest.update(raw[channel::4])
        return digest.digest()
    return image


WORKER = r'''
#Requires AutoHotkey v2.0
#SingleInstance Off
#NoTrayIcon
FileAppend("ready" Chr(10), "*")
Loop {
    commandFile := A_ScriptDir "\step-" A_Index
    while !FileExist(commandFile)
        Sleep(5)
    command := FileRead(commandFile, "UTF-8")
    switch command {
        case "default": SystemCursor()
        case "0", "1", "-1": SystemCursor(Integer(command))
        case "exit": ExitApp(0)
        default: SystemCursor(command)
    }
    FileAppend("ok" Chr(10), "*")
}
ExitApp(0)
'''


def run(interpreter, implementation, resources, legacy):
    resources.callback(set_dpi, checked(set_dpi(-4)))  # Per-monitor DPI awareness v2.
    image = renderer(resources)
    blank = image(None)

    def appearance(cursor):
        frames = [image(cursor)]
        # Static cursors ignore the frame index. Animations reject out-of-range steps.
        try:
            if image(cursor, 65535) != frames[0]:
                raise RuntimeError("Cannot verify an animation of this length")
        except OSError as err:
            if err.winerror != 87:
                raise
            for frame in range(1, 65536):
                try:
                    frames.append(image(cursor, frame))
                except OSError as end:
                    if end.winerror == 87:
                        break
                    raise
        return hotspot(cursor), frames

    originals, visible = {}, {}
    def release_backups():
        for handle in originals.values():
            destroy(handle)
    resources.callback(release_backups)
    for role in roles:
        shared = checked(load(None, role))
        visible[role] = appearance(shared)
        if visible[role][1][0] == blank:
            raise RuntimeError(f"Role {role} already appears hidden")
        originals[role] = checked(copy(shared, 2, 0, 0, 0))
        if appearance(originals[role]) != visible[role]:
            # CopyImage only retains frame zero of an animated system cursor.
            with winreg.OpenKey(winreg.HKEY_CURRENT_USER, r"Control Panel\Cursors") as key:
                path = os.path.expandvars(winreg.QueryValueEx(key, names[role])[0])
            destroy(originals.pop(role))
            originals[role] = checked(load_file(None, path, 2, metric(13), metric(14), 0x10))
            if appearance(originals[role]) != visible[role]:
                raise RuntimeError(f"Cannot back up role {role} exactly; stopping before any change")

    def different(hidden, snapshot=False):
        wrong = []
        for role in roles:
            handle = checked(load(None, role))
            if hidden:
                matches = image(handle) == blank and image(handle, 1) == blank
            elif snapshot:
                position, frames = visible[role]
                matches = appearance(handle) == (position, frames[:1])
            else:
                matches = appearance(handle) == visible[role]
            if not matches:
                wrong.append(role)
        return wrong

    temp = Path(resources.enter_context(tempfile.TemporaryDirectory()))
    worker = temp / "worker.ahk"
    include = str(implementation.resolve()).replace(chr(96), chr(96) * 2)
    worker.write_text(WORKER + f'\n#Include "{include}"\n', encoding="utf-8-sig")
    proc = subprocess.Popen([str(interpreter), "/ErrorStdOut=UTF-8", str(worker)], stdin=subprocess.DEVNULL,
                            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, encoding="utf-8",
                            creationflags=subprocess.CREATE_NO_WINDOW)
    replies = Queue()

    def read_replies():
        for line in proc.stdout:
            replies.put(line.strip().lstrip("\ufeff"))
        replies.put("<EOF>")
    threading.Thread(target=read_replies, daemon=True).start()

    def expect(value):
        reply = replies.get(timeout=3)
        if reply != value:
            raise RuntimeError(f"Expected {value}, got {reply}")

    sequence = 0
    def send(command):
        nonlocal sequence
        sequence += 1
        pending = temp / "pending"
        pending.write_text(command, encoding="ascii")
        pending.replace(temp / f"step-{sequence}")

    try:
        expect("ready")
        steps = [("default", False), ("0", True), ("0", True), ("default", False), ("1", False),
                 ("Off", True), ("t", False), ("Toggle", True), ("-1", False),
                 ("-1", True), ("ToGgLe", False), ("T", True), ("On", False)]
        for command, hidden in steps:
            send(command)
            expect("ok")
            wrong = different(hidden, snapshot=True)
            if wrong:
                raise RuntimeError(f"{command} expected hidden={hidden}, wrong roles: {wrong}")
        if not legacy:
            send("Off")
            expect("ok")
            if different(True):
                raise RuntimeError("Failed to hide before exit")
        send("exit")
        if proc.wait(timeout=3):
            raise RuntimeError("Cursor worker failed")
        if legacy:
            print("Legacy differences after showing (all frames):", different(False))
        elif different(False, snapshot=True):
            raise RuntimeError("Exiting while hidden failed to restore the visible cursors")
    finally:
        # This process owns independent backups. It can recover even if the AHK worker hangs or dies.
        if proc.poll() is None:
            proc.kill()
            proc.wait(timeout=3)
        proc.stdout.close()
        for role in different(False):
            if install(originals[role], role):
                originals.pop(role)  # Windows consumed the backup handle.
        wrong = different(False)
        if wrong:
            checked(system_parameters(0x57, 0, None, 0))  # SPI_SETCURSORS
            wrong = different(False)
        if wrong:
            raise RuntimeError(f"Failed to restore the original cursor images: {wrong}")
    animated = {names[r]: len(frames) for r, (_, frames) in visible.items() if len(frames) > 1}
    print(f"{len(steps)} transitions x {len(roles)} roles verified; restored hotspots and frames: {animated}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--live", required=True, action="store_true", help="allow temporary system cursor changes")
    parser.add_argument("interpreter", type=Path)
    parser.add_argument("--historical", action="store_true",
                        help="run the historical implementation, which has no exit handler")
    parser.add_argument("--implementation", type=Path,
                        default=Path(__file__).resolve().parents[1] / "lib/lib_systemCursor.ahk")
    args = parser.parse_args()
    with ExitStack() as resources:
        run(args.interpreter, args.implementation, resources, args.historical)
