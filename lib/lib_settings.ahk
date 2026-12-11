; Modified by zionyang for the CapsLock+ v2 fork on 2026-11-27, 2026-12-02, 2026-12-04, 2026-12-06.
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
newSettingsChanges() {
    return {
        deleted: [],
        modified: newCaseInsensitiveMap(),
        appended: newCaseInsensitiveMap()
    }
}

settingsInit(checkStartup := false) {
    global settingsModifyTime, CLSets, setsChanges, iniSections
    global lang_settingsDemoFileContent_1, lang_settingsDemoFileContent_2
    CLSets := newCaseInsensitiveMap()
    CLSets["length"] := newCaseInsensitiveMap()
    setsChanges := newCaseInsensitiveMap()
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
        setsChanges[sectionValue] := newSettingsChanges()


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

    changed := newCaseInsensitiveMap()
    for section in iniSections {
        setsChanges[section] := newSettingsChanges()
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
    rows := IniRead(settingsFile, section, , "")

    current := newCaseInsensitiveMap()
    previous := CLSets.Has(section) ? CLSets[section] : newCaseInsensitiveMap()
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


globalSettings(autostartLnk := "") {
    if autostartLnk = ""
        autostartLnk := A_StartupCommon "\Capslock++.lnk"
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

; 支持ctrl+alt+Capslock启动 Capslock++
setShortcutKey(startMenuLnk := "") {
    static launchKey := 0x0614 ; Ctrl + Alt + VK_CAPITAL
    if startMenuLnk = ""
        startMenuLnk := A_ProgramsCommon "\Capslock++.lnk"
    SplitPath(startMenuLnk, &name, &menuDir)
    folder := ComObject("Shell.Application").NameSpace(menuDir)
    current := FileExist(startMenuLnk) ? folder.ParseName(name).GetLink : 0
    key := current ? current.Hotkey : 0
    retarget := !current || current.Path != A_ScriptFullPath

    legacyPath := menuDir "\CapsLock+.lnk"
    transfer := false
    if (key = 0 || key = launchKey) && FileExist(legacyPath) {
        ; A reused shortcut name alone does not identify a CapsLock+ installation.
        legacy := folder.ParseName("CapsLock+.lnk").GetLink
        oldTarget := legacy.Path
        SplitPath(oldTarget, &oldName)
        transfer := legacy.Hotkey = launchKey && (oldTarget = A_ScriptFullPath
            || RegExMatch(oldName, "i)^Capslock\+(?:_v\d+(?:\.\d+)+)?\.(?:exe|ahk)$"))
    }
    if !transfer && !retarget
        return

    if transfer {
        legacy.Hotkey := 0
        legacy.Save(legacyPath)
    }
    try {
        if !current {
            FileCreateShortcut(A_ScriptFullPath, startMenuLnk, A_WorkingDir, , , , "Capslock")
        } else {
            if retarget {
                current.Path := A_ScriptFullPath
                current.WorkingDirectory := A_WorkingDir
            }
            if !key || transfer
                current.Hotkey := launchKey
            current.Save(startMenuLnk)
        }
    } catch {
        if transfer {
            legacy.Hotkey := launchKey
            legacy.Save(legacyPath)
        }
        throw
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

CLhotString() {
    expanded := expandHotstring(A_Clipboard, &matchKey)
    if matchKey != ""
        A_Clipboard := expanded
    return matchKey
}

expandHotstring(text, &matchKey) {
    matchKey := ""
    if !RegExMatch(text, regexHotString, &match) || match[0] = ""
        return text
    matchKey := match[0]
    if CLSets["TabHotString"].Has(matchKey) {
        replacement := StrReplace(CLSets["TabHotString"][matchKey], "\n", "`n")
        replacement := StrReplace(replacement, "\`n", "\n")
    } else {
        entry := CLSets["QRun"][matchKey]
        if !IsObject(entry)
            entry := CLSets["QWeb"][matchKey]
        replacement := entry.setValue
    }
    return SubStr(text, 1, match.Pos - 1) . replacement
}
