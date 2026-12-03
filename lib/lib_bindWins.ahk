; Modified by zionyang for the CapsLock+ v2 fork on 2026-11-27, 2026-12-04.
bindWinsInit() {
    global winsInfos := Map(), winTapedX := -1, lastActiveWinId := 0
    global winTapButton := -1, winTapCount := 0
    file := "CapsLock+winsInfosRecorder.ini"
    if !FileExist(file)
        FileAppend(lang_winsInfosRecorderIniInit, file, "UTF-16")

    for section in StrSplit(IniRead(file, , , ""), "`n", "`r") {
        if !RegExMatch(section, "^\d+$")
            continue
        group := newBoundGroup()
        type := IniRead(file, section, "bindType", "")
        group.type := RegExMatch(type, "^[1-3]$") ? Integer(type) : 0
        slots := Map(), order := ""
        for line in StrSplit(IniRead(file, section, , ""), "`n", "`r") {
            if !RegExMatch(line, "i)^(class|exe|id)_(\d+)=(.*)$", &field)
                continue
            index := Integer(field[2])
            if !slots.Has(index) {
                slots[index] := {id: 0, class: "", exe: ""}
                order .= index "`n"
            }
            key := StrLower(field[1])
            value := IniRead(file, section, key "_" field[2], "")
            slots[index].%key% := key = "id" ? (IsInteger(value) ? Integer(value) : 0) : value
        }
        if group.type = 3 && slots.Has(0) {
            group.class := slots[0].class
            group.exe := slots[0].exe
        }
        Loop Parse Sort(RTrim(order, "`n"), "N"), "`n" {
            row := slots[Integer(A_LoopField)]
            if row.id > 0 || row.exe != "" || row.class != ""
                group.windows.Push(row)
        }
        winsInfos[Integer(section)] := group
    }
}

newBoundGroup(type := 0, windows := unset, class := "", exe := "") {
    return {type: type, windows: windows ?? [], class: class, exe: exe}
}

saveBoundGroup(button, group) {
    file := "CapsLock+winsInfosRecorder.ini"
    pairs := "bindType=" group.type
    if group.type = 3
        pairs .= "`nclass_0=" group.class "`nexe_0=" group.exe
    for index, row in group.windows {
        slot := index - 1
        if group.type != 3
            pairs .= "`nclass_" slot "=" row.class "`nexe_" slot "=" row.exe
        pairs .= "`nid_" slot "=" row.id
    }
    for line in StrSplit(IniRead(file, button, , ""), "`n", "`r")
        if line != "" && !RegExMatch(line, "i)^(bindType|(?:class|exe|id)_\d+)=")
            pairs .= "`n" line
    IniWrite(pairs, file, button)
    winsInfos[button] := group
}

getWinInfo(button, type, hwnd := 0) {
    hwnd := hwnd ? hwnd : WinExist("A")
    if !hwnd
        return
    try row := {id: hwnd, class: WinGetClass(hwnd), exe: WinGetProcessPath(hwnd)}
    catch TargetError
        return
    previous := winsInfos.Get(Integer(button), newBoundGroup())
    if type = 1 || (type = 2 && previous.type = 3) {
        group := newBoundGroup(1, [row])
    } else if type = 2 {
        rows := previous.windows.Clone()
        for bound in rows
            if bound.id = row.id
                return
        rows.Push(row)
        group := newBoundGroup(2, rows)
    } else if type = 3 {
        rows := []
        for id in WinGetList(bindingWindowCriteria(row.class, row.exe))
            rows.Push({id: id, class: "", exe: ""})
        group := newBoundGroup(3, rows, row.class, row.exe)
    } else {
        return
    }
    saveBoundGroup(Integer(button), group)
}

bindingWindowCriteria(class, exe) {
    return "ahk_class " class " ahk_exe " exe
}

boundWindowExists(id, class, exe) {
    ; A stored HWND can be assigned to a different process after the old window closes.
    return id > 0 && class != "" && exe != ""
        && WinExist("ahk_id " id " " bindingWindowCriteria(class, exe))
}

activateWinAction(button) {
    global lastActiveWinId, winTapedX
    if winTapButton >= 0
        doGetWinInfo()

    button := Integer(button)
    group := winsInfos.Get(button, newBoundGroup())
    if group.type = 1 && group.windows.Length {
        row := group.windows[1]
        if !boundWindowExists(row.id, row.class, row.exe) {
            id := row.class != "" && row.exe != "" ? WinExist(bindingWindowCriteria(row.class, row.exe)) : 0
            if !id {
                if FileExist(row.exe)
                    Run(row.exe)
                return
            }
            saveBoundGroup(button, newBoundGroup(1, [{id: id, class: row.class, exe: row.exe}]))
        } else {
            id := row.id
        }
        if WinActive(id) {
            WinMinimize(id)
            if lastActiveWinId && lastActiveWinId != id && WinExist("ahk_id " lastActiveWinId)
                WinActivate(lastActiveWinId)
            return
        }
        lastActiveWinId := WinExist("A")
        WinActivate(id)
        return
    }
    if group.type != 2 && group.type != 3
        return

    rows := []
    for row in group.windows {
        class := group.type = 3 ? group.class : row.class
        exe := group.type = 3 ? group.exe : row.exe
        if boundWindowExists(row.id, class, exe)
            rows.Push(row)
    }
    if group.type = 2 {
        if rows.Length != group.windows.Length {
            group := newBoundGroup(Min(rows.Length, 2), rows)
            saveBoundGroup(button, group)
        }
    } else {
        if group.class != "" && group.exe != "" {
            for id in WinGetList(bindingWindowCriteria(group.class, group.exe))
                if !hasBoundWindow(rows, id)
                    rows.Push({id: id, class: "", exe: ""})
        }
        group.windows := rows
        if !rows.Length && FileExist(group.exe)
            Run(group.exe)
    }
    winTapedX := rows.Length > 1 ? button : -1
    if !rows.Length
        return
    if rows.Length = 1 && WinActive(rows[1].id)
        WinMinimize(rows[1].id)
    else
        WinActivate(nextBoundWindow(rows, WinExist("A")))
}

hasBoundWindow(rows, id) {
    for index, row in rows
        if row.id = id
            return index
    return 0
}

nextBoundWindow(rows, activeId) {
    return rows[Mod(hasBoundWindow(rows, activeId), rows.Length) + 1].id
}

; 释放 CapsLock 时，把刚选中的窗口移到本组开头。
winsSort(button, activeId := 0) {
    global winTapedX := -1
    group := winsInfos.Get(Integer(button), newBoundGroup())
    if index := hasBoundWindow(group.windows, activeId ? activeId : WinExist("A"))
        group.windows.InsertAt(1, group.windows.RemoveAt(index))
}

tapTimes(button) {
    global winTapButton, winTapCount
    button := Integer(button)
    if winTapButton = button && A_ThisHotkey = A_PriorHotkey && A_TimeSincePriorHotkey < 500
        winTapCount := Min(winTapCount + 1, 3)
    else
        winTapCount := 1
    winTapButton := button
    SetTimer(doGetWinInfo, -500)
}

doGetWinInfo() {
    global winTapButton, winTapCount
    SetTimer(doGetWinInfo, 0)
    button := winTapButton, count := winTapCount
    winTapButton := -1, winTapCount := 0
    if button >= 0
        getWinInfo(button, count)
}
