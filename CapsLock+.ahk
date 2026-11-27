#Requires AutoHotkey v2.0
#SingleInstance Force
#NoTrayIcon
#Warn VarUnset, StdOut
#Warn Unreachable, StdOut

SetWorkingDir(A_ScriptDir)
Suspend(true)
A_MaxHotkeysPerInterval := 500
winJumpSelected := 0
winJumpIgnoreCount := 0
winCover := 0
qbar := 0
transGuiHwnd := 0
translationGui := 0
CalcGui := 0
CapsLock := CapsLock2 := ctrlZ := 0
winTapedX := -1
GuiHwnd := 0
winTranSetting := false
clipboardSlots := Map(0, "", 1, "", 2, "")
whichClipboardNow := 0
clipboardSequence := -1
clipboardIO := {read: clipboardSnapshot, write: writeClipboard, sequence: clipboardSequenceNumber,
    send: SendInput, wait: ClipWait}
if A_Args.Length && A_Args[1] = "--check-startup"
    runStartupCheck()

runStartupCheck() {
    global
    local desktopBuffer, desktop, desktopName, nameLength, callbackName, err
    ; This mode is used by the private-desktop startup check.
    desktopBuffer := Buffer(512)
    desktop := DllCall("GetThreadDesktop", "UInt", DllCall("GetCurrentThreadId", "UInt"), "Ptr")
    if !DllCall("GetUserObjectInformationW", "Ptr", desktop, "Int", 2,
        "Ptr", desktopBuffer, "UInt", desktopBuffer.Size, "UInt*", &nameLength := 0)
        ExitApp(2)
    desktopName := StrGet(desktopBuffer, "UTF-16")
    if InStr(desktopName, "CapsLockPlusCheck-") != 1
        ExitApp(2)
    if A_Args.Length < 2 || !DirExist(A_Args[2])
        ExitApp(2)
    SetWorkingDir(A_Args[2])
    try {
        initAll(true)
        if !qbarIconsReady || !GuiHwnd || !IsObject(obj) || !IsObject(keyset)
            throw Error("Initialization did not create the expected runtime state")
        if A_Args.Length = 3 && A_Args[3] = "--run-checks" {
            callbackName := "runMigrationChecks"
            %callbackName%()
        }
        FileAppend("CAPSLOCK_PLUS_STARTUP_OK " A_AhkVersion " " desktopName "`n", "startup-check.log", "UTF-8")
        ExitApp(0)
    } catch Error as err {
        FileAppend(err.Message "`n" err.Stack "`n", "startup-check.log", "UTF-8")
        ExitApp(1)
    }
}
if !A_IsAdmin {
    if !RegExMatch(DllCall("GetCommandLineW", "Str"), "i)\s/restart(?=\s|$)") {
        try {
            if A_IsCompiled
                Run('*RunAs "' A_ScriptFullPath '" /restart')
            else
                Run('*RunAs "' A_AhkPath '" /restart "' A_ScriptFullPath '"')
        }
    }
    ExitApp()
}

if FileExist("capslock+icon.ico")
    TraySetIcon("capslock+icon.ico", , true)
SetStoreCapsLockMode(false)
ProcessSetPriority("High")

A_IconHidden := false

CLversion := "Version: 3.3.0.0 | 2023-10-22`n`nCopyright Junkai Chen"
initAll()
OnClipboardChange(clipboardChanged)
OnExit(restoreSystemClipboard)
Suspend(false)


#Include lib\lib_init.ahk ;The beginning of all things

; language
#include language\lang_func.ahk
#include language\Simplified_Chinese.ahk
#include language\English.ahk
;  #include ..\language\Traditional_Chinese.ahk
; /language

#include lib\lib_keysFunction.ahk
#include lib\lib_keysSet.ahk
;  #include lib_ahkExec.ahk
;  #include lib_scriptDemo.ahk
;  #include lib_fileMethods.ahk

