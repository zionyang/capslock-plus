; Modified by zionyang for the CapsLock+ v2 fork on 2026-11-27, 2026-12-04.
/*
计算板
*/
keyFunc_mathBoard() {
    global CapsLock2
    result := ""
    selection := captureSelectedText("^{c}", 0.1)
    if selection {
        result := clCalculate(selection, &calculated, , 1)
        if calculated = "?"
            result := ""
    }
    edit := showMathBoard(result)
    edit.Focus()
    SendMessage(0xB1, StrLen(result), StrLen(result), edit.Hwnd) ; EM_SETSEL
    CapsLock2 := ""
}

showMathBoard(text, options := "") {
    global CalcGui
    if !CalcGui {
        CalcGui := Gui("+AlwaysOnTop +Caption +Resize +SysMenu -MaximizeBox -Theme", "Math Board")
        CalcGui.SetFont("s12 w400", "consolas")
        CalcGui.AddEdit("vExpression x-2 y0 h403 w604 -Wrap")
        CalcGui.OnEvent("Size", mathBoard_Size)
        CalcGui.OnEvent("Close", mathBoard_Close)
        CalcGui.OnEvent("Escape", mathBoard_Close)
        options .= " h400 w600"
    }
    edit := CalcGui["Expression"]
    edit.Value := text
    CalcGui.Show(options)
    return edit
}

mathBoard_Size(gui, minMax, width, height) {
    if minMax != -1
        gui["Expression"].Move(, , width, height)
}


mathBoard_Close(gui, *) {
    gui.Hide()
    return true
}

;-----------------------in calculator GUI start-------------
#HotIf WinActive("Math Board") && GetKeyState("CapsLock","T") && !capsLeftAltDown()
u:: sendinput("{7}")
i:: sendinput("{8}")
o:: sendinput("{9}")
j:: sendinput("{4}")
k:: sendinput("{5}")
l:: sendinput("{6}")
m:: sendinput("{1}")
,:: sendinput("{2}")
.:: sendinput("{3}")
space:: sendinput("{0}")
RAlt:: sendinput("{U+002e}")
`;:: sendinput("{U+002b}")
':: sendinput("{U+002d}")
p:: sendinput("{U+002a}")
/:: sendinput("{U+002f}")
[:: sendinput("{U+002f}")


#HotIf WinActive("Math Board")
+u:: sendinput("{7}")
+i:: sendinput("{8}")
+o:: sendinput("{9}")
+j:: sendinput("{4}")
+k:: sendinput("{5}")
+l:: sendinput("{6}")
+m:: sendinput("{1}")
+,:: sendinput("{2}")
+.:: sendinput("{3}")
+space:: sendinput("{0}")
+RAlt:: sendinput("{U+002e}")
+`;:: sendinput("{U+002b}")
+':: sendinput("{U+002d}")
+p:: sendinput("{U+002a}")
+/:: sendinput("{U+002f}")
+[:: sendinput("{U+002f}")


NumpadEnter:: mathBoardEnter()

#HotIf WinActive("Math Board") && !capsLeftAltDown()
enter:: mathBoardEnter()

mathBoardEnter() {
    global
    saved := beginClipboardEdit()
    try {
        A_Clipboard:=""

        SendInput("+{Home}")
        Sleep(10)
        SendInput("^{c}")
        clipReady := ClipWait(0.1)
        if(clipReady)
        {
            if(RegExMatch(A_Clipboard,"(?<=:\=).*;$", &calcMatch))
            {
                clCalculate(A_Clipboard, &calResult,0,1)
                SendInput("{End}{Enter}")
            }
            else if(RegExMatch(A_Clipboard,"(?<=\=)[\deE\+\-\.a-fA-f]+$", &calcMatch))
            {
                sendinput("{End}{Enter}")
            }
            else
            {
                A_Clipboard := clCalculate(A_Clipboard, &calResult,0,1)
                SendInput("^{v}")
                Sleep(200)
            }
        }
        ;  }


    } finally restoreClipboardEdit(saved)
}

#HotIf WinActive("Math Board")
^NumpadEnter::
^enter:: {
    global
    sendinput("{enter}")
}

+NumpadEnter::
+enter:: {
    global
    saved := beginClipboardEdit()
    try {
        calResult := ""
        A_Clipboard:=""
        SendInput("+{Home}")
        Sleep(10)
        SendInput("^{c}")
        clipReady := ClipWait(0.1)
        if(clipReady)
        {
            if(RegExMatch(A_Clipboard,"(?<=\=)(?<!:\=)[\deE\+\-\.a-fA-f]+$", &calcMatch))
            {
                calResult := calcMatch[0]
                sendinput("{End}")
            }
            else
            {
                A_Clipboard := clCalculate(A_Clipboard, &calResult,0,1)
                SendInput("^{v}")
                Sleep(200)
            }
        }
    } finally restoreClipboardEdit(saved)
    sendinput("{enter}")
    SendText(calResult)

    ;  temp := tabAction(1)
    ;  ;  msgbox, % temp
    ;  sendinput, {enter}%temp%
}

#HotIf
;-----------------------in calculator GUI end-------------
