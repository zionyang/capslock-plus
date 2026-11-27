mouseSpeedInit() {
    global
    global OrigMouseSpeed := 0
    SPI_GETMOUSESPEED := 0x70
    SPI_SETMOUSESPEED := 0x71


    mouseSpeed:=CLSets["Global"]["mouseSpeed"]!=""?CLSets["Global"]["mouseSpeed"]:3
    if(mouseSpeed<1)
    {
        mouseSpeed:=1
        setSettings("Global","mouseSpeed",mouseSpeed)
    }
    else if(mouseSpeed>20)
    {
        mouseSpeed:=20
        setSettings("Global","mouseSpeed",mouseSpeed)
    }
}

;改变鼠标速度
changeMouseSpeed() {
    global
    {
        if(GetKeyState("LAlt", "P"))
        {
            ; 获取鼠标当前的速度以便稍后恢复:
        DllCall("SystemParametersInfo", "UInt", SPI_GETMOUSESPEED, "UInt", 0, "UInt*", &OrigMouseSpeed, "UInt", 0)
            SetTimer(stopChangeMouseSpeed, 50)
            ; 在倒数第3个参数中设置速度 (范围为 1-20):
            ;  sendinput, % origmouseSpeed
        DllCall("SystemParametersInfo", "UInt", SPI_SETMOUSESPEED, "UInt", 0, "Ptr", mouseSpeed, "UInt", 0)
            SetTimer(changeMouseSpeed, 0)
        }
        ;如果Capslock松开
        if(!Capslock)
        {
            SetTimer(changeMouseSpeed, 0)
        }
        return
    }
}

stopChangeMouseSpeed() {
    global
    if(!GetKeyState("LAlt", "P") || !Capslock)
    {
        SetTimer(stopChangeMouseSpeed, 0)
        ;  sendinput, aaa%OrigMouseSpeed%
        DllCall("SystemParametersInfo", "UInt", SPI_SETMOUSESPEED, "UInt", 0, "Ptr", OrigMouseSpeed, "UInt", 0)
        if(Capslock) ;如果放开alt的时候caps还没放开，就再回去changeMouseSpeed继续监视Alt有没再次按下
        {
            SetTimer(changeMouseSpeed, 50)
        }
    }
}
