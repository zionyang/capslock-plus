; Modified by zionyang for the CapsLock+ v2 fork on 2026-11-27, 2026-12-04.
; SPDX-License-Identifier: GPL-2.0-only
; New implementation for this fork using Windows CryptHashCertificate2 (2026-12-04).
class bcrypt {
    static hash(text, algorithm, encoding := "UTF-8") {
        bytes := Buffer(StrPut(text, encoding))
        written := StrPut(text, bytes, encoding)
        terminatorSize := (encoding = "UTF-16" || encoding = "CP1200") ? 2 : 1
        byteCount := written - terminatorSize

        ; Request the digest size for this algorithm, then hash the encoded bytes.
        if !DllCall("Crypt32\CryptHashCertificate2", "WStr", algorithm, "UInt", 0, "Ptr", 0,
            "Ptr", bytes, "UInt", byteCount, "Ptr", 0, "UInt*", &size := 0, "Int")
            throw OSError(A_LastError, "CryptHashCertificate2")
        digest := Buffer(size)
        if !DllCall("Crypt32\CryptHashCertificate2", "WStr", algorithm, "UInt", 0, "Ptr", 0,
            "Ptr", bytes, "UInt", byteCount, "Ptr", digest, "UInt*", &size, "Int")
            throw OSError(A_LastError, "CryptHashCertificate2")

        hex := ""
        Loop size
            hex .= Format("{:02x}", NumGet(digest, A_Index - 1, "UChar"))
        return hex
    }
}
