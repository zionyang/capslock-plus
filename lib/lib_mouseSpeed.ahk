; Modified by zionyang for the CapsLock+ v2 fork on 2026-11-27, 2026-12-04.
mouseSpeedInit() {
    global mouseSpeed, OrigMouseSpeed := 0
    value := CLSets["Global"]["mouseSpeed"]
    mouseSpeed := IsNumber(value) ? Max(1, Min(20, Round(value))) : 3
    if value != "" && IsNumber(value) && mouseSpeed != value
        setSettings("Global", "mouseSpeed", mouseSpeed)
    OnExit(restoreMouseSpeed)
}

changeMouseSpeed() {
    global OrigMouseSpeed
    if !CapsLock {
        SetTimer(changeMouseSpeed, 0)
        return
    }
    if !GetKeyState("LAlt", "P")
        return

    SetTimer(changeMouseSpeed, 0)
    if !DllCall("SystemParametersInfoW", "UInt", 0x70, "UInt", 0, "UInt*", &speed := 0, "UInt", 0)
        return
    OrigMouseSpeed := speed
    if !DllCall("SystemParametersInfoW", "UInt", 0x71, "UInt", 0, "Ptr", mouseSpeed, "UInt", 0) {
        OrigMouseSpeed := 0
        return
    }
    SetTimer(stopChangeMouseSpeed, 50)
}

stopChangeMouseSpeed() {
    if CapsLock && GetKeyState("LAlt", "P")
        return
    restoreMouseSpeed()
    if OrigMouseSpeed
        return
    SetTimer(stopChangeMouseSpeed, 0)
    if CapsLock
        SetTimer(changeMouseSpeed, 50)
}

restoreMouseSpeed(*) {
    global OrigMouseSpeed
    if OrigMouseSpeed && DllCall("SystemParametersInfoW", "UInt", 0x71, "UInt", 0, "Ptr", OrigMouseSpeed, "UInt", 0)
        OrigMouseSpeed := 0
}
