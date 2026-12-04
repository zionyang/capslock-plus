; SPDX-License-Identifier: GPL-2.0-only
; Written for the CapsLock+ v2 fork, 2026-12-04.
SystemCursor(mode := 1) {
    static scheme := 0
    previous := A_IsCritical
    Critical("On")
    try {
        if !scheme {
            scheme := SystemCursorScheme()
            OnExit(ObjBindMethod(scheme, "RestoreOnExit"))
        }
        toggling := mode = -1 || mode = "T" || mode = "Toggle"
        hide := toggling ? !scheme.hidden : (mode = 0 || mode = "Off")
        scheme.hidden := true  ; Keep restoration available even after a partial failure.
        try scheme.Install(hide)
        catch as err {
            if hide {
                scheme.Install(false)
                scheme.hidden := false
            }
            throw err
        }
        scheme.hidden := hide
    } finally Critical(previous)
}

class SystemCursorScheme {
    hidden := false
    originals := Map()

    __New() {
        ; OCR_NORMAL through OCR_UP, then the nine Windows sizing and action roles.
        for role in [32512, 32513, 32514, 32515, 32516, 32642, 32643, 32644, 32645, 32646, 32648, 32649, 32650] {
            shared := DllCall("User32\LoadCursorW", "Ptr", 0, "Ptr", role, "Ptr")
            if !shared
                throw OSError(A_LastError, "LoadCursorW")
            this.originals[role] := this.Duplicate(shared)
        }
    }

    Install(hide) {
        failure := 0
        for role, original in this.originals {
            try {
                cursor := hide ? this.TransparentCursor() : this.Duplicate(original)
                ; Windows takes ownership of the handle on success.
                if !DllCall("User32\SetSystemCursor", "Ptr", cursor, "UInt", role) {
                    err := OSError(A_LastError, "SetSystemCursor", "role " role)
                    DllCall("User32\DestroyCursor", "Ptr", cursor)
                    throw err
                }
            } catch as err {
                if hide
                    throw err
                failure := err  ; Restore the other roles before reporting the failure.
            }
        }
        if failure
            throw failure
    }

    Duplicate(handle) {
        copy := DllCall("User32\CopyImage", "Ptr", handle, "UInt", 2, "Int", 0, "Int", 0, "UInt", 0, "Ptr")
        if !copy
            throw OSError(A_LastError, "CopyImage")
        return copy
    }

    TransparentCursor() {
        ; An RT_CURSOR resource starts with a hotspot and a monochrome DIB.
        ; The 32x32 XOR plane is zero and the AND plane is all ones.
        static resource := Buffer(4 + 40 + 8 + 128 + 128, 0)
        static initialized := false
        if !initialized {
            NumPut("UInt", 40, "Int", 32, "Int", 64, "UShort", 1, "UShort", 1, resource, 4)
            NumPut("UInt", 0xFFFFFF, resource, 48)  ; Second palette entry is white.
            DllCall("ntdll\RtlFillMemory", "Ptr", resource.Ptr + 180, "UPtr", 128, "UChar", 255)
            initialized := true
        }
        cursor := DllCall("User32\CreateIconFromResourceEx", "Ptr", resource, "UInt", resource.Size,
            "Int", false, "UInt", 0x30000, "Int", 32, "Int", 32, "UInt", 0, "Ptr")
        if !cursor
            throw OSError(A_LastError, "CreateIconFromResourceEx")
        return cursor
    }

    RestoreOnExit(*) {
        if this.hidden
            this.Install(false)
        return 0
    }

    __Delete() {
        for role, handle in this.originals
            DllCall("User32\DestroyCursor", "Ptr", handle)
    }
}
