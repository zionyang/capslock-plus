/*
有道翻译
*/

#Include %A_ScriptDir%\lib\lib_json.ahk
#Include %A_ScriptDir%\lib\sha256.ahk


youdaoApiInit() {
    global
    global youdaoApiString:=""

    ;  #Include *i youdaoApiKey.ahk
    global youdaoApiKey0, youdaoApiKey1
    youdaoApiKey0 := "12763084"
    appID := ""
    appKey := ""

    ; 收费版 API
    if (CLSets["TTranslate"]["appPaidID"] != "" && CLSets["TTranslate"]["appPaidID"] != "")
    {
        appID := CLSets["TTranslate"]["appPaidID"]
        appKey := CLSets["TTranslate"]["appPaidKey"]
        youdaoApiString := "http://openapi.youdao.com/api?signType=v3&from=auto&to=auto&appKey=" . appID
    }
    else
    {
        if CLSets["TTranslate"]["apiKey"] != "" {
            key := CLSets["TTranslate"]["apiKey"]
            keyFrom := CLSets["TTranslate"]["keyFrom"]
            youdaoApiString := "http://fanyi.youdao.com/openapi.do?keyfrom=" . keyFrom . "&key=" . key . "&type=data&doctype=json&version=1.1&q="
        } else if youdaoApiKey0 {
            youdaoApiString := "http://fanyi.youdao.com/openapi.do?keyfrom=CapsLock&key=" . youdaoApiKey0 . "&type=data&doctype=json&version=1.1&q="
        }
    }
}

setTransGuiActive() {
    global
    WinActivate(transGuiHwnd)
}

ydTranslate(ss)
{
    global NativeString
if(CLSets["TTranslate"]["apiType"] = 0 || CLSets["TTranslate"]["appPaidID"] = "")
{
	MsgBox(lang_yd_free_key_unavailable_warning)
	return
}

    ;  if(StrLen(ss) >= 2000)
    ;  {
    ;      MsgBox, , , 文本过长，请重新选择。, 1
    ;      return
    ;  }
	ss:=RegExReplace(ss, "\s", " ") ;把所有空白符换成空格，因为如果有回车符的话，json转换时会出错

	;~ global

	NativeString:=Trim(ss)

    showTranslation()
}

showTranslation() {
    global
    showTranslationWindow(NativeString, translationSubmit)
    if NativeString
        SetTimer(ydApi, -1)


}

showTranslationWindow(text, submit) {
    global translationGui, translationEdit, transGuiHwnd, transEditHwnd
    if !translationGui {
        translationGui := Gui("+AlwaysOnTop +Caption +SysMenu -Theme +ToolWindow", lang_yd_name)
        translationGui.BackColor := "FFFFFF"
        translationGui.SetFont("s10 w400", "Microsoft YaHei UI")
        translationGui.AddButton("x-40 y-40 Default", "OK").OnEvent("Click", translationAccepted)
        translationEdit := translationGui.AddEdit("x-2 y0 w504 h405 -WantReturn -VScroll")
        translationGui.OnEvent("Close", translationClosed)
        translationGui.OnEvent("Escape", translationClosed)
        transGuiHwnd := translationGui.Hwnd
        transEditHwnd := translationEdit.Hwnd
        WinSetTransColor("FFFFFF 210", transGuiHwnd)
    }
    global translationSubmitHandler := submit
    translationEdit.Value := text ? lang_yd_translating : ""
    translationGui.Show("Center w500 h402")
    translationEdit.Focus()
}

translationAccepted(*) {
    translationSubmitHandler()
}

translationClosed(gui, *) {
    gui.Hide()
    return true
}

