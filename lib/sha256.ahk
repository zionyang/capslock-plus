; Modified by zionyang for the CapsLock+ v2 fork on 2026-11-27, 2026-12-04.
; Based on AHK_CNG by jNizM (https://github.com/jNizM/AHK_CNG).
; See THIRD-PARTY-NOTICES.md for the source revision and license history.
class bcrypt {
    static hash(text, algorithm, encoding := "UTF-8") {
        this.Check(DllCall("bcrypt\BCryptOpenAlgorithmProvider",
            "Ptr*", &provider := 0, "WStr", algorithm, "Ptr", 0, "UInt", 0, "Int"))
        try {
            object := Buffer(this.Property(provider, "ObjectLength"), 0)
            digest := Buffer(this.Property(provider, "HashDigestLength"), 0)
            this.Check(DllCall("bcrypt\BCryptCreateHash", "Ptr", provider, "Ptr*", &hash := 0,
                "Ptr", object, "UInt", object.Size, "Ptr", 0, "UInt", 0, "UInt", 0, "Int"))
            try {
                input := Buffer(StrPut(text, encoding))
                count := StrPut(text, input, encoding) - (encoding = "UTF-16" || encoding = "CP1200" ? 2 : 1)
                this.Check(DllCall("bcrypt\BCryptHashData", "Ptr", hash,
                    "Ptr", input, "UInt", count, "UInt", 0, "Int"))
                this.Check(DllCall("bcrypt\BCryptFinishHash", "Ptr", hash,
                    "Ptr", digest, "UInt", digest.Size, "UInt", 0, "Int"))
                result := ""
                Loop digest.Size
                    result .= Format("{:02x}", NumGet(digest, A_Index - 1, "UChar"))
                return result
            } finally DllCall("bcrypt\BCryptDestroyHash", "Ptr", hash)
        } finally DllCall("bcrypt\BCryptCloseAlgorithmProvider", "Ptr", provider, "UInt", 0)
    }

    static Property(handle, name) {
        this.Check(DllCall("bcrypt\BCryptGetProperty", "Ptr", handle, "WStr", name,
            "UInt*", &value := 0, "UInt", 4, "UInt*", &size := 0, "UInt", 0, "Int"))
        return value
    }

    static Check(status) {
        if status != 0
            throw Error(Format("BCrypt returned 0x{:08X}", status & 0xFFFFFFFF))
    }
}
