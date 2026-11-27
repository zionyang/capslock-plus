winTransparentInit() {
    global
    winTranSetting := false
    transpWinId := 0
    allowWinTranspToggle := false
    transp := 0

    ; 窗口透明度
    ;  transp:=CLSets.Global.mouseSpeed

}

winTransparent(){
    global winTranSetting, allowWinTranspToggle, transpWinId, transp
    if(!winTranSetting){ ; 按下按下后只有第一次生效
        winTranSetting:=true
        allowWinTranspToggle:=true

        transpWinId:=WinExist("A")

        transp := WinGetTransparent(transpWinId)

        SetTimer(winTranspKeyCheck, 50)

        SetTimer(checkIfTranspToggle, -300) ; 快速短按的话反转窗口的透明度
    }

    return
}


checkIfTranspToggle() {
    global
    allowWinTranspToggle:=false
}

winTranspReduce() {
    global
    ;  if(!transp)
    ;      WinGet, transp, Transparent, ahk_id %transpWinId%
    if(!transp)
        transp:=245
    transp-=10
    if(transp<15)
        transp:=15

    WinSetTransparent(transp, transpWinId)
}


winTranspAdd() {
    global
    ;  if(!transp)
    ;      WinGet, transp, Transparent, ahk_id %transpWinId%
    if(!transp or transp=255)
        return

    transp+=10
    if(transp>255){
        transp:=255
        WinSetTransparent("off", transpWinId)
        WinRedraw()
        return
    }

    WinSetTransparent(transp, transpWinId)
}


winTranspKeyCheck() {
    global
    if(!GetKeyState("f4", "P") || !Capslock){
        SetTimer(checkIfTranspToggle, 0) ; 关闭短按切换透明度
        SetTimer(winTranspKeyCheck, 0)

        if(allowWinTranspToggle){

            ;  WinGet, transp, Transparent, ahk_id %transpWinId%
            if(transp){
                WinSetTransparent("off", transpWinId)
                WinRedraw()
            }
            else
                WinSetTransparent(170, transpWinId)
            ;  msgbox, 0
        }
        ;  msgbox,1
        winTranSetting:=false
        ;  transp:=""
    }
}

#HotIf winTranSetting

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
