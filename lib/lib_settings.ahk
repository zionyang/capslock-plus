/*
提出settings.ini的设置信息

ini demo:
diko(Korean Dict)=http://cndic.naver.com/search/all?q={q}
CLSets object Demo:
CLSets["QRun"]=
{
    diko:{  //键值，排除掉括号里面的
        fullKey:"diko(Korean Dict)", //全名键值
        setValue:"http://cndic.naver.com/search/all?q={q}",
        iconIndex:17;   //icon索引
    }
}
*/
settingsInit(checkStartup := false) {
    global settingsModifyTime, CLSets, setsChanges, iniSections
    global lang_settingsDemoFileContent_1, lang_settingsDemoFileContent_2
    global settingsModifyTime ;设置文件的修改时间
    CLSets := lookup()
    CLSets["length"] := lookup()
    setsChanges := lookup()
    ;set.ini 里面所有字段名，有更新必须修改这里，否则会无法获取
    global iniSections:=["Global","QSearch","QRun","QWeb","TabHotString","QStyle","TTranslate","Keys"]


    ;init CapsLock+settingsDemo.ini and CapsLock+settings.ini
    if !FileExist("CapsLock+settingsDemo.ini")
    {
        FileAppend(lang_settingsDemoFileContent_1, "CapsLock+settingsDemo.ini", "UTF-16")
        FileAppend(lang_settingsDemoFileContent_2, "CapsLock+settingsDemo.ini", "UTF-16")
        FileSetAttrib("+R", "CapsLock+settingsDemo.ini")
    }
    else
    {
        setDemoModifyTime := FileGetTime("CapsLock+settingsDemo.ini")
        if FileExist("language")
        {
            thisScriptModifyTime := FileGetTime("language")
        }
        else
        {
            thisScriptModifyTime := FileGetTime(A_ScriptFullPath)
        }

        thisScriptModifyTime := DateDiff(thisScriptModifyTime, setDemoModifyTime, "Seconds")
        if(thisScriptModifyTime > 0) ;如果主程序文件比较新，那就是更新过，那就覆盖一遍
        {
            FileSetAttrib("-R", "CapsLock+settingsDemo.ini")
            FileDelete("CapsLock+settingsDemo.ini")
            FileAppend(lang_settingsDemoFileContent_1, "CapsLock+settingsDemo.ini", "UTF-16")
            FileAppend(lang_settingsDemoFileContent_2, "CapsLock+settingsDemo.ini", "UTF-16")
            FileSetAttrib("+R", "CapsLock+settingsDemo.ini")
        }
    }
    if !FileExist("CapsLock+settings.ini")
    {
        FileAppend(lang_settingsFileContent, "CapsLock+settings.ini", "UTF-16")
    }
    lang_settingsDemoFileContent_1:=""
    lang_settingsDemoFileContent_2:=""
    local sectionValue
    settingsModifyTime := FileGetTime("CapsLock+settings.ini")
    ;  IniRead, settingsSections, CapsLock+settings.ini, , , %A_Space%
    ;  sectionArr:=StrSplit(settingsSections,"`n")
    for key,sectionValue in iniSections
    {
        setsChanges[sectionValue] := {deleted: [], modified: lookup(), appended: lookup()}


        settingsSectionInit(sectionValue)
    }
    keysInit()
    hotStringInit()
    if !checkStartup {
        globalSettings()
        setShortcutKey()
        SetTimer(monitorSettingsFile, 500)
    } else if CLSets["Global"]["allowClipboard"] != "0" {
        CLSets["Global"]["allowClipboard"] := 1
    }


}

;监控设置文件的修改，并作出改动
monitorSettingsFile() {
    global settingsModifyTime, needInitQ
    if !FileExist("CapsLock+settings.ini")
        return
    latestModifyTime := FileGetTime("CapsLock+settings.ini")
    if(latestModifyTime!=settingsModifyTime)
    {
        settingsModifyTime:=latestModifyTime
        ;  IniRead, settingsSections, CapsLock+settings.ini, , , %A_Space%
        ;  sectionArr:=StrSplit(settingsSections,"`n")

        changed := lookup()
        for sectionValue in iniSections {
            setsChanges[sectionValue] := {deleted: [], modified: lookup(), appended: lookup()}
            changed[sectionValue] := settingsSectionInit(sectionValue)
        }


        if(changed["Keys"])
        {
            SetTimer(keysInit, -1)
        }
        if(changed["Global"]) ;如果global改过
        {

        for changes in [setsChanges["Global"].deleted, setsChanges["Global"].modified, setsChanges["Global"].appended] {
            for key, value in changes {
                option := changes is Array ? value : key
                if option = "autostart"
                    SetTimer(globalSettings, -1)
                else if option = "loadScript"
                    SetTimer(jsEval_init, -1)
            }
        }


        }
        if(changed["TabHotString"])
        {
            SetTimer(hotStringInit, -1)
        }
        if(changed["TTranslate"])
        {
            SetTimer(youdaoApiInit, -1)
        }
        ;如果有新添加的字段，要在这句上面添加一个if，这样文件改动才会修改到相应的内容
        if(changed["QStyle"])
        {
            global needInitQ:=1 ;+q初始化标志位
            CLq()
            return ;如果整个Q都重绘，那也不用在单独重载QListView了，返回好了
        }
        if(changed["QSearch"])
        {
            SetTimer(QListIconInit, -1)
        }
        if(changed["QWeb"]||changed["QRun"])
        {
            SetTimer(QListIconInit, -1)
            SetTimer(hotStringInit, -1)
        }
    }
}

