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
    }
}

;监控设置文件的修改，并作出改动
monitorSettingsFile() {
    global settingsModifyTime, needInitQ
    try lastWrite := FileGetTime("CapsLock+settings.ini")
    catch OSError
        return
    if lastWrite = settingsModifyTime
        return
    settingsModifyTime := lastWrite

    changed := lookup()
    for section in iniSections {
        setsChanges[section] := {deleted: [], modified: lookup(), appended: lookup()}
        changed[section] := settingsSectionInit(section)
    }
    globalChanges := setsChanges["Global"]
    if globalChanges.modified.Has("allowClipboard") && !CLSets["Global"]["allowClipboard"]
        activateClipboardSlot(0)
    if changed["Keys"] || globalChanges.modified.Has("default_hotkey_scheme")
        keysInit()
    for changes in [globalChanges.deleted, globalChanges.modified, globalChanges.appended] {
        for key, value in changes {
            option := changes is Array ? value : key
            if option = "autostart"
                SetTimer(globalSettings, -1)
            else if option = "loadScript"
                SetTimer(jsEval_init, -1)
        }
    }
    if changed["TabHotString"] || changed["QWeb"] || changed["QRun"]
        hotStringInit()
    if changed["TTranslate"]
        SetTimer(youdaoApiInit, -1)
    if changed["QStyle"] {
        needInitQ := true
        CLq()
    } else if changed["QSearch"] || changed["QWeb"] || changed["QRun"] {
        QListIconInit()
    }
}

getShortSetKey(str) {
    return RegExReplace(str, "\s*<.*>$")
}

settingsSectionInit(section) {
    settingsFile := "CapsLock+settings.ini"
    qbarSection := section = "QSearch" || section = "QRun" || section = "QWeb"
    try rows := IniRead(settingsFile, section)
    catch OSError
        rows := ""

    current := lookup()
    previous := CLSets.Has(section) ? CLSets[section] : lookup()
    changes := setsChanges[section]
    for row in StrSplit(rows, "`n") {
        if !(separator := InStr(row, "="))
            continue
        name := Trim(SubStr(row, 1, separator - 1))
        value := IniRead(settingsFile, section, name, "")
        if section = "Keys" && !RegExMatch(value, "i)^keyFunc_")
            continue
        if !qbarSection {
            current[name] := value
            continue
        }
        key := getShortSetKey(name)
        old := previous[key]
        current[key] := IsObject(old) && old.fullKey == name && old.setValue == value
            ? old : {fullKey: name, setValue: value}
    }
    if section = "Global" {
        current["allowClipboard"] := current["allowClipboard"] != "0" ? 1 : 0
        if !current["default_hotkey_scheme"]
            current["default_hotkey_scheme"] := "capslox"
    }

    for key, old in previous {
        if !current.Has(key) {
            changes.deleted.Push(qbarSection ? old.fullKey : key)
        } else if qbarSection {
            entry := current[key]
            if !(old.fullKey == entry.fullKey) {
                changes.deleted.Push(old.fullKey)
                changes.appended[entry.fullKey] := entry.setValue
            } else if !(old.setValue == entry.setValue) {
                changes.modified[entry.fullKey] := entry.setValue
            }
        } else if !(old == current[key]) {
            changes.modified[key] := current[key]
        }
    }
    for key, entry in current {
        if !previous.Has(key)
            changes.appended[qbarSection ? entry.fullKey : key] := qbarSection ? entry.setValue : entry
    }
    CLSets[section] := current
    CLSets["length"][section] := current.Count
    return changes.deleted.Length || changes.modified.Count || changes.appended.Count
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