#include lib\lib_settings.ahk ;get the settings from capslock+settings.ini
#Include lib\lib_clQ.ahk ;capslock+Q
#Include lib\lib_ydTrans.ahk  ;capslock+T translate
#Include lib\lib_clTab.ahk
#Include lib\lib_functions.ahk ;public functions
#Include lib\lib_bindWins.ahk ;capslock+` 1~8, windows bind
#Include lib\lib_winJump.ahk
#Include lib\lib_winTransparent.ahk
#Include lib\lib_mouseSpeed.ahk
#Include lib\lib_mathBoard.ahk
#include lib\lib_loadAnimation.ahk


;change dir

#Include *i userAHK\main.ahk


Capslock:: {
    global
    ;ctrlZ:     Capslock+Z undo / redo flag
    ;Capslock:  Capslock 键状态标记，按下是1，松开是0
    ;Capslock2: 是否使用过 Capslock+ 功能标记，使用过会清除这个变量
    ctrlZ:=CapsLock2:=CapsLock:=1

    SetTimer(setCapsLock2, -300) ; 300ms 犹豫操作时间

    SetTimer(changeMouseSpeed, 50) ;暂时修改鼠标速度

    KeyWait("Capslock")
    CapsLock:="" ;Capslock最优先置空，来关闭 Capslock+ 功能的触发
    if CapsLock2
    {
        if keyset["press_caps"]
        {
            try
                runFunc(keyset["press_caps"])
        }
        else
        {
            SetCapsLockState(GetKeyState("CapsLock","T") ? "Off" : "On")
        }
        ; sendinput, {esc}
    }
    CapsLock2:=""

    ;
    if(winTapedX!=-1)
    {
        winsSort(winTapedX)
    }
}

<!Capslock::
#Capslock:: {
    global
    ; 按下lalt+Capslock或win+Capslock时，同样启动 Capslock+ 功能
    CapsLock:=1
    KeyWait("Capslock")
    CapsLock:=""
}

setCapsLock2() {
    global
    CapsLock2:=""
}

capsLeftAltDown() {
    return CapsLock && GetKeyState("LAlt", "P")
}

clipboardChanged(dataType) {
    Critical(true)
    if !CapsLock && CLSets["Global"]["allowClipboard"]
        observeClipboard()
}

;----------------------------keys-set-start-----------------------------
#HotIf IsSet(CLSets) && CLSets["Global"]["allowClipboard"] != "0"
$^v:: {
    global
    try
        keyFunc_pasteSystem()
}
#HotIf

#HotIf CapsLock

LAlt:: return

; The blocked Alt-down is still physically held, but may not match <!.
#HotIf capsLeftAltDown()
WheelUp::
<!WheelUp:: {
    global
    try
        runFunc(keyset["caps_lalt_wheelUp"])
    Capslock2:=""
}

WheelDown::
<!WheelDown:: {
    global
    try
        runFunc(keyset["caps_lalt_wheelDown"])
    Capslock2:=""
}

#HotIf CapsLock && !capsLeftAltDown()
;--::-------------------------
;  KEY_TO_NAME := {"a":"a","b":"b","c":"c","d":"d","e":"e","f":"f","g":"g","h":"h","i":"i"
;    ,"j":"j","k":"k","l":"l","m":"m","n":"n","o":"o","p":"p","q":"q","r":"r"
;    ,"s":"s","t":"t","u":"u","v":"v","w":"w","x":"x","y":"y","z":"z"
;    ,"1":"1","2":"2","3":"3","4":"4","5":"5","6":"6","7":"7","8":"8","9":"9","0":"0"
;    ,"f1":"f1","f2":"f2","f3":"f3","f4":"f4","f5":"f5","f6":"f6"
;    ,"f7":"f7","f8":"f8","f9":"f9","f10":"f10","f11":"f11","f12":"f12"
;    ,"f13":"f13","f14":"f14","f15":"f15","f16":"f16","f17":"f17","f18":"f18","f19":"f19"
;    ,"space":"space","tab":"tab","enter":"enter","esc":"esc","backspace":"backspace"
;    ,"`":"backQuote","-":"minus","=":"equal","[":"leftSquareBracket","]":"rightSquareBracket"
;    ,"\":"backSlash",";":"semicolon","'":"quote",",":"comma",".":"dot","/":"slash","ralt":"ralt"
;    ,"wheelUp":"wheelUp","wheelDown":"wheelDown"}

