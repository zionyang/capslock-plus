; Modified by zionyang for the CapsLock+ v2 fork on 2026-11-27, 2026-12-02, 2026-12-04.
;为了避免在IDE里Ctrl+C会复制一行，写个函数来获取
getSelText_testVersion() {
    text := captureSelectedText("+{Left}^{c}+{Right}", 0.1)
    return StrLen(text) > 1 && SubStr(text, 1, 1) != "`r" ? SubStr(text, 2) : ""
}

getSelText() {
    text := captureSelectedText("^{insert}", 0.1)
    return SubStr(text, -1) = "`n" ? "" : text
}

captureSelectedText(keys, timeout) {
    saved := beginClipboardEdit()
    try {
        A_Clipboard := ""
        SendInput(keys)
        return ClipWait(timeout) ? A_Clipboard : ""
    } finally restoreClipboardEdit(saved)
}

UTF8encode(str)
{
    bytes := Buffer(StrPut(str, "UTF-8"))
    length := StrPut(str, bytes, "UTF-8")
    encoded := ""
    Loop length - 1
        encoded .= Format("%{:02X}", NumGet(bytes, A_Index - 1, "UChar"))
    return encoded
}


URLencode(str) ;用于链接的话只要符号转换就行。需要全部转换的，用UTF8encode()
{
    local arr1:=["!","#","$","&","'","(",")","*","+",",",":",";","=","?","@","[","]"], ;"/",
          arr2:=["%21","%23","%24","%26","%27","%28","%29","%2a","%2b","%2c","%3a","%3b","%3d","%3f","%40","%5b","%5d"] ;"%2f",

    Loop arr1.Length
    {
        str := StrReplace(str, arr1[A_Index], arr2[A_Index], false)
    }
    ; MsgBox, % str
    return str
}


checkStrType(str, fuzzy:=0)
{
    if(!FileExist(str))
    {
        ;  msgbox, % str
        if(RegExMatch(str,"iS)^((https?:\/\/)|www\.)([\da-z\.-]+)\.([a-z\.]{2,6})([\/\w \.-]*)*\/?|(https?:\/\/)?([\da-z\.-]+)\.(com|net|org)(\W[\/\w \.-]*)*\/?$"))
            return "web"
    }
    if(RegExMatch(str, "i)^ftp://"))
        return "ftp"
    else
    {
        if(fuzzy)
            return "fileOrFolder"
        if(RegExMatch(str,"iS)^[a-z]:\\.+\..+$"))
            return "file"
        if(RegExMatch(str,"iS)^[a-z]:\\[^.]*$"))
            return "folder"
    }
    return "unknown"
}

;winset, region窗口切割功能在放大了屏幕后(也就是dpi改变)不会改变，这里用来修复这个问题
;  100%dpi：96
;  125%dpi：120
;  150%dpi：144
;  200%dpi：192
;  250%dpi：240
;  300%dpi：288
;  400%dpi：384
;  500%dpi：480
fixDpi(num)
{
    ;msgbox, % Ceil(1/96*A_ScreenDPI)
    t:=Ceil(num/96*A_ScreenDPI)
    if(A_ScreenDPI>96 && A_ScreenDPI<=120) ;125%
        t+=1
    if(A_ScreenDPI>120 && A_ScreenDPI<=144) ;150
        t+=1
    if(A_ScreenDPI>144 && A_ScreenDPI<=192) ;200%
        t+=2
    if(A_ScreenDPI>192 && A_ScreenDPI<=240) ;250
        t+=3
    if(A_ScreenDPI>240 && A_ScreenDPI<=288) ;300%
        t+=4
    if(A_ScreenDPI>288) ; && A_ScreenDPI<=384 >=400%
        t+=6
    return t
}


;保存设置到settings.ini
setSettings(sec,key,val)
{
    IniWrite(val, "CapsLock+settings.ini", sec, key)
}

;显示一个信息
showMsg(msg,t:=2000)
{
    ToolTip(msg)
    t:=-t
    SetTimer(clearToolTip, t)
}

