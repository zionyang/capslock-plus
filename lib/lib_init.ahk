; Modified by zionyang for the CapsLock+ v2 fork on 2026-11-27, 2026-12-04.
initAll(checkStartup := false) {
    global needInitQ
    loadingAnimation := !checkStartup && IniRead("CapsLock+settings.ini", "Global", "loadingAnimation", "1") != "0"
    if loadingAnimation
        showLoading()

    try {
        if isLangChinese()
            language_Simplified_Chinese()
        else
            language_English()

        initKeyFunctions()
        settingsInit(checkStartup)
        bindWinsInit()
        jsEval_init()
        youdaoApiInit()
        getDefaultBrowser()

        needInitQ := true
        CLq(checkStartup)
        mouseSpeedInit()
    } finally {
        if loadingAnimation
            hideLoading()
    }
}

getDefaultBrowser() {
    global defaultBrowser
    progId := RegRead("HKCU\SOFTWARE\Microsoft\Windows\Shell\Associations\UrlAssociations\http\UserChoice", "ProgId", "")
    command := RegRead("HKLM\SOFTWARE\Classes\" progId "\shell\open\command", , "")
    defaultBrowser := RegExMatch(command, '[a-zA-Z]:\\[^"]*?\.exe', &browserPath)
        ? browserPath[0] : "C:\Program Files (x86)\Internet Explorer\IExplore.exe"
}