;  for k,v in KEY_TO_NAME{
;      msgbox, % v
;  }
a::
b::
c::
d::
e::
f::
g::
h::
i::
j::
k::
l::
n::
m::
o::
p::
q::
r::
s::
t::
u::
v::
w::
x::
y::
z::
1::
2::
3::
4::
5::
6::
7::
8::
9::
0::
f1::
f2::
f3::
f4::
f5::
f6::
f7::
f8::
f9::
f10::
f11::
f12::
space::
tab::
enter::
esc::
backspace::
ralt:: {
    global
    try
        runFunc(keyset["caps_" . A_ThisHotkey])
    Capslock2:=""
}

`:: {
    global
    try
        runFunc(keyset["caps_backQuote"])
    Capslock2:=""
}


-:: {
    global
    try
        runFunc(keyset["caps_minus"])
    Capslock2:=""
}

=:: {
    global
    try
        runFunc(keyset["caps_equal"])
    Capslock2:=""
}


[:: {
    global
    try
        runFunc(keyset["caps_leftSquareBracket"])
    Capslock2:=""
}

]:: {
    global
    try
        runFunc(keyset["caps_rightSquareBracket"])
    Capslock2:=""
}

\:: {
    global
    try
        runFunc(keyset["caps_backslash"])
    Capslock2:=""
}

`;:: {
    global
    try
        runFunc(keyset["caps_semicolon"])
    Capslock2:=""
}

':: {
    global
    try
        runFunc(keyset["caps_quote"])
    Capslock2:=""
}


,:: {
    global
    try
        runFunc(keyset["caps_comma"])
    Capslock2:=""
}

.:: {
    global
    try
        runFunc(keyset["caps_dot"])
    Capslock2:=""
}

/:: {
    global
    try
        runFunc(keyset["caps_slash"])
    Capslock2:=""
}

;  RAlt::
;  try
;      runFunc(keyset.caps_ralt)
;  Capslock2:=""
;  return


;---------------------caps+lalt----------------

#HotIf capsLeftAltDown()
a::
<!a:: {
    global
    try
        runFunc(keyset["caps_lalt_a"])
    Capslock2:=""
}

b::
<!b:: {
    global
    try
        runFunc(keyset["caps_lalt_b"])
    Capslock2:=""
}

c::
<!c:: {
    global
    try
        runFunc(keyset["caps_lalt_c"])
    Capslock2:=""
}

d::
<!d:: {
    global
    try
        runFunc(keyset["caps_lalt_d"])
    Capslock2:=""
}

e::
<!e:: {
    global
    try
        runFunc(keyset["caps_lalt_e"])
    Capslock2:=""
}

f::
<!f:: {
    global
    try
        runFunc(keyset["caps_lalt_f"])
    Capslock2:=""
}

g::
<!g:: {
    global
    try
        runFunc(keyset["caps_lalt_g"])
    Capslock2:=""
}

h::
<!h:: {
    global
    try
        runFunc(keyset["caps_lalt_h"])
    Capslock2:=""
}

i::
<!i:: {
    global
    try
        runFunc(keyset["caps_lalt_i"])
    Capslock2:=""
}

j::
<!j:: {
    global
    try
        runFunc(keyset["caps_lalt_j"])
    Capslock2:=""
}

k::
<!k:: {
    global
    try
        runFunc(keyset["caps_lalt_k"])
    Capslock2:=""
}

l::
<!l:: {
    global
    try
        runFunc(keyset["caps_lalt_l"])
    Capslock2:=""
}

m::
<!m:: {
    global
    try
        runFunc(keyset["caps_lalt_m"])
    Capslock2:=""
}

n::
<!n:: {
    global
    try
        runFunc(keyset["caps_lalt_n"])
    Capslock2:=""
}

o::
<!o:: {
    global
    try
        runFunc(keyset["caps_lalt_o"])
    Capslock2:=""
}

p::
<!p:: {
    global
    try
        runFunc(keyset["caps_lalt_p"])
    Capslock2:=""
}

q::
<!q:: {
    global
    try
        runFunc(keyset["caps_lalt_q"])
    Capslock2:=""
}