ydApi() {
    global
UTF8Codes:="" ;重置要发送的代码

UTF8Codes:=UTF8encode(NativeString)
if(youdaoApiString="")
{
    MsgBoxStr := lang_yd_needKey
	Goto("setTransText")
}

; 目前 apiType 只可能为 1，暂时保留对 apiType 的判断结构，以防以后需要添加其他 api 类型的支持
; youdao api docs: https://ai.youdao.com/DOCSIRMA/html/trans/api/wbfy/index.html
if (true || CLSets["TTranslate"]["apiType"]=1) {
	; salt sign curtime
	; sign=sha256(应用ID+input+salt+curtime+应用密钥)
	myNow := A_NowUTC
	myNow := DateDiff(myNow, 19700101000000, "Seconds")
	salt := CreateUUID()
	myNow := Format("{:d}", myNow)
	if (StrLen(NativeString) > 20) {
		NativeStringF := SubStr(NativeString, 1, 10)
		NativeStringE := SubStr(NativeString, -9, 10)
		signString := appID . NativeStringF . Format("{:d}", StrLen(NativeString)) . NativeStringE . salt . myNow . appKey
	} else {
		signString := appID . NativeString . salt . myNow . appKey
	}
	sign:=bcrypt.hash(signString, "SHA256")
	sendStr:=youdaoApiString . "&salt=" . salt . "&curtime=" . myNow . "&sign=" . sign . "&q=" . UTF8encode(NativeString)
	whr := ComObject("Msxml2.XMLHTTP")

	whr.Open("GET", sendStr, False)
} else {
	sendStr:=youdaoApiString . UTF8Codes
	whr := ComObject("WinHttp.WinHttpRequest.5.1")

	whr.Open("GET", sendStr)
}

;~ MsgBox, 3
try
{
	whr.Send()
}
catch
{
	MsgBoxStr:=lang_yd_errorNoNet
	Goto("setTransText")
}

responseStr := whr.ResponseText

;~ transJson:=JSON_from(responseStr)
transJson := JSON.Load(responseStr)
returnError := transJson.Get("errorCode", "")
; MsgBox, % JSON_to(transJson) ;弹出整个翻译结果的json，测试用
returnError:=transJson.errorCode
if(returnError) ;如果返回错误结果，显示出相应原因
{
	if(returnError=10)
	{
		MsgBoxStr:=lang_yd_errorTooLong
	}
	else if(returnError=11)
	{
		MsgBoxStr:=lang_yd_errorNoResults
	}
	else if(returnError=20)
	{
		MsgBoxStr:=lang_yd_errorTextTooLong
	}
	else if(returnError=30)
	{
		MsgBoxStr:=lang_yd_errorCantTrans
	}
	else if(returnError=40)
	{
		MsgBoxStr:=lang_yd_errorLangType
	}
	else if(returnError=50)
	{
		MsgBoxStr:=lang_yd_errorKeyInvalid
	}
	else if(returnError=60)
	{
		MsgBoxStr:=lang_yd_errorSpendingLimit
	}
	else if(returnError=70)
	{
		MsgBoxStr:=lang_yd_errorNoFunds
	}
	else if (returnError=202)
	{
		MsgBoxStr:=lang_yd_errorKeyInvalid
	}
	Goto("setTransText")
}
 ;================拼MsgBox显示的内容
MsgBoxStr := transJson.Get("query", NativeString) . "`t"
basic := transJson.Get("basic", Map())
if phonetic := basic.Get("phonetic", "")
    MsgBoxStr .= "[" phonetic "] "
MsgBoxStr .= "`r`n`r`n" lang_yd_trans "`r`n"
for index, result in transJson.Get("translation", [])
    MsgBoxStr .= (index > 1 ? " `; " : "") result
MsgBoxStr .= "`r`n`r`n" lang_yd_dict "`r`n"
for index, result in basic.Get("explains", [])
    MsgBoxStr .= (index > 1 ? "`r`n" : "") result
MsgBoxStr .= "`r`n`r`n" lang_yd_phrase "`r`n"
for index, entry in transJson.Get("web", []) {
    MsgBoxStr .= (index > 1 ? "`r`n" : "") entry.Get("key", "") . "  "
    for j, result in entry.Get("value", [])
        MsgBoxStr .= (j > 1 ? " `; " : "") result
}


;~ MsgBox, % MsgBoxStr
setTransText:
ControlSetText(MsgBoxStr, transEditHwnd)
ControlFocus(transEditHwnd)
SetTimer(setTransActive, 50)
}
;================拼MsgBox显示的内容

translationSubmit(*) {
    global
    TransEdit := translationEdit.Value

TransEdit:=RegExReplace(TransEdit, "\s", " ") ;把所有空白符换成空格，因为如果有回车符的话，json转换时会出错
NativeString:=Trim(TransEdit)
;~ goto, ydApi
    showTranslation()


}


;确保激活
setTransActive() {
    global
    if WinExist(transGuiHwnd)
    {
        SetTimer(setTransActive, 0)
        WinActivate(transGuiHwnd)
    }
}

CreateUUID() {
    uuid := Buffer(16, 0)
    status := DllCall("rpcrt4\UuidCreate", "Ptr", uuid, "UInt")
    if status != 0 && status != 1824
        return ""
    if DllCall("rpcrt4\UuidToStringW", "Ptr", uuid, "Ptr*", &str := 0, "UInt")
        return ""
    try return StrGet(str, "UTF-16")
    finally DllCall("rpcrt4\RpcStringFreeW", "Ptr*", &str)
}