getShortSetKey(str)
{
    return RegExReplace(str, "\s*<.*>$")
}

settingsSectionInit(sectionValue)
{
    isChange:=0 ;这个字段是否有改动过
    try settingsKeys := IniRead("CapsLock+settings.ini", sectionValue)
    catch OSError
        settingsKeys := ""
    settingsKeys:=RegExReplace(settingsKeys, "m`n)=.*$")
    keyArr := settingsKeys = "" ? [] : StrSplit(settingsKeys, "`n")


    tempLen:=CLSets["length"][sectionValue]
    if !IsNumber(tempLen) ;如果还没初始化过
    {
        CLSets[sectionValue] := lookup()
        _clsetsSec:=CLSets[sectionValue]
        CLSets["length"][sectionValue]:=0

        for key,keyValue in keyArr
        {
            setValue := IniRead("CapsLock+settings.ini", sectionValue, keyValue, A_Space)

            if sectionValue = "QSearch" || sectionValue = "QRun" || sectionValue = "QWeb" ;如果是这些里面的，用对象来保存，否则直接key=value
            {
                shortKey:=getShortSetKey(keyValue) ;从 abc(xxx) 中提取出 abc，用来作关键字
                _clsetsSec[shortKey]:={}
                _t:=_clsetsSec[shortKey]
                _t.fullKey:=keyValue
                _t.setValue:=setValue
            }
            else if(sectionValue="Keys")
            {
                ;如果是 keys 项的值，控制它们的开头必须为 "keyFunc_" ，以避免调用到其他非 keyFunc_ 函数
                ;同时，也就要求所有按键函数名应该以 "keyFunc_" 开头
                if(SubStr(setValue,1,8)="keyFunc_")
                    _clsetsSec[keyValue]:=setValue
                ;  else
                ;      _clsetsSec[keyValue]:="keyFunc_" . setValue
            }
            else
            {
                _clsetsSec[keyValue]:=setValue
            }
            CLSets["length"][sectionValue]++
        }
    }
    else ;不是初始化
    {
        _clsetsSec:=CLSets[sectionValue]
        if sectionValue = "QSearch" || sectionValue = "QRun" || sectionValue = "QWeb"
        {
            for key,value in  _clsetsSec
            {
                _fullKey:=value.fullKey
                valNew := IniRead("CapsLock+settings.ini", sectionValue, _fullKey, A_Space)
                if(valNew="") ;已删除
                {
                    ;在这里接直接删除CLSets的话，循环的index会被弄乱，跑完for才删除CLSets
                    setsChanges[sectionValue].deleted.Push(_fullKey)
                    isChange:=1
                }
                else
                {
                    if(value.setValue!=valNew)
                    {
                        shortKey:=getShortSetKey(key)
                        _t:=_clsetsSec[shortKey]
                        _t.fullKey:=key
                        _t.setValue:=valNew
                        ;  if(sectionValue!="TabHotString")
                            setsChanges[sectionValue].modified[key]:=valNew
                        isChange:=1
                    }
                }
            }

            for key, value in setsChanges[sectionValue].deleted
            {
                _clsetsSec.Delete(value)
                CLSets["length"][sectionValue]--
            }

            for key,value in keyArr
            {
                existing := _clsetsSec[getShortSetKey(value)]
                valOld := IsObject(existing) ? existing.setValue : ""
                if(!(valOld=0||valOld)) ;如果未声明过的变量， 新添加
                {
                    valNew := IniRead("CapsLock+settings.ini", sectionValue, value, A_Space)
                    shortKey:=getShortSetKey(value)
                    _clsetsSec[shortKey]:={}
                    _t:=_clsetsSec[shortKey]
                    _t.fullKey:=value
                    _t.setValue:=valNew
                    CLSets["length"][sectionValue]++
                    ;  if(sectionValue!="TabHotString")
                        setsChanges[sectionValue].appended[value]:=valNew
                    isChange:=1
                }
            }
        }
        else ;如果不在QSearch,QRun,QWeb之中
        {
            for key,value in  _clsetsSec
            {
                valNew := IniRead("CapsLock+settings.ini", sectionValue, key, A_Space)
                if(valNew="") ;已删除
                {
                    ;在这里接直接删除CLSets的话，循环的index会被弄乱，跑完for才删除CLSets
                    setsChanges[sectionValue].deleted.Push(key)
                    isChange:=1
                }
                else
                {
                    if(value!=valNew)
                    {
                        ;  msgbox, % value . "@" . valNew
                        _clsetsSec[key]:=valNew
                        setsChanges[sectionValue].modified[key]:=valNew
                        isChange:=1
                    }
                }
            }

            for key, value in setsChanges[sectionValue].deleted
            {
                _clsetsSec.Delete(value)
                CLSets["length"][sectionValue]--
            }

            for key,value in keyArr
            {
                valOld:=_clsetsSec[value]
                if(!(valOld=0||valOld)) ;如果未声明过的变量， 新添加
                {
                    valNew := IniRead("CapsLock+settings.ini", sectionValue, value, A_Space)
                    _clsetsSec[value]:=valNew
                    CLSets["length"][sectionValue]++
                    setsChanges[sectionValue].appended[value]:=valNew
                    isChange:=1
                }
            }
        }

    }
return isChange
}


