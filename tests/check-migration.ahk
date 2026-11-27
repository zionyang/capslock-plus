#Include %A_ScriptDir%\tests\check-clipboard.ahk
#Include %A_ScriptDir%\tests\check-windows.ahk
#Include %A_ScriptDir%\tests\check-qbar.ahk
#Include %A_ScriptDir%\tests\check-math-board.ahk
#Include %A_ScriptDir%\tests\check-extensions.ahk

runMigrationChecks() {
    checkShortcutFiles()
    checkKeySettings()
    checkLeftAltHotkeyVariants()
    checkClipboardMigration()
    checkWindowMigration()
    checkQbarMigration()
    checkMathBoardMigration()
    checkExtensionMigration()
}

checkShortcutFiles() {
    globalOptions := CLSets["Global"]
    previousAutostart := globalOptions["autostart"]
    autostartLnk := A_WorkingDir "\autostart-fixture.lnk"
    menuLnk := A_WorkingDir "\menu-fixture.lnk"
    try {
        globalOptions["autostart"] := 1
        globalSettings(autostartLnk)
        setShortcutKey(menuLnk)
        FileGetShortcut(autostartLnk, &target, &workingDir)
        check(target = A_ScriptFullPath && workingDir = A_WorkingDir,
            "Autostart shortcut points to this script and working directory")
        menu := ComObject("WScript.Shell").CreateShortcut(menuLnk)
        check(menu.TargetPath = A_ScriptFullPath && menu.WorkingDirectory = A_WorkingDir,
            "Start-menu shortcut points to this script and working directory")
        ; ShellLinkHeader.HotKey stores Alt + Ctrl (0x06) and VK_CAPITAL (0x14).
        linkHeader := FileRead(menuLnk, "RAW")
        check(NumGet(linkHeader, 64, "UShort") = 0x0614,
            "Start-menu shortcut records Ctrl+Alt+CapsLock")
    } finally globalOptions["autostart"] := previousAutostart
}

check(condition, message) {
    if !condition
        throw Error(message)
}

checkLeftAltHotkeyVariants() {
    ; Verify registration while suspended; physical key replay is a separate desktop check.
    HotIf("capsLeftAltDown()")
    try {
        for key in ["q", "c", "v", "x", "1", "Tab", "/", "F7", "RAlt", "WheelUp", "WheelDown"] {
            Hotkey(key)
            Hotkey("<!" key)
        }
    } finally HotIf()
}

keyFunc_migrationProbe(args*) {
    global migrationArguments := args
}

checkKeySettings() {
    check(A_MaxHotkeysPerInterval = 500, "Legacy rate limit for key and wheel hotkeys")
    check(keyset["press_caps"] = "keyFunc_toggleCapsLock", "Default CapsLock action")
    check(keyset["caps_backquote"] = "keyFunc_doNothing", "Default capslox scheme")
    checkCapsloxLayoutActions()
    checkKeyActions()
    check(!CLSets["Keys"].Has("caps_f7"), "Defaults must stay out of the raw INI section")
    check(keyFunctions.Has("KEYFUNC_EXAMPLE1"), "Bundled userAHK example registration")
    registerKeyFunctions(keyFunc_migrationProbe)
    runFunc("keyFunc_migrationProbe")
    check(migrationArguments.Length = 0, "Bare action name")
    runFunc("KEYFUNC_MIGRATIONPROBE()")
    check(migrationArguments.Length = 0, "Empty parameter list")

    file := "CapsLock+settings.ini"
    IniWrite("capslock_plus", file, "Global", "default_hotkey_scheme")
    IniWrite('KeyFunc_MigrationProbe("甲,乙","含""引号",3)', file, "Keys", "caps_f7")
    IniWrite("keyFunc_esc", file, "Keys", "press_caps")
    IniWrite("MsgBox", file, "Keys", "caps_f8")
    FileSetTime(DateAdd(A_Now, 2, "Seconds"), file)
    SetTimer(monitorSettingsFile, 500)
    try {
        Loop 40 {
            if keyset["press_caps"] = "keyFunc_esc"
                break
            Sleep(50)
        }
        check(keyset["press_caps"] = "keyFunc_esc", "Timer applies the edited CapsLock action")
        check(keyset["caps_backquote"] = "keyFunc_winbind_activate(9)", "Explicit legacy scheme")
        check(keyset["caps_b"] = "keyFunc_moveDown(5)"
            && keyset["caps_lalt_q"] = "keyFunc_activateSideWin(c)"
            && !keyset.Has("caps_win_1"), "The legacy layout replaces the prior movement and modifier actions")
        checkKeyActions()
        checkLayoutQuoteArguments()
        check(!CLSets["Keys"].Has("caps_f8"), "Non-action name must not replace a key binding")
        runFunc(keyset["caps_f7"])
        check(migrationArguments.Length = 3 && migrationArguments[1] == "甲,乙"
            && migrationArguments[2] == '含"引号' && migrationArguments[3] == "3", "CSV and Unicode parameter parsing")

        runFunc("keyFunc_migrationProbe(one)")
        check(migrationArguments.Length = 1 && migrationArguments[1] == "one", "Single argument")
        runFunc("keyFunc_migrationProbe(one,two)")
        check(migrationArguments.Length = 2 && migrationArguments[2] == "two", "Two arguments")
        runFunc("keyFunc_migrationProbe(one,two,three,four)")
        check(migrationArguments.Length = 2, "More than three arguments must not execute")

        IniDelete(file, "Keys", "press_caps")
        IniDelete(file, "Global", "default_hotkey_scheme")
        FileSetTime(DateAdd(A_Now, 4, "Seconds"), file)
        monitorSettingsFile()
        check(keyset["press_caps"] = "keyFunc_toggleCapsLock", "Removing override restores the default")
        checkCapsloxLayoutActions()
    } finally SetTimer(monitorSettingsFile, 0)
}

checkCapsloxLayoutActions() {
    check(keyset["caps_b"] = "keyFunc_moveDown(10)"
        && keyset["caps_lalt_q"] = "keyFunc_doNothing"
        && keyset["caps_win_1"] = "keyFunc_winbind_binding(1)", "Capslox movement and modifier defaults")
}

checkLayoutQuoteArguments() {
    original := keyFunctions["keyFunc_doubleChar"]
    try {
        keyFunctions["keyFunc_doubleChar"] := keyFunc_migrationProbe
        runFunc(keyset["caps_quote"])
        check(migrationArguments.Length = 2 && migrationArguments[1] = Chr(34) && migrationArguments[2] = Chr(34),
            "The legacy layout passes two literal double quotes without sending input")
    } finally keyFunctions["keyFunc_doubleChar"] := original
}

checkKeyActions() {
    for key, action in keyset {
        check(RegExMatch(action, "i)^(keyFunc_\w+)", &actionName)
            && keyFunctions.Has(actionName[1]), "Unregistered action for " key ": " action)
    }
}
