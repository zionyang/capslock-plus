checkWindowMigration() {
    global winJumpSelected, winJumpIgnoreCount
    file := "CapsLock+winsInfosRecorder.ini"
    first := Gui("+ToolWindow", "Migration window A")
    second := Gui("+ToolWindow", "Migration window B")
    try {
        first.Show("NA x20 y20 w150 h80")
        second.Show("NA x200 y20 w150 h80")
        firstId := first.Hwnd
        secondId := second.Hwnd
        class := WinGetClass(firstId)
        image := WinGetProcessPath(firstId)
        record := "bindType=2`nclass_1=" class "`nexe_1=" image "`nid_1=" secondId
            . "`nclass_0=" class "`nexe_0=" image "`nid_0=" firstId "`nfixture=keep"
        IniWrite(record, file, "1")
        bindWinsInit()
        rows := winsInfos[1].windows
        check(winsInfos[1].type = 2 && rows.Length = 2
            && rows[1].id = firstId && rows[2].id = secondId, "Read zero-based v1 window slots in order")
        check(boundWindowExists(firstId, class, image), "Match a live window from the legacy record")
        check(!boundWindowExists(firstId, "UnrelatedWindow", image), "Reject a reused window handle")
        check(nextBoundWindow(rows, firstId) = secondId && nextBoundWindow(rows, secondId) = firstId,
            "Cycle the v1 window ordering")
        winsSort(1, secondId)
        check(rows[1].id = secondId && rows[1].class = class && rows[2].id = firstId,
            "Move complete records on CapsLock release")

        getWinInfo(2, 1, firstId)
        getWinInfo(2, 2, secondId)
        getWinInfo(2, 2, secondId)
        check(winsInfos[2].windows.Length = 2 && IniRead(file, "2", "id_1") = secondId,
            "Persist a multi-window binding once for each window")
        getWinInfo(2, 3, firstId)
        check(winsInfos[2].type = 3 && hasBoundWindow(winsInfos[2].windows, firstId)
            && hasBoundWindow(winsInfos[2].windows, secondId), "Bind all matching windows")
        getWinInfo(2, 2, secondId)
        check(winsInfos[2].type = 1 && IniRead(file, "2", "bindType") = 1
            && IniRead(file, "2", "id_1", "") = "", "Replace the all-window group with a single window")

        winTransparent(firstId)
        check(winTranSetting, "Transparency shortcut initializes")
        checkIfTranspToggle()
        winTranspReduce()
        check(WinGetTransparent(firstId) = 235, "Transparency decreases")
        winTranspAdd()
        check(WinGetTransparent(firstId) = 245, "Transparency increases")
        winTranspKeyCheck()
        check(!winTranSetting, "Transparency watcher ends when CapsLock is released")
        winTransparent(firstId)
        winTranspKeyCheck()
        check(WinGetTransparent(firstId) = "", "Short tap clears transparency")
        winTransparent(firstId)
        winTranspKeyCheck()
        check(WinGetTransparent(firstId) = 170, "Short tap restores the default transparency")

        winJumpSelected := firstId
        pushWinMinimizeStack()
        check(WinGetMinMax(firstId) = -1, "Push minimizes this test window")
        popWinMinimizeStack()
        check(!minimizeWinArr.Length && WinGetMinMax(firstId) = 0,
            "Pop consumes the saved window and restores it")

        winJumpSelected := secondId
        winJumpIgnoreCount := 1
        winJumpCover(20, 20, 100, 50)
        second.Destroy()
        winJumpActivate()
        check(!winJumpSelected && !winJumpIgnoreCount && !winCover, "Release clears the closed window and overlay")
        activateWinAction(1)
        check(winsInfos[1].type = 1 && winsInfos[1].windows[1].id = firstId
            && IniRead(file, "1", "id_0") = firstId && IniRead(file, "1", "id_1", "") = ""
            && IniRead(file, "1", "fixture") = "keep", "Prune a closed window and keep the surviving record")
        bindWinsInit()
        check(winsInfos[1].windows[1].id = firstId, "Saved bindings survive reload")
        checkMouseSpeedSettings()
    } finally {
        winJumpSelected := 0
        endWindowTransparency()
        destroyWinJumpCover()
        first.Destroy()
        try second.Destroy()
    }
}

checkMouseSpeedSettings() {
    file := "CapsLock+settings.ini"
    hadOriginal := CLSets["Global"].Has("mouseSpeed")
    original := CLSets["Global"]["mouseSpeed"]
    check(DllCall("SystemParametersInfoW", "UInt", 0x70, "UInt", 0, "UInt*", &before := 0, "UInt", 0),
        "Read system mouse speed before the configuration check")
    try {
        for value, expected in Map("-7", 1, "25", 20, "", 3) {
            IniWrite(value, file, "Global", "mouseSpeed")
            settingsSectionInit("Global")
            mouseSpeedInit()
            check(mouseSpeed = expected && !OrigMouseSpeed, "Initialize mouse speed from configuration: " value)
            check(IniRead(file, "Global", "mouseSpeed", "") = (value = "" ? "" : expected),
                "Clamp the temporary INI value only when present")
        }
        check(DllCall("SystemParametersInfoW", "UInt", 0x70, "UInt", 0, "UInt*", &after := 0, "UInt", 0)
            && after = before, "Configuration checks leave the system mouse speed unchanged")
    } finally {
        if hadOriginal
            IniWrite(original, file, "Global", "mouseSpeed")
        else
            IniDelete(file, "Global", "mouseSpeed")
        settingsSectionInit("Global")
        mouseSpeedInit()
    }
}
