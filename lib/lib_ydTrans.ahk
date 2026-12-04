; Modified by zionyang for the CapsLock+ v2 fork on 2026-11-27, 2026-12-04.
/*
有道翻译
*/

#Include %A_ScriptDir%\lib\lib_json.ahk
#Include %A_ScriptDir%\lib\sha256.ahk


youdaoApiInit() {
    global appID, appKey, youdaoApiString
    settings := CLSets["TTranslate"]
    appID := settings["appPaidID"]
    appKey := settings["appPaidKey"]
    youdaoApiString := appID != "" && appKey != "" && settings["apiType"] != 0
        ? "https://openapi.youdao.com/api?signType=v3&from=auto&to=auto&appKey=" appID
        : ""
}

setTransGuiActive() {
    if transGuiHwnd && DllCall("IsWindowVisible", "Ptr", transGuiHwnd, "Int")
        WinActivate(transGuiHwnd)
}

ydTranslate(ss) {
    global NativeString
    if youdaoApiString = "" {
        MsgBox(lang_yd_free_key_unavailable_warning)
        return
    }
    NativeString := Trim(RegExReplace(ss, "\s", " "))
    showTranslation()
}

showTranslation() {
    showTranslationWindow(NativeString, translationSubmit)
    if NativeString
        SetTimer(ydApi, -1)
}

showTranslationWindow(text, submit) {
    global translationGui, translationEdit, transGuiHwnd, transEditHwnd
    if !translationGui {
        translationGui := Gui("+AlwaysOnTop +Caption +SysMenu -Theme +ToolWindow", lang_yd_name)
        translationGui.BackColor := "FFFFFF"
        translationGui.SetFont("s10 w400", "Microsoft YaHei UI")
        translationGui.AddButton("x-40 y-40 Default", "OK").OnEvent("Click", translationAccepted)
        translationEdit := translationGui.AddEdit("x-2 y0 w504 h405 -WantReturn -VScroll")
        translationGui.OnEvent("Close", translationClosed)
        translationGui.OnEvent("Escape", translationClosed)
        transGuiHwnd := translationGui.Hwnd
        transEditHwnd := translationEdit.Hwnd
        WinSetTransColor("FFFFFF 210", transGuiHwnd)
    }
    global translationSubmitHandler := submit
    translationEdit.Value := text ? lang_yd_translating : ""
    translationGui.Show("Center w500 h402")
    translationEdit.Focus()
}

translationAccepted(*) {
    translationSubmitHandler()
}

translationClosed(gui, *) {
    gui.Hide()
    return true
}

ydApi() {
    if youdaoApiString = "" {
        showTranslationResult(lang_yd_needKey)
        return
    }

    text := NativeString
    try {
        timestamp := DateDiff(A_NowUTC, 19700101000000, "Seconds")
        salt := CreateUUID()
        sign := youdaoV3Sign(text, appID, salt, timestamp, appKey)
        sendStr := youdaoApiString . "&salt=" . salt . "&curtime=" . timestamp . "&sign=" . sign . "&q=" . UTF8encode(text)
        request := ComObject("Msxml2.XMLHTTP")
        request.Open("GET", sendStr, false)
        request.Send()
        raw := request.ResponseText
    } catch Error {
        showTranslationResult(lang_yd_errorNoNet)
        return
    }

    try result := formatYoudaoResponse(raw, text)
    catch Error
        result := lang_yd_errorNoResults
    showTranslationResult(result)
}

youdaoV3Sign(text, appID, salt, timestamp, appKey) {
    length := StrLen(text)
    signedText := length > 20 ? SubStr(text, 1, 10) . length . SubStr(text, -10) : text
    return bcrypt.hash(appID . signedText . salt . timestamp . appKey, "SHA256")
}

formatYoudaoResponse(raw, source) {
    response := JSON.Load(raw)
    if !(response is Map)
        return lang_yd_errorNoResults

    errorCode := response.Get("errorCode", 0)
    if errorCode != 0 && errorCode != "" {
        switch String(errorCode) {
            case "10": return lang_yd_errorTooLong
            case "11": return lang_yd_errorNoResults
            case "20": return lang_yd_errorTextTooLong
            case "30": return lang_yd_errorCantTrans
            case "40": return lang_yd_errorLangType
            case "50", "202": return lang_yd_errorKeyInvalid
            case "60": return lang_yd_errorSpendingLimit
            case "70": return lang_yd_errorNoFunds
            default: return lang_yd_errorNoResults
        }
    }

    result := response.Get("query", source) . "`t"
    basic := response.Get("basic", "")
    if basic is Map && (phonetic := basic.Get("phonetic", ""))
        result .= "[" phonetic "] "

    result .= "`r`n`r`n" lang_yd_trans "`r`n"
    for index, line in response.Get("translation", [])
        result .= (index > 1 ? " `; " : "") line

    result .= "`r`n`r`n" lang_yd_dict "`r`n"
    if basic is Map
        for index, line in basic.Get("explains", [])
            result .= (index > 1 ? "`r`n" : "") line

    result .= "`r`n`r`n" lang_yd_phrase "`r`n"
    for index, entry in response.Get("web", []) {
        result .= (index > 1 ? "`r`n" : "") entry.Get("key", "") . "  "
        for part, line in entry.Get("value", [])
            result .= (part > 1 ? " `; " : "") line
    }
    return result
}

showTranslationResult(text) {
    translationEdit.Value := text
    translationEdit.Focus()
}

translationSubmit(*) {
    ydTranslate(translationEdit.Value)
}

CreateUUID() {
    uuid := Buffer(16, 0)
    status := DllCall("rpcrt4\UuidCreate", "Ptr", uuid, "UInt")
    if status != 0 && status != 1824
        return ""
    if DllCall("rpcrt4\UuidToStringW", "Ptr", uuid, "Ptr*", &str := 0, "UInt")
        return ""
    try return StrGet(str, "UTF-16")
    finally DllCall("rpcrt4\RpcStringFreeW", "Ptr*", &str)
}