clearToolTip() {
    ToolTip()
}


;提取Set里QRun的信息
;返回文件路径，runStr为供run运行的字符串，ifAdmin是否管理员权限运行，param程序运行参数
extractSetStr(str, &runStr:="", &ifAdmin:=false, &param:="")
{
    str:=Trim(str, " `t")

    ;如果有系统变量，替换成实际路径
    if !RegExMatch(str, "^%(\w+)%", &envMatch)
        RegExMatch(str, "(?<=['`"])%(\w+)%", &envMatch)

    if envMatch
	{
        _t := EnvGet(envMatch[1])
        str := StrReplace(str, envMatch[0], _t, false, , 1)
	}

	;没有引号且文件存在，例：C:\Program Files\Internet Explorer\iexplore.exe
    ;或者是ftp路径
    if(FileExist(str)||RegExMatch(str, "^ftp://"))
	{
		runStr:=str
        return str
	}


	;有引号且文件存在，例："C:\Program Files\Internet Explorer\iexplore.exe"
    RegExMatch(str, "^(['`"])(.*)\1$", &pathMatch)
    if pathMatch && FileExist(pathMatch[2])
	{
		runStr:=str
        return pathMatch[2]
    }

    RegExMatch(str, "(['`"])(.*)\1", &pathMatch)
    if pathMatch && FileExist(pathMatch[2])
	{
        runStr := pathMatch[0]
		;判断是否管理员权限
        strArr := StrSplit(str, pathMatch[0])
        arr1 := Trim(strArr[1])
        arr2 := Trim(strArr.Get(2, ""))

		if(RegExMatch(arr1,"i)^\*RunAs$"))
		{
			ifAdmin:=true
			runStr:="*RunAs " . runStr
		}
		;如果有参数
		if(arr2)
        {
			param:=arr2
			runStr:=runStr . " " . arr2
		}
        return pathMatch[2]
	}
	return
}

alert(str)
{
    MsgBox(str)
    return
}

;将set.ini里的QRun字符串转换成run使用的字符串
;如果文件(夹)不存在，会返回空
set2Run(str)
{
	runStr:=""
    extractSetStr(str, &runStr)
    ;  msgbox, % runStr
	return runStr
}

beginClipboardEdit() {
    oldCritical := A_IsCritical
    Critical(true)
    try {
        observeClipboard()
        return {contents: (clipboardIO.read)(), critical: oldCritical}
    } catch Error {
        Critical(oldCritical)
        throw
    }
}

restoreClipboardEdit(saved) {
    global clipboardSequence
    try {
        (clipboardIO.write)(saved.contents)
        clipboardSequence := (clipboardIO.sequence)()
    } finally Critical(saved.critical)
}

clipboardSnapshot() {
    excel := WinActive("ahk_exe EXCEL.EXE")
    if !excel
        return ClipboardAll()

    ; Excel may keep delayed clipboard formats until its window loses focus.
    helper := Gui("-Caption +E0x80000 +Owner", "foolgui")
    try {
        helper.Show("NA w1 h1")
        WinActivate(helper.Hwnd)
        return ClipboardAll()
    } finally {
        helper.Destroy()
        try WinActivate(excel)
    }
}

clipboardSequenceNumber() {
    return DllCall("GetClipboardSequenceNumber", "UInt")
}

writeClipboard(contents) {
    A_Clipboard := contents
}

observeClipboard() {
    global clipboardSequence, whichClipboardNow
    sequence := (clipboardIO.sequence)()
    if sequence = clipboardSequence
        return
    clipboardSlots[0] := (clipboardIO.read)()
    whichClipboardNow := 0
    clipboardSequence := sequence
}

activateClipboardSlot(slot) {
    global whichClipboardNow, clipboardSequence
    oldCritical := A_IsCritical
    Critical(true)
    try {
        observeClipboard()
        if slot = whichClipboardNow
            return
        (clipboardIO.write)(clipboardSlots[slot])
        whichClipboardNow := slot
        clipboardSequence := (clipboardIO.sequence)()
    } finally Critical(oldCritical)
}