r::
<!r:: {
    global
    try
        runFunc(keyset["caps_lalt_r"])
    Capslock2:=""
}

s::
<!s:: {
    global
    try
        runFunc(keyset["caps_lalt_s"])
    Capslock2:=""
}

t::
<!t:: {
    global
    try
        runFunc(keyset["caps_lalt_t"])
    Capslock2:=""
}

u::
<!u:: {
    global
    try
        runFunc(keyset["caps_lalt_u"])
    Capslock2:=""
}

v::
<!v:: {
    global
    try
        runFunc(keyset["caps_lalt_v"])
    Capslock2:=""
}

w::
<!w:: {
    global
    try
        runFunc(keyset["caps_lalt_w"])
    Capslock2:=""
}

x::
<!x:: {
    global
    try
        runFunc(keyset["caps_lalt_x"])
    Capslock2:=""
}

y::
<!y:: {
    global
    try
        runFunc(keyset["caps_lalt_y"])
    Capslock2:=""
}

z::
<!z:: {
    global
    try
        runFunc(keyset["caps_lalt_z"])
    Capslock2:=""
}

`::
<!`:: {
    global
        runFunc(keyset["caps_lalt_backquote"])
    Capslock2:=""
}

1::
<!1:: {
    global
    try
        runFunc(keyset["caps_lalt_1"])
    Capslock2:=""
}

2::
<!2:: {
    global
    try
        runFunc(keyset["caps_lalt_2"])
    Capslock2:=""
}

3::
<!3:: {
    global
    try
        runFunc(keyset["caps_lalt_3"])
    Capslock2:=""
}

4::
<!4:: {
    global
    try
        runFunc(keyset["caps_lalt_4"])
    Capslock2:=""
}

5::
<!5:: {
    global
    try
        runFunc(keyset["caps_lalt_5"])
    Capslock2:=""
}

6::
<!6:: {
    global
    try
        runFunc(keyset["caps_lalt_6"])
    Capslock2:=""
}

7::
<!7:: {
    global
    try
        runFunc(keyset["caps_lalt_7"])
    Capslock2:=""
}

8::
<!8:: {
    global
    try
        runFunc(keyset["caps_lalt_8"])
    Capslock2:=""
}

9::
<!9:: {
    global
    try
        runFunc(keyset["caps_lalt_9"])
    Capslock2:=""
}

0::
<!0:: {
    global
    try
        runFunc(keyset["caps_lalt_0"])
    Capslock2:=""
}

-::
<!-:: {
    global
    try
        runFunc(keyset["caps_lalt_minus"])
    Capslock2:=""
}

=::
<!=:: {
    global
    try
        runFunc(keyset["caps_lalt_equal"])
    Capslock2:=""
}

BackSpace::
<!BackSpace:: {
    global
    try
        runFunc(keyset["caps_lalt_backspace"])
    Capslock2:=""
}

Tab::
<!Tab:: {
    global
    try
        runFunc(keyset["caps_lalt_tab"])
    Capslock2:=""
}

[::
<![:: {
    global
    try
        runFunc(keyset["caps_lalt_leftSquareBracket"])
    Capslock2:=""
}

]::
<!]:: {
    global
    try
        runFunc(keyset["caps_lalt_rightSquareBracket"])
    Capslock2:=""
}

\::
<!\:: {
    global
    try
        runFunc(keyset["caps_lalt_Backslash"])
    Capslock2:=""
}

`;::
<!`;:: {
    global
    try
        runFunc(keyset["caps_lalt_semicolon"])
    Capslock2:=""
}

'::
<!':: {
    global
    try
        runFunc(keyset["caps_lalt_quote"])
    Capslock2:=""
}

Enter::
<!Enter:: {
    global
    try
        runFunc(keyset["caps_lalt_enter"])
    Capslock2:=""
}

,::
<!,:: {
    global
    try
        runFunc(keyset["caps_lalt_comma"])
    Capslock2:=""
}

.::
<!.:: {
    global
    try
        runFunc(keyset["caps_lalt_dot"])
    Capslock2:=""
}

/::
<!/:: {
    global
    try
        runFunc(keyset["caps_lalt_slash"])
    Capslock2:=""
}