globalSettings() {
    global
    ;  scriptNameNoSuffix:=RegExReplace(A_ScriptName , "i)(\.ahk|\.exe)$")
    ;----------auto start-------------
    autostartLnk:=A_StartupCommon . "\CapsLock+.lnk"
    if(CLsets["global"]["autostart"]) ;如果开启开机自启动
    {
        if FileExist(autostartLnk)
        {
            FileGetShortcut(autostartLnk, &lnkTarget)
            if(lnkTarget!=A_ScriptFullPath)
                FileCreateShortcut(A_ScriptFullPath, autostartLnk, A_WorkingDir)
        }
        else
        {
            FileCreateShortcut(A_ScriptFullPath, autostartLnk, A_WorkingDir)
        }
    }
    else
    {
        if FileExist(autostartLnk)
        {
            FileDelete(autostartLnk)
        }
    }

    if(CLsets["Global"]["allowClipboard"]!="0")
        CLsets["Global"]["allowClipboard"]:=1

}

; 支持ctrl+alt+Capslock启动capslock+
setShortcutKey() {
    global
    startMenuLnk:=A_ProgramsCommon . "\CapsLock+.lnk"
    if FileExist(startMenuLnk)
    {
        FileGetShortcut(startMenuLnk, &lnkTarget)
        if(lnkTarget!=A_ScriptFullPath)
            FileCreateShortcut(A_ScriptFullPath, startMenuLnk, A_WorkingDir, , , , "Capslock")
    }
    else
    {
        FileCreateShortcut(A_ScriptFullPath, startMenuLnk, A_WorkingDir, , , , "Capslock")
    }
}

; caps+tab 热字串替换初始化；用拼接正则的方法实现关键字匹配
hotStringInit() {
    global
    global regexHotString:="iS)("
    for key,value in CLSets["TabHotString"]
    {
        regexHotString.="\Q" . key . "\E" . "|"
    }
    for key,value in CLSets["QRun"]
    {
        regexHotString.="\Q" . key . "\E" . "|"
    }
    for key,value in CLSets["QWeb"]
    {
        regexHotString.="\Q" . key . "\E" . "|"
    }
    regexHotString.=")$"
}

CLhotString()
{
    matchKey:=""
    if RegExMatch(A_Clipboard, regexHotString, &match)
        matchKey := match[0]
    if(matchKey)
    {
        if(CLSets["TabHotString"][matchKey])
        {
            temp:=RegExReplace(A_Clipboard, "\Q" . matchKey . "\E$", CLSets["TabHotString"][matchKey])
            temp := StrReplace(temp, "\n", "`n", false) ;替换换行符
            temp := StrReplace(temp, "\`n", "\n", false) ;有转义符的换回来
            A_Clipboard:=temp
        }
        else if(IsObject(CLSets["QRun"][matchKey]))
        {
            A_Clipboard:=RegExReplace(A_Clipboard, "\Q" . matchKey . "\E$", CLSets["QRun"][matchKey].setValue)
        }
        else
        {
            A_Clipboard:=RegExReplace(A_Clipboard, "\Q" . matchKey . "\E$", CLSets["QWeb"][matchKey].setValue)
        }
    }

    return matchKey
}
