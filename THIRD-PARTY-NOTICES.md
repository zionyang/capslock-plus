# Third-party notices

CapsLock+ by Junkai Chen and Capslock++, the AutoHotkey v2 fork by zionyang, are distributed under the [GNU General Public License, version 2](LICENSE). The fork replaced the original icon on 2026-12-03.

## Hash implementation

On 2026-12-04 this fork replaced the AHK_CNG-based hash implementation. The new `lib/sha256.ahk` is project code licensed under GPL-2.0-only and calls the Windows system function `CryptHashCertificate2`. [Microsoft API reference](https://learn.microsoft.com/en-us/windows/win32/api/wincrypt/nf-wincrypt-crypthashcertificate2)

Earlier builds used code derived from jNizM's June 2020 AHK_CNG class. The license for that revision remains unconfirmed. [Original class](https://github.com/jNizM/AHK_CNG/blob/3492a4c065c8526a638fa297f96056df13029885/src/hash/class/class_bcrypt.ahk) · [MIT license added in October 2021](https://github.com/jNizM/AHK_CNG/commit/1bb19dda2596a0d39c722dd204c597f081ec38aa)

## System cursors

On 2026-12-04 this fork replaced the forum-derived cursor routine with project code licensed under GPL-2.0-only. `lib/lib_systemCursor.ahk` uses Windows cursor resources and installs private handles for the standard pointer roles. [SetSystemCursor](https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-setsystemcursor) · [CreateIconFromResourceEx](https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-createiconfromresourceex)

## AutoHotkey-JSON by cocobelgica

`lib/lib_json.ahk` retains the author's WTFPL notice and identifies the original JSON.ahk v2.1.3. [Original file and license notice](https://github.com/cocobelgica/AutoHotkey-JSON/blob/master/JSON.ahk)

## AutoHotkey runtime

The EXE contains the AutoHotkey interpreter. The distribution includes its full source archive and `AutoHotkey-LICENSE.txt`, the interpreter's original license file with its component notices. [AutoHotkey v2.0.22 source](https://github.com/AutoHotkey/AutoHotkey/tree/634c49a7e9429ab976166ff5ca5ecaafc44adade)
