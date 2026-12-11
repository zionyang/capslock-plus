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
    checkYoudaoSignatures()
    check(RegExMatch(CreateUUID(), "i)^[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}$"), "Translation UUID")
    checkTranslationWindow()
}

checkYoudaoSignatures() {
    ; Expected lowercase digests checked against the previous v2 build and Python hashlib.
    cases := [
        ["", "d933365a0a1e2ebd91eb1c03791d22084e5f5e5da2b3514d8c20523d1dd9d79f"],
        ["中文😀", "30442750ed5d2c81b14940219fe9a33ff2db1cae8aa2e7a337a809e0579c296a"],
        ["12345678901234567890", "b8c17ad6fdbdf8ba7eb1acc5818203585884d3175636dd24a0039e06adc8fb75"],
        ["123456789012345678901", "fc679817e24e0a1765ab53b52e71f894fcf6472c37dd3891266a091810832611"],
        ["中文与 English 混排，带有标点和 😀 emoji。", "39f5d6b5a47c121ad1c63dbd945dc16103ddd20cd1d55593ee44897ce1e2554d"],
        ["aaaaaaaaa😀bbbbbbbbbbbbbbb", "27740d1602af40c14415e544aefc64036e59124b401d74d59dac6b450c802046"]
    ]
    for pair in cases {
        signature := youdaoV3Sign(pair[1], "sample-client", "5af8148d-860b-4acf-91c5-a24ac825045b", 1700000000, "fixture-only")
        check(signature == pair[2], "Youdao v3 signature for fixture " A_Index)
    }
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
