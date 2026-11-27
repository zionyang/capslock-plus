checkExtensionMigration() {
    check(obj.documentMode = 11, "MSHTML document selects IE11 mode")
    check(eval("sqrt(81) + 1") = "10", "MSHTML built-in math")
    check(eval("average(1, 2, 3, 4)") = "2.5", "Bundled JavaScript loaded through the INI")
    check(clCalculate("0.1+0.2", &result, 0, 1) = "0.1+0.2=0.3" && result = "0.3",
        "Math Board floating-point display")
    check(clCalculate("total: 4*5=", &result, 1) = "total: 4*5=20",
        "CapsLock+Tab trailing expression")
    selectedScript := strSelected2Script("哈`n.repeat(3)")
    selectedResult := eval(selectedScript)
    check(RTrim(StrReplace(selectedResult, "`r"), "`n") = "哈`n哈`n哈",
        "Selected text passed to bundled JavaScript")
    checkJsReload()

    parsed := JSON.Load('{"value":[true,false,null,-2,2.5e-2,"\u4E2D\uD83D\uDE00","a\n\"b"],"keys":{"a":1,"A":2}}')
    values := parsed["value"]
    check(values.Length = 7 && values[1] = 1 && values[2] = 0 && values[3] = "" && values[4] = -2
        && values[5] == "2.5e-2" && values[6] == "中😀" && values[7] == 'a`n"b'
        && parsed["keys"].Count = 2, "JSON Unicode, escaping, types and case-sensitive keys")
    for invalid in ["", "[1,]", "[]x", '"\u123q"', "01"] {
        rejected := false
        try JSON.Load(invalid)
        catch ValueError
            rejected := true
        check(rejected, "Rejected invalid JSON: " invalid)
    }

    check(bcrypt.hash("abc", "SHA256") = "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad",
        "SHA256 known answer")
    check(bcrypt.hash("中文😀", "MD5") = "972d80f0bb04f9c49f75661a4aeb2df1", "MD5 UTF-8 known answer")
    check(bcrypt.hash("中文😀", "SHA256", "UTF-16") = "c147d9d65fee2e1d07d3343a4080c4c5e9ab65defcf6e7ef46d741cee178b866",
        "SHA256 UTF-16 known answer")
    check(RegExMatch(CreateUUID(), "i)^[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}$"), "Translation UUID")
    checkTranslationWindow()
}

checkJsReload() {
    options := CLSets["Global"]
    original := options["loadScript"]
    FileAppend('function migrationFixture() { return "加载成功"; }', "loadScript\migrationFixture.js", "UTF-8")
    options["loadScript"] := "scriptDemo.js, migrationFixture.js"
    try {
        jsEval_init()
        check(eval("average(1, 2, 3)") = "2" && eval("migrationFixture()") = "加载成功",
            "Bundled and user JavaScript loaded together after reinitialization")
    } finally options["loadScript"] := original
}

checkTranslationWindow() {
    check(youdaoApiString = "", "Default translation settings must not enable a request")
    paid := formatYoudaoResponse('{"errorCode":"0","query":"hello","basic":{"phonetic":"həˈləʊ","explains":["解释"]},"translation":["你好","您好"],"web":[{"key":"hello","value":["问候"]}]}', "")
    check(InStr(paid, "hello`t[həˈləʊ]") && InStr(paid, "你好 `; 您好")
        && InStr(paid, "解释") && InStr(paid, "hello  问候"), "Paid translation response fields")
    check(formatYoudaoResponse('{"errorCode":202}', "") = lang_yd_errorKeyInvalid, "Localized API error code")
    check(formatYoudaoResponse('{"query":"hello","basic":null,"translation":["你好"]}', "") != lang_yd_errorNoResults,
        "Optional dictionary details")
    custom := formatCustomYoudaoResponse('{"ec":{"word":{"usphone":"test"},"web_trans":["测试"]},"phrs":{"phrs":[{"headword":"a test","translation":"一次测试"}]}}', "test")
    check(InStr(custom, "test      [test]") && InStr(custom, "a test: 一次测试"), "Bundled custom response fields")
    check(InStr(formatCustomYoudaoResponse('{"fanyi":{"tran":"你好"}}', "hello"), "你好"), "Custom sentence translation")

    submitted := ""
    showTranslationWindow("local input", (*) => submitted := translationEdit.Value)
    try {
        check(DllCall("IsWindowVisible", "Ptr", transGuiHwnd, "Int"), "Translation window is visible")
        check(translationEdit.Value = lang_yd_translating, "Local translation window placeholder")
        translationEdit.Value := "edited input"
        translationAccepted()
        check(submitted = "edited input", "Translation window submit dispatch")
        showTranslationResult(paid)
        check(InStr(translationEdit.Value, "你好"), "Formatted response shown in the translation window")
        ydApi()
        check(translationEdit.Value = lang_yd_needKey, "Missing credentials remain local")
    } finally translationClosed(translationGui)
    check(!DllCall("IsWindowVisible", "Ptr", transGuiHwnd, "Int"), "Translation window hides on close")
}
