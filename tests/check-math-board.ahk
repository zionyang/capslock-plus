checkMathBoardMigration() {
    global CalcGui
    display := clCalculate("2+3=", &result, 0, 1)
    check(result = "5" && display = "2+3=5", "Math board calculation and result insertion")
    edit := showMathBoard(display, "Hide")
    try {
        check(edit.Value = "2+3=5" && CalcGui["Expression"].Hwnd = edit.Hwnd,
            "Math board displays the evaluated expression")
        mathBoard_Size(CalcGui, 0, 430, 210)
        edit.GetPos(, , &width, &height)
        check(width = 430 && height = 210, "Resize changes the named Edit control")
        updated := showMathBoard("7*8=56", "Hide")
        check(updated.Hwnd = edit.Hwnd && updated.Value = "7*8=56",
            "A later expression reuses and updates the existing math board")
        check(mathBoard_Close(CalcGui), "Close event hides the reusable window")
    } finally {
        CalcGui.Destroy()
        CalcGui := 0
    }

    IniWrite("第一行\n第二行 $1", "CapsLock+settings.ini", "TabHotString", "cLok")
    FileSetTime(DateAdd(A_Now, 8, "Seconds"), "CapsLock+settings.ini")
    monitorSettingsFile()
    expanded := expandHotstring("前缀 CLOK", &matchKey)
    check(matchKey = "CLOK" && expanded == "前缀 第一行`n第二行 $1",
        "CapsLock+Tab expands the suffix literally and converts line breaks")
    check(expandHotstring("unchanged", &matchKey) = "unchanged" && matchKey = "",
        "Unmatched text is unchanged")
}
