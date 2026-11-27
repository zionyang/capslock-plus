; 'https://dict.youdao.com/jsonapi_s?doctype=json&jsonversion=4'
; 'q=i%20am%20sorry&le=en&t=7&client=web&sign=d1d46a696e94826a992dccc7592827ea&keyfrom=webdict'

; l = {
;     q: NativeString,
;     le: en,
;     t: (NativeString.length + "webdict".length) % 10,
;     client: "web",
;     sign: ,
;     keyfrom: "webdict"
; }

ydTranslate_cus(ss)
{
    global
    NativeString := Trim(RegExReplace(ss, "\s+", " "))
    showTranslationWindow(NativeString, submitCustomTranslation)
    if NativeString
        SetTimer(ydApi_cus, -1)


}

submitCustomTranslation() {
    ydTranslate_cus(translationEdit.Value)
}

ydApi_cus() {
    global

    signString := NativeString . "webdict"
    tempSign := bcrypt.hash(signString, "MD5")
    ; MsgBox, , , %tempSign%,

    t := Mod(StrLen(NativeString) + StrLen("webdict"), 10)

    n := "web" . NativeString . t . "Mk6hqtUp33DGGtoS63tTJbMUYjRrG1Lu" . tempSign
    sign := bcrypt.hash(n, "MD5")
    ; MsgBox, , , %sign%,


    whr := ComObject("Msxml2.XMLHTTP")
    whr.Open("POST", "https://dict.youdao.com/jsonapi_s?doctype=json&jsonversion=4", False)
    whr.setRequestHeader("Content-Type", "application/x-www-form-urlencoded")
    body := "q=" . UTF8encode(NativeString) . "&le=en&t=" . t . "&client=web&sign=" . sign . "&keyfrom=webdict"
    ; MsgBox,  ,  , %body%,

    try
    {
        whr.Send(body)
    }
    catch
    {
        MsgBoxStr:= lang_yd_errorNoNet
        Goto("setTransText_cus")
    }

    responseStr := whr.ResponseText
    transJson := JSON.Load(responseStr)

    MsgBoxStr := NativeString

    if result := transJson.Get("fanyi", "") {
        MsgBoxStr .= "`r`n`r`n" lang_yd_trans "`r`n`r`n" result.Get("tran", "") "`r`n`r`n"
        Goto("setTransText_cus")
    }
    if dict := transJson.Get("ec", "") {
        word := dict.Get("word", Map())
        for code in ["usphone", "ukphone"]
            if phone := word.Get(code, "")
                MsgBoxStr .= "      [" phone "] "
        MsgBoxStr .= "`r`n`r`n" lang_yd_trans "`r`n`r`n"
        for index, result in dict.Get("web_trans", [])
            MsgBoxStr .= (index > 1 ? " `; " : "") result

        if phrases := transJson.Get("phrs", "") {
            MsgBoxStr .= "`r`n`r`n" lang_yd_phrase "`r`n`r`n"
            for entry in phrases.Get("phrs", [])
                MsgBoxStr .= entry.Get("headword", "") ": " entry.Get("translation", "") "`r`n`r`n"
        }
        Goto("setTransText_cus")
    }


    MsgBoxStr := lang_yd_errorNoResults

    setTransText_cus:
    ControlSetText(MsgBoxStr, transEditHwnd)
    ControlFocus(transEditHwnd)
    return
}
