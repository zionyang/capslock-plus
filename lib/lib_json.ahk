; Modified by zionyang for the CapsLock+ v2 fork on 2026-11-27, 2026-12-04.
/**
 * Lib: JSON.ahk
 *     JSON lib for AutoHotkey.
 * Adapted from JSON.ahk v2.1.3 (2016-04-18) for AutoHotkey v2.
 * License:
 *     WTFPL [http://wtfpl.net/]
 * Installation:
 *     Use #Include JSON.ahk or copy into a function library folder and then
 *     use #Include <JSON>
 * Links:
 *     GitHub:     - https://github.com/cocobelgica/AutoHotkey-JSON
 *     Forum Topic - http://goo.gl/r0zI8t
 *     Email:      - cocobelgica <at> gmail <dot> com
 */

; The translation modules use only the parser.
class JSON {
    static Load(text) {
        pos := 1
        value := this.ReadValue(text, &pos, 0)
        this.SkipSpace(text, &pos)
        if pos <= StrLen(text)
            throw ValueError("Extra JSON data at position " pos)
        return value
    }

    static SkipSpace(text, &pos) {
        while pos <= StrLen(text) && InStr(" `t`r`n", SubStr(text, pos, 1))
            pos++
    }

    static ReadValue(text, &pos, depth) {
        if depth > 256
            throw ValueError("JSON nesting exceeds 256 levels")
        this.SkipSpace(text, &pos)
        ch := SubStr(text, pos, 1)
        if ch = '"' {
            pos++
            return this.ReadString(text, &pos)
        }
        if ch = "[" || ch = "{" {
            isArray := ch = "["
            collection := isArray ? [] : Map()
            end := isArray ? "]" : "}"
            pos++
            this.SkipSpace(text, &pos)
            if SubStr(text, pos, 1) = end {
                pos++
                return collection
            }
            Loop {
                if isArray {
                    collection.Push(this.ReadValue(text, &pos, depth + 1))
                } else {
                    if SubStr(text, pos++, 1) != '"'
                        throw ValueError("Expected JSON key at position " (pos - 1))
                    key := this.ReadString(text, &pos)
                    this.SkipSpace(text, &pos)
                    if SubStr(text, pos++, 1) != ":"
                        throw ValueError("Expected JSON colon at position " (pos - 1))
                    collection[key] := this.ReadValue(text, &pos, depth + 1)
                }
                this.SkipSpace(text, &pos)
                delimiter := SubStr(text, pos++, 1)
                if delimiter = end
                    return collection
                if delimiter != ","
                    throw ValueError("Expected JSON delimiter at position " (pos - 1))
                this.SkipSpace(text, &pos)
            }
        }
        if RegExMatch(text, "\G(?:true|false|null|-?(?:0|[1-9]\d*)(?:\.\d+)?(?:[eE][+-]?\d+)?)", &token, pos) {
            raw := token[0]
            pos += StrLen(raw)
            switch raw {
                case "true": return 1
                case "false": return 0
                case "null": return ""
                default: return IsInteger(raw) ? Integer(raw) : raw
            }
        }
        throw ValueError("Invalid JSON value at position " pos)
    }

    static ReadString(text, &pos) {
        static escapes := Map('"', '"', "\", "\", "/", "/", "b", Chr(8), "f", Chr(12), "n", "`n", "r", "`r", "t", "`t")
        result := ""
        while pos <= StrLen(text) {
            ch := SubStr(text, pos++, 1)
            if ch = '"'
                return result
            if ch = "\" {
                code := SubStr(text, pos++, 1)
                if code = "u" {
                    hex := SubStr(text, pos, 4)
                    if !RegExMatch(hex, "^[0-9A-Fa-f]{4}$")
                        throw ValueError("Invalid JSON Unicode escape at position " pos)
                    result .= Chr(Integer("0x" hex))
                    pos += 4
                } else if escapes.Has(code) {
                    result .= escapes[code]
                } else {
                    throw ValueError("Invalid JSON escape at position " (pos - 1))
                }
            } else {
                if Ord(ch) < 32
                    throw ValueError("Unescaped control character in JSON string")
                result .= ch
            }
        }
        throw ValueError("Unterminated JSON string")
    }
}
