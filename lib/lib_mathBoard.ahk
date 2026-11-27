/*
计算板
*/
keyFunc_mathBoard(){
    global CalcGui, CalcEditHwnd, CapsLock2
    result := ""
saved := beginClipboardEdit()
try {
    A_Clipboard:=""
    SendInput("^{c}") ;
    clipReady := ClipWait(0.1)
    if(clipReady)
    {
        result:=clCalculate(A_Clipboard, &res, , 1)
        if(res="?")
            result:=""
    }
    if CalcGui && WinExist(CalcGui.Hwnd) {
        ControlSetText(result, CalcEditHwnd)
        WinActivate(CalcGui.Hwnd)

        sendinput("{end}")
    }
    else
    {
        CalcGui := Gui("+AlwaysOnTop +Caption +Resize +SysMenu -MaximizeBox -Theme", "Math Board")
        CalcGui.SetFont("s12 w400", "consolas")
        calcEdit := CalcGui.AddEdit("x-2 y0 h403 w604 -Wrap", result)
        CalcEditHwnd := calcEdit.Hwnd
        CalcGui.OnEvent("Size", mathBoard_Size)
        CalcGui.OnEvent("Close", mathBoard_Close)
        CalcGui.OnEvent("Escape", mathBoard_Close)
        CalcGui.Show("h400 w600")


        sendinput("{end}")
    }

    Sleep(200)

} finally restoreClipboardEdit(saved)
CapsLock2:=""
return
}
mathBoard_Size(gui, minMax, width, height) {
    if minMax != -1
        gui[1].Move(, , width, height)


}


mathBoard_Close(gui, *) {
    global
    gui.Hide()
    return true
}

;-----------------------in calculator GUI start-------------
#HotIf WinActive("Math Board") && GetKeyState("CapsLock","T")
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


NumpadEnter::
enter:: {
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