captureClipboardSlot(slot, cut := false) {
    global whichClipboardNow, clipboardSequence, CapsLock2
    if !CLSets["Global"]["allowClipboard"] {
        CapsLock2 := ""
        return
    }

    oldCritical := A_IsCritical
    Critical(true)
    try {
        observeClipboard()
        oldContents := (clipboardIO.read)()
        captured := false
        try {
            (clipboardIO.write)("")
            (clipboardIO.send)(cut ? "^{x}" : "^{insert}")
            if !(clipboardIO.wait)(0.1, true) {
                (clipboardIO.send)(cut ? "{Home}+{End}^{x}" : "{Home}+{End}^{insert}{End}")
                if !(clipboardIO.wait)(0.1, true)
                    return
            }
            clipboardSlots[slot] := (clipboardIO.read)()
            whichClipboardNow := slot
            captured := true
        } finally {
            if !captured
                (clipboardIO.write)(oldContents)
            clipboardSequence := (clipboardIO.sequence)()
        }
    } finally Critical(oldCritical)
}

pasteClipboardSlot(slot) {
    global CapsLock2
    if !CLSets["Global"]["allowClipboard"] {
        CapsLock2 := ""
        return
    }
    activateClipboardSlot(slot)
    (clipboardIO.send)("^{v}")
}

restoreSystemClipboard(*) {
    if whichClipboardNow
        try activateClipboardSlot(0)
}