Space::
<!Space:: {
    global
    try
        runFunc(keyset["caps_lalt_space"])
    Capslock2:=""
}

RAlt::
<!RAlt:: {
    global
    try
        runFunc(keyset["caps_lalt_ralt"])
    Capslock2:=""
}

F1::
<!F1:: {
    global
    try
        runFunc(keyset["caps_lalt_f1"])
    Capslock2:=""
}

F2::
<!F2:: {
    global
    try
        runFunc(keyset["caps_lalt_f2"])
    Capslock2:=""
}

F3::
<!F3:: {
    global
    try
        runFunc(keyset["caps_lalt_f3"])
    Capslock2:=""
}

F4::
<!F4:: {
    global
    try
        runFunc(keyset["caps_lalt_f4"])
    Capslock2:=""
}

F5::
<!F5:: {
    global
    try
        runFunc(keyset["caps_lalt_f5"])
    Capslock2:=""
}

F6::
<!F6:: {
    global
    try
        runFunc(keyset["caps_lalt_f6"])
    Capslock2:=""
}

F7::
<!F7:: {
    global
    try
        runFunc(keyset["caps_lalt_f7"])
    Capslock2:=""
}

F8::
<!F8:: {
    global
    try
        runFunc(keyset["caps_lalt_f8"])
    Capslock2:=""
}

F9::
<!F9:: {
    global
    try
        runFunc(keyset["caps_lalt_f9"])
    Capslock2:=""
}

F10::
<!F10:: {
    global
    try
        runFunc(keyset["caps_lalt_f10"])
    Capslock2:=""
}

F11::
<!F11:: {
    global
    try
        runFunc(keyset["caps_lalt_f11"])
    Capslock2:=""
}

F12::
<!F12:: {
    global
    try
        runFunc(keyset["caps_lalt_f12"])
    Capslock2:=""
}

#HotIf CapsLock
#1:: {
    global
    try
        runFunc(keyset["caps_win_1"])
    Capslock2:=""
}

#2:: {
    global
    try
        runFunc(keyset["caps_win_2"])
    Capslock2:=""
}

#3:: {
    global
    try
        runFunc(keyset["caps_win_3"])
    Capslock2:=""
}

#4:: {
    global
    try
        runFunc(keyset["caps_win_4"])
    Capslock2:=""
}

#5:: {
    global
    try
        runFunc(keyset["caps_win_5"])
    Capslock2:=""
}

#6:: {
    global
    try
        runFunc(keyset["caps_win_6"])
    Capslock2:=""
}

#7:: {
    global
    try
        runFunc(keyset["caps_win_7"])
    Capslock2:=""
}

#8:: {
    global
    try
        runFunc(keyset["caps_win_8"])
    Capslock2:=""
}

#9:: {
    global
    try
        runFunc(keyset["caps_win_9"])
    Capslock2:=""
}

#0:: {
    global
    try
        runFunc(keyset["caps_win_0"])
    Capslock2:=""
}
;  #s::
;      keyFunc_activateSideWin("l")
;  Capslock2:=""
;  return

;  #f::
;      keyFunc_activateSideWin("r")
;      Capslock2:=""
;  return

;  #e::
;      keyFunc_activateSideWin("u")
;  Capslock2:=""
;  return

;  #d::
;      keyFunc_activateSideWin("d")
;      Capslock2:=""
;  return

;  #w::
;      keyFunc_putWinToBottom()
;      Capslock2:=""
;  return

;  #a::
;      keyFunc_activateSideWin("fl")
;      Capslock2:=""
;  return

;  #g::
;      keyFunc_activateSideWin("fr")
;      Capslock2:=""
;  return

;  #z::
;      keyFunc_clearWinMinimizeStach()
;      CapsLock2:=""
;  return

;  #x::
;      keyFunc_inWinMinimizeStack(true)
;      Capslock2:=""
;  return

;  #c::
;      keyFunc_inWinMinimizeStack()
;      Capslock2:=""
;  return

;  #v::
;      keyFunc_outWinMinimizeStack()
;      Capslock2:=""
;  return


#HotIf
