checkQbarMigration() {
    global needInitQ, qbarMigrationSubmitted := false
    CLSets["QStyle"]["borderBackgroundColor"] := "red"
    CLSets["QStyle"]["textColor"] := "ffffff"
    CLSets["QStyle"]["progressColor"] := "0x00cc99"
    needInitQ := true
    CLq(true)
    check(qbar.BackColor = "FF0000", "Qbar accepts named and hexadecimal legacy INI colors")

    check(qbarShortDomainUrl("A") == "http://www.A.com", "Ctrl+Enter completes a single-letter label")
    check(qbarShortDomainUrl("site-1") == "http://www.site-1.com", "Ctrl+Enter accepts internal hyphens and digits")
    longestLabel := StrReplace(Format("{:63}", "a"), " ", "a")
    check(qbarShortDomainUrl(longestLabel) == "http://www." longestLabel ".com", "Ctrl+Enter completes a 63-character label")
    for text in ["", "测试 title_1", "site_1", "-site", "site-", longestLabel "a", "example.com", "https://example.com", "C:\Windows"]
        check(qbarShortDomainUrl(text) == "", "Ctrl+Enter leaves non-label input to regular submission [" text "]")

    file := "CapsLock+settings.ini"
    IniWrite("https://example.invalid/?q={q}", file, "QSearch", "qbar-probe <测试缩写>")
    IniWrite("https://example.invalid/?q={q}", file, "QSearch", "qbar-profile")
    FileSetTime(DateAdd(A_Now, 6, "Seconds"), file)
    monitorSettingsFile()

    showQbar("选中内容")
    SetTimer(closeWhenUnfocus, 0)
    try {
        check(qbarEdit.Value == " 选中内容" && !qbarList.Visible, "Qbar opens with selected text and collapsed candidates")
        check((SendMessage(0xB0, 0, 0, qbarEdit.Hwnd) & 0xFFFF) = 0, "Qbar places the initial caret at the start")
        qbarSetInput("qbar-pro")
        check(qbarList.Visible && qbarList.GetCount() = 2, "Qbar filters to two aliases")
        check(qbarSelected() = "qbar-probe <测试缩写>", "Qbar selects the first matching alias")
        qbarNavigate(1)
        check(qbarSelected() = "qbar-profile", "Qbar moves the selection down")
        qbarNavigate(-1)
        qbarTabAction()
        check(qbarEdit.Value == "qbar-probe", "Qbar completes the selected alias without its description")

        directory := A_WorkingDir "\QbarMigration"
        DirCreate(directory)
        fixture := "迁移$1.txt"
        FileAppend("fixture", directory "\" fixture, "UTF-8")
        qbarSetInput(directory "\")
        check(qbarSelected() == fixture && LVlistsType = 1, "Qbar lists local test files")
        qbarTabAction()
        check(qbarEdit.Value == directory "\" fixture, "Qbar completes a local path containing a dollar sign")
        qbarSetInput("qbar-pro")
        check(LVlistsType = 0 && qbarList.GetCount() = 2, "Qbar returns from file mode to alias filtering")

        ; Exercise the submit dispatcher using a function in this process.
        qbarSetInput(">cdo qbarMigrationSubmit")
        submitQbar()
        check(qbarMigrationSubmitted, "Qbar submit dispatches the developer callback")
        check(!DllCall("IsWindowVisible", "Ptr", GuiHwnd), "Qbar hides on submit")

        checkQbarAbout()
        checkQbarLocalSubmit(file)

        showQbar("")
        SetTimer(closeWhenUnfocus, 0)
        PostMessage(0x10, 0, 0, , GuiHwnd)
        Loop 20 {
            if !DllCall("IsWindowVisible", "Ptr", GuiHwnd)
                break
            Sleep(15)
        }
        check(!DllCall("IsWindowVisible", "Ptr", GuiHwnd), "The Close event hides the Qbar")

        showQbar("")
        SetTimer(closeWhenUnfocus, 0)
        other := Gui(, "Qbar focus test")
        try {
            other.Show()
            check(!WinActive(GuiHwnd), "Qbar is no longer active")
            closeWhenUnfocus()
            check(!DllCall("IsWindowVisible", "Ptr", GuiHwnd), "Qbar closes after losing focus")
        } finally other.Destroy()
    } finally QGuiClose()

    showLoading()
    try {
        check(loadingText.Text == LoadingChar[1], "Loading animation begins at frame one")
        Loop 40 {
            if loadingText.Text != LoadingChar[1]
                break
            Sleep(15)
        }
        check(loadingText.Text != LoadingChar[1], "Loading animation timer advances frames")
    } finally hideLoading()
    showLoading()
    try check(loadingText.Text == LoadingChar[1], "Loading animation resets on the next show")
    finally hideLoading()
}

qbarMigrationSubmit() {
    global qbarMigrationSubmitted := true
}

checkQbarAbout() {
    title := "", body := ""
    readDialog() {
        dialog := WinExist("ahk_class #32770 ahk_pid " DllCall("GetCurrentProcessId"))
        if dialog {
            title := WinGetTitle(dialog)
            body := WinGetText(dialog)
            ControlClick("Button1", dialog)
        }
    }

    showQbar("")
    SetTimer(closeWhenUnfocus, 0)
    qbarSetInput("cl about")
    SetTimer(readDialog, 50)
    try submitQbar()
    finally SetTimer(readDialog, 0)
    check(title == "Capslock++ " productVersion && title == A_IconTip, "About and tray show the product version")
    check(InStr(body, "Junkai Chen") && InStr(body, "zionyang"), "About identifies the original author and fork maintainer")
}

checkQbarLocalSubmit(file) {
    FileAppend('#NoTrayIcon`nFileAppend(A_Args.Length ? A_Args[1] : "ran", A_ScriptDir "\qbar-local-result.txt")`n',
        "qbar-local-fixture.ahk", "UTF-8")
    fixtureCommand := '"' A_AhkPath '" qbar-local-fixture.ahk'
    IniWrite(fixtureCommand, file, "QRun", "qbar-local")
    IniWrite(fixtureCommand " {q}", file, "QSearch", "default")
    FileSetTime(DateAdd(A_Now, 8, "Seconds"), file)
    monitorSettingsFile()

    query := "测试 title_1"
    resultFile := "qbar-local-result.txt"
    for ctrlDn in [false, true] {
        showQbar("")
        SetTimer(closeWhenUnfocus, 0)
        qbarSetInput(ctrlDn ? query : "qbar-loc")
        if !ctrlDn
            check(qbarSelected() = "qbar-local", "Qbar selects the single-word local alias")
        submitQbar(ctrlDn)

        expected := ctrlDn ? "ran" UTF8encode(query) : "ran"
        Loop 80 {
            if FileExist(resultFile) && FileRead(resultFile) == expected
                break
            Sleep(50)
        }
        check(FileExist(resultFile) && FileRead(resultFile) == expected,
            ctrlDn ? "Ctrl+Enter uses the configured search for a title" : "A single-word Qbar selection runs the local command")
    }

    showQbar("")
    SetTimer(closeWhenUnfocus, 0)
    submitQbar()
    check(!DllCall("IsWindowVisible", "Ptr", GuiHwnd), "Submitting an empty Qbar closes it")
}