;字符串中的特殊字符转义
;  escapeCharForString(str){
;      ;  StringReplace, str, str, ``, ````, All
;      ;  StringReplace, str, str, ", `"`", All
;      StringReplace, str, str, \", ", All
;      StringReplace, str, str, \', ', All
;      StringReplace, str, str, \\, \, All

;      return str
;  }

;运行函数字符串，被运行的函数的参数只接收字符串，参数分割按 CSV 方式
; Existing config and userAHK call names are case-insensitive.
newCaseInsensitiveMap() {
    result := Map()
    result.CaseSense := "Off"
    result.Default := ""
    return result
}

initKeyFunctions() {
    global keyFunctions := newCaseInsensitiveMap()
    registerKeyFunctions(
        keyFunc_doNothing, keyFunc_test, keyFunc_send, keyFunc_run,
        keyFunc_toggleCapsLock, keyFunc_mouseSpeedIncrease, keyFunc_mouseSpeedDecrease, keyFunc_moveLeft,
        keyFunc_moveRight, keyFunc_moveUp, keyFunc_moveDown, keyFunc_moveWordLeft,
        keyFunc_moveWordRight, keyFunc_backspace, keyFunc_delete, keyFunc_deleteAll,
        keyFunc_deleteWord, keyFunc_forwardDeleteWord, keyFunc_translate, keyFunc_end,
        keyFunc_home, keyFunc_moveToPageBeginning, keyFunc_moveToPageEnd, keyFunc_deleteLine,
        keyFunc_deleteToLineBeginning, keyFunc_deleteToLineEnd, keyFunc_deleteToPageBeginning, keyFunc_deleteToPageEnd,
        keyFunc_enterWherever, keyFunc_esc, keyFunc_enter, keyFunc_doubleChar,
        keyFunc_sendChar, keyFunc_doubleAngle, keyFunc_doubleChar, keyFunc_pageUp,
        keyFunc_pageDown, keyFunc_pageMoveUp, keyFunc_pageMoveDown, keyFunc_switchClipboard,
        keyFunc_pasteSystem, keyFunc_cut_1, keyFunc_copy_1, keyFunc_paste_1,
        keyFunc_undoRedo, keyFunc_cut_2, keyFunc_copy_2, keyFunc_paste_2,
        keyFunc_qbar, keyFunc_tabPrve, keyFunc_tabNext, keyFunc_jumpPageTop,
        keyFunc_jumpPageBottom, keyFunc_selectUp, keyFunc_selectDown, keyFunc_selectLeft,
        keyFunc_selectRight, keyFunc_selectHome, keyFunc_selectEnd, keyFunc_selectToPageBeginning,
        keyFunc_selectToPageEnd, keyFunc_selectCurrentWord, keyFunc_selectCurrentLine, keyFunc_selectWordLeft,
        keyFunc_selectWordRight, keyFunc_pageMoveLineUp, keyFunc_pageMoveLineDown, keyFunc_getJSEvalString,
        keyFunc_tabScript, keyFunc_openCpasDocs, keyFunc_mediaPrev, keyFunc_mediaNext,
        keyFunc_mediaPlayPause, keyFunc_volumeUp, keyFunc_volumeDown, keyFunc_volumeMute,
        keyFunc_reload, keyFunc_send_dot, keyFunc_qbar_upperFolderPath, keyFunc_qbar_lowerFolderPath,
        keyFunc_winbind_activate, keyFunc_winbind_binding, keyFunc_winPin, keyFunc_goCjkPage,
        keyfunc_click_left, keyfunc_click_right, keyfunc_mouse_up, keyfunc_mouse_down,
        keyfunc_mouse_left, keyfunc_mouse_right, keyfunc_wheel_up, keyfunc_wheel_down,
        keyFunc_activateSideWin, keyFunc_putWinToBottom, keyFunc_winJumpIgnore, keyFunc_clearWinMinimizeStach,
        keyFunc_popWinMinimizeStack, keyFunc_pushWinMinimizeStack, keyFunc_unshiftWinMinimizeStack, keyFunc_winTransparent,
        keyFunc_mathBoard
    )
    if IsSet(registerUserKeyFunctions)
        registerUserKeyFunctions()
}

registerKeyFunctions(actions*) {
    for action in actions
        keyFunctions[action.Name] := action
}

runFunc(spec) {
    if !RegExMatch(Trim(spec), "i)^(keyFunc_\w+)(?:\((.*)\))?$", &match)
        return
    action := keyFunctions[match[1]]
    if !IsObject(action)
        return
    args := []
    if match[2] != "" {
        Loop Parse match[2], "CSV"
            args.Push(A_LoopField)
    }
    if args.Length <= 3
        action(args*)
}

runCapsHotkey(actionName) {
    global Capslock2, keyset
    try
        runFunc(keyset[actionName])
    Capslock2 := ""
}


; 例子: 当您按下 Win+C 时隐藏鼠标光标. 再次按下 Win+C 显示.
; 此脚本来自 www.autohotkey.com/forum/topic6107.html
SystemCursor(mode := 1) {
    static ids := [32512,32513,32514,32515,32516,32642,32643,32644,32645,32646,32648,32649,32650]
    static normal := [], blank := [], hidden := false
    if !normal.Length {
        andMask := Buffer(128, 255), xorMask := Buffer(128, 0)
        for id in ids {
            cursor := DllCall("LoadCursor", "Ptr", 0, "Ptr", id, "Ptr")
            normal.Push(DllCall("CopyImage", "Ptr", cursor, "UInt", 2, "Int", 0, "Int", 0, "UInt", 0, "Ptr"))
            blank.Push(DllCall("CreateCursor", "Ptr", 0, "Int", 0, "Int", 0,
                "Int", 32, "Int", 32, "Ptr", andMask, "Ptr", xorMask, "Ptr"))
        }
    }
    hidden := mode = 0 || mode = "Off" || (!hidden && (mode = -1 || mode = "Toggle" || mode = "T"))
    for index, id in ids {
        cursor := DllCall("CopyImage", "Ptr", (hidden ? blank : normal)[index], "UInt", 2, "Int", 0, "Int", 0, "UInt", 0, "Ptr")
        DllCall("SetSystemCursor", "Ptr", cursor, "UInt", id)
    }
}
