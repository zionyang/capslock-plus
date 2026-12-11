; Modified by zionyang for the CapsLock+ v2 fork on 2026-11-27, 2026-12-02, 2026-12-04.
; Compatibility alias for the old custom translation hotkey.
; Online translation now uses the paid Youdao API configured in
; [TTranslate]. The obsolete free endpoint and its embedded key were removed.

keyFunc_translate_cus() {
    keyFunc_translate()
}

ydTranslate_cus(text) {
    ydTranslate(text)
}

submitCustomTranslation() {
    ydTranslate_cus(translationEdit.Value)
}

formatCustomYoudaoResponse(raw, source) {
    response := JSON.Load(raw)
    if !(response is Map)
        return lang_yd_errorNoResults

    result := source
    if translated := response.Get("fanyi", "") {
        result .= "`r`n`r`n" lang_yd_trans "`r`n`r`n" translated.Get("tran", "")
        return result
    }

    if dictionary := response.Get("ec", "") {
        word := dictionary.Get("word", Map())
        for code in ["usphone", "ukphone"]
            if phone := word.Get(code, "")
                result .= "      [" phone "] "
        result .= "`r`n`r`n" lang_yd_trans "`r`n`r`n"
        for index, line in dictionary.Get("web_trans", [])
            result .= (index > 1 ? " `; " : "") line

        if phrases := response.Get("phrs", "") {
            result .= "`r`n`r`n" lang_yd_phrase "`r`n`r`n"
            for entry in phrases.Get("phrs", [])
                result .= entry.Get("headword", "") ": " entry.Get("translation", "") "`r`n`r`n"
        }
        return result
    }

    return lang_yd_errorNoResults
}
