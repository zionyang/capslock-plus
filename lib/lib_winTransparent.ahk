; Modified by zionyang for the CapsLock+ v2 fork on 2026-11-27, 2026-12-04.
winTransparent(hwnd := 0) {
    global winTranSetting, allowWinTranspToggle, transpWinId, transp
    if winTranSetting
        return
    transpWinId := hwnd ? hwnd : WinExist("A")
    if !transpWinId
        return
    try transp := WinGetTransparent(transpWinId)
    catch TargetError
        return
    winTranSetting := true
    allowWinTranspToggle := true
    SetTimer(winTranspKeyCheck, 50)
    SetTimer(checkIfTranspToggle, -300)
}


checkIfTranspToggle() {
    global
    allowWinTranspToggle:=false
}

winTranspReduce() {
    global transp
    transp := Max((transp ? transp : 245) - 10, 15)
    try WinSetTransparent(transp, transpWinId)
    catch TargetError
        endWindowTransparency()
}


winTranspAdd() {
    global transp
    if !transp || transp = 255
        return
    transp += 10
    try {
        if transp > 255 {
            transp := 255
            WinSetTransparent("Off", transpWinId)
            WinRedraw(transpWinId)
        } else {
            WinSetTransparent(transp, transpWinId)
        }
    } catch TargetError {
        endWindowTransparency()
    }
}

endWindowTransparency() {
    global winTranSetting := false, allowWinTranspToggle := false
    SetTimer(checkIfTranspToggle, 0)
    SetTimer(winTranspKeyCheck, 0)
}

winTranspKeyCheck() {
    if CapsLock && GetKeyState("f4", "P")
        return
    toggle := allowWinTranspToggle
    endWindowTransparency()
    if toggle && WinExist(transpWinId) {
        try {
            if transp {
                WinSetTransparent("Off", transpWinId)
                WinRedraw(transpWinId)
            } else {
                WinSetTransparent(170, transpWinId)
            }
        } catch TargetError {
            ; 目标窗口可能在热键释放前关闭。
        }
    }
}

#HotIf winTranSetting && !capsLeftAltDown()

WheelUp:: {
    global
    ;  send, 1
    winTranspAdd()
}

WheelDown:: {
    global
    ;  send, 2
    winTranspReduce()
}
#HotIf
