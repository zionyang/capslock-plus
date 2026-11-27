bindWinsInit() {
    global
    winsInfos := []
    winTapCounts := lookup()
    winTapCounts["tapBtn"] := -1
    winTapedX := -1
    lastActiveWinId := 0
    ;标志有没获取过窗口信息，因为判断多次敲击需要等待时间，
    ;超时了才执行绑定程序，在等待时间中唤醒绑定窗口会造成绑定失败，
    ;所以增加一个标志，当唤醒窗口时，标志不假则立刻执行一次绑定程序
    global gettingWinInfo:=0

    initWinsInfos(n)
    {
        global winsInfos
        slots := {class: [], exe: [], id: [], bindType: 0}
        for items in [slots.class, slots.exe, slots.id]
            items.Default := ""
        winsInfos.Push(slots)


        return
    }

    if !FileExist("CapsLock+winsInfosRecorder.ini")
    {
        FileAppend(lang_winsInfosRecorderIniInit, "CapsLock+winsInfosRecorder.ini", "UTF-16")
    }
    lang_winsInfosRecorderIniInit:=""

    infosSections := IniRead("CapsLock+winsInfosRecorder.ini", , , A_Space)
    sectionArr := StrSplit(infosSections, "`n")
    Loop 21
        initWinsInfos(A_index)
    ;  {
    ;  		_t:="group" . A_index-1 ;-1：把索引从1开始换成0开始
    ;      winsInfos[_t]:={}
    ;      winsInfos[_t].class:={}
    ;      winsInfos[_t].exe:={}
    ;      winsInfos[_t].id:={}
    ;  }
    ;取出winsInfosRecorder.ini里的数据，数组存着
    for sectionKey,sectionValue in sectionArr
    {
        if !IsInteger(sectionValue)
            continue
        group := Integer(sectionValue) + 1
        if !winsInfos.Has(group)
            continue
        ;~ winsInfos[sectionValue].length:=0
        infosKeys := IniRead("CapsLock+winsInfosRecorder.ini", sectionValue, , A_Space)
        infosKeys:=RegExReplace(infosKeys, "m`n)=.*$")
        keyArr := infosKeys = "" ? [] : StrSplit(infosKeys, "`n")
        for key,keyValue in keyArr
        {
            infos := IniRead("CapsLock+winsInfosRecorder.ini", sectionValue, keyValue, A_Space)
            if(keyValue="bindType") ;如果是bindType则直接记录，否则是class,exe,id，再开多一维数组记录
            {
                winsInfos[group].bindType:=infos
            }
            else
            {
                ni:=StrSplit(keyValue, "_") ;name and id
                if ni.Length != 2 || !IsInteger(ni[2]) || !(ni[1] = "class" || ni[1] = "exe" || ni[1] = "id")
                    continue
                field := ni[1]
                items := winsInfos[group].%field%
                slot := Integer(ni[2]) + 1
                if items.Length < slot
                    items.Length := slot
                items[slot] := field = "id" && IsNumber(infos) ? Integer(infos) : infos
            }
        }
    }

}
;=function=start============================================================================
getWinInfo(btnx, bindType)
{
  winId:=WinExist("A") ;获取id
  winClass := WinGetClass(winId) ;获取该id窗口的class
  winExe := WinGetProcessPath(winId) ;获取该id窗口的path
  infosGx:=winsInfos[btnx + 1] ;记录到窗口绑定变量
  if(bindType==1) ;如果是单窗口绑定
  {
    ;~ if(winId==infosGx.id.0) ;如果重复绑定，不执行
      ;~ return
    infosGx.bindType:=1
    if !infosGx.id.Length
        for items in [infosGx.id, infosGx.class, infosGx.exe]
            items.Length := 1
    infosGx.id[1] := winId
    infosGx.class[1]:=winClass
    infosGx.exe[1]:=winExe
    if FileExist("CapsLock+winsInfosRecorder.ini")
    {
      IniWrite(1, "CapsLock+winsInfosRecorder.ini", btnx, "bindType") ;写入bindType到ini
      IniWrite(winClass, "CapsLock+winsInfosRecorder.ini", btnx, "class_0") ;写入class到ini
      IniWrite(winExe, "CapsLock+winsInfosRecorder.ini", btnx, "exe_0") ;写入path到ini
      IniWrite(winId, "CapsLock+winsInfosRecorder.ini", btnx, "id_0") ;写入id到ini
    }
    else
    {
      MsgBox(lang_bw_noWIRini)
      return
    }
    Loop Max(infosGx.id.Length - 1, 0) ;除了第0个，其他都删掉
    {
      ;~ SendInput, % A_Index
      IniDelete("CapsLock+winsInfosRecorder.ini", btnx, "class_" . A_Index)
      IniDelete("CapsLock+winsInfosRecorder.ini", btnx, "exe_" . A_Index)
      IniDelete("CapsLock+winsInfosRecorder.ini", btnx, "id_" . A_Index)
      infosGx.class.RemoveAt(2)
      infosGx.exe.RemoveAt(2)
      infosGx.id.RemoveAt(2)
    }
    ;~ infosGx.length:=1
    return
  }

  else if(bindType==2) ;如果多窗口绑定
  {
    if(infosGx.bindType==3) ;如果现在的绑定模式是3，先清空，再绑上第一个窗口
    {
      infosGx.class[1]:=winClass
      infosGx.exe[1]:=winExe
      infosGx.id[1]:=winId

      IniWrite(winClass, "CapsLock+winsInfosRecorder.ini", btnx, "class_0") ;写入class到ini
      IniWrite(winExe, "CapsLock+winsInfosRecorder.ini", btnx, "exe_0") ;写入path到ini
      IniWrite(winId, "CapsLock+winsInfosRecorder.ini", btnx, "id_0") ;写入id到ini

      Loop Max(infosGx.id.Length - 1, 0) ;除了第0个，其他都删掉
      {
        IniDelete("CapsLock+winsInfosRecorder.ini", btnx, "class_" . A_Index)
        IniDelete("CapsLock+winsInfosRecorder.ini", btnx, "exe_" . A_Index)
        IniDelete("CapsLock+winsInfosRecorder.ini", btnx, "id_" . A_Index)
        infosGx.class.RemoveAt(2)
        infosGx.exe.RemoveAt(2)
        infosGx.id.RemoveAt(2)
      }
      infosGx.bindType:=1
    }
    else ;否则就是模式1或2，直接在现有窗口基础上添加就行
    {
      index:=infosGx.id.Length
      Loop index ;查重，如果是已有的窗口，不添加
      {
        if(winId==infosGx.id[A_Index])
          return
      }
      ;~ SendInput, % index
      infosGx.class.Push(winClass)
      infosGx.exe.Push(winExe)
      infosGx.id.Push(winId)

      IniWrite(winClass, "CapsLock+winsInfosRecorder.ini", btnx, "class_" . index) ;写入class到ini
      IniWrite(winExe, "CapsLock+winsInfosRecorder.ini", btnx, "exe_" . index) ;写入path到ini
      IniWrite(winId, "CapsLock+winsInfosRecorder.ini", btnx, "id_" . index) ;写入id到ini

      infosGx.bindType:=2
    }
    IniWrite(2, "CapsLock+winsInfosRecorder.ini", btnx, "bindType") ;写入bindType到ini
  }

  else if(bindType==3) ;如果单程序全窗口绑定
  {
    infosGx.bindType:=3
    winList := WinGetList("ahk_class " . winClass . " ahk_exe " . winExe)
    uselessLength:=infosGx.id.Length-winList.Length ;多余无用的数据有多少条(原本的-新增的)
    if !infosGx.class.Length
        infosGx.class.Length := infosGx.exe.Length := 1
    infosGx.class[1] := winClass
    infosGx.exe[1]:=winExe
    Loop winList.Length ;全部id分配到变量里
    {
      if infosGx.id.Length < A_Index
          infosGx.id.Length := A_Index
      infosGx.id[A_Index] := winList[A_Index]
    }
    IniWrite(winClass, "CapsLock+winsInfosRecorder.ini", btnx, "class_0") ;写入class到ini
    IniWrite(winExe, "CapsLock+winsInfosRecorder.ini", btnx, "exe_0") ;写入path到ini
    Loop winList.Length ;全部id写到ini里， 不知道写入会不会造成程序等待，所以和分配变量分开两个loop进行
    {
      index:=A_Index-1
      IniWrite(winList[A_Index], "CapsLock+winsInfosRecorder.ini", btnx, "id_" . index) ;写入id到ini
    }
    Loop uselessLength ;除了前面刚刚写入的，其他有多的话都删掉
    {
      index:=winList.Length+uselessLength-A_Index
      ;~ SendInput, % index
      try infosGx.class.RemoveAt(index + 1)
      try infosGx.exe.RemoveAt(index + 1)
      try infosGx.id.RemoveAt(index + 1)
      IniDelete("CapsLock+winsInfosRecorder.ini", btnx, "class_" . index)
      IniDelete("CapsLock+winsInfosRecorder.ini", btnx, "exe_" . index)
      IniDelete("CapsLock+winsInfosRecorder.ini", btnx, "id_" . index)
    }
    IniWrite(3, "CapsLock+winsInfosRecorder.ini", btnx, "bindType") ;写入bindType到ini
    ;~ infosGx.length:=winList
  }
  return
}


activateWinAction(btnx)
{
  global
  ;如果正在获取窗口信息，立刻执行窗口绑定程序
  if(gettingWinInfo)
    doGetWinInfo()

  infosGx:=winsInfos[btnx + 1]
   ;;;;;;;;;;;;;;;;;;;;;;;;;;;如果该按键上只绑了一个窗口

  if(infosGx.bindType==1)
  {

    tempId:=infosGx.id[1]
    if !WinExist(tempId)
    {
      tempClass:=infosGx.class[1]
      tempExe:=infosGx.exe[1]
      tempId := WinExist("ahk_exe " . tempExe . " ahk_class " . tempClass)
      if(tempId)
      {
        IniWrite(tempId, "CapsLock+winsInfosRecorder.ini", btnx, "id_0")
      }
      Else
      {
        if FileExist(tempExe)
        {
          Run(tempExe)
        }
        Return
      }
    }
    if WinActive(tempId)
    {
      WinMinimize(tempId)
      if(lastActiveWinId!="" && lastActiveWinId!=tempId)
        WinActivate(lastActiveWinId)
      return
    }

    lastActiveWinId:=WinExist("A")
    WinActivate(tempId)
    return
  }
  ;;;;;;;;;;;;如果该按键上绑了多个独立窗口
  if(infosGx.bindType==2)
  {
    winTapedX:=btnx ;将按下标记设置为当前按键

    ;变量中的窗口被关掉的清除掉
    maxIndex:=infosGx.id.Length
    Loop maxIndex+1
    {
      index:=maxIndex+1-A_Index
      tempId:=infosGx.id[index + 1]
      if !WinExist(tempId)
      {
        try infosGx.class.RemoveAt(index + 1)
        try infosGx.exe.RemoveAt(index + 1)
        try infosGx.id.RemoveAt(index + 1)
        IniDelete("CapsLock+winsInfosRecorder.ini", btnx, "class_" . index)
        IniDelete("CapsLock+winsInfosRecorder.ini", btnx, "exe_" . index)
        IniDelete("CapsLock+winsInfosRecorder.ini", btnx, "id_" . index)
      }
    }

    ;如果绑定组中只剩一个窗口，自动转换成bindType1
    if(infosGx.id.Length=1)
    {
      IniWrite(1, "CapsLock+winsInfosRecorder.ini", btnx, "bindType") ;写入bindType到ini
      infosGx.bindType:=1
      tempId:=infosGx.id[1]
      if WinActive(tempId)
      {
        WinMinimize(tempId)
        return
      }
      WinActivate(tempId)
      return
    }

    ;判断当前激活窗口id是否id组中的一个,是的话，激活它的下一个窗口，都不是的话，激活第一个
    actWinId:=WinExist("A")
    Loop infosGx.id.Length
    {
      if(infosGx.id[A_Index]=actWinId)
      {
        if(A_Index=infosGx.id.Length) ;如果最后一个窗口才是激活的，那就激活第一个窗口
        {
          tempId:=infosGx.id[1]
          WinActivate(tempId)
          return
        }
        tempId:=infosGx.id[A_Index + 1]
        WinActivate(tempId)
        return
      }
    }
    tempId:=infosGx.id[1]
    WinActivate(tempId)
    return
  }

  if(infosGx.bindType==3) ;如果该按键绑定了某程序所有窗口
  {
    winTapedX:=btnx ;将按下标记设置为当前按键
    tempClass:=infosGx.class[1]
    tempExe:=infosGx.exe[1]

    ;变量中的窗口被关掉的清除掉
    maxIndex:=infosGx.id.Length
    Loop maxIndex+1
    {
      index:=maxIndex+1-A_Index
      tempId:=infosGx.id[index + 1]
      if !WinExist(tempId)
      {
        try infosGx.id.RemoveAt(index + 1)
      }
    }

    ;判断现有的某程序的窗口是否增加，有的话添加到变量中
    winList := WinGetList("ahk_class " . tempClass . " ahk_exe " . tempExe)
    Loop winList.Length
    {
      idx:=winList[A_Index]
      isExist:=0
      Loop infosGx.id.Length
      {
        if(idx=infosGx.id[A_Index])
        {
          isExist:=1
          break
        }
      }
      if(!isExist)
      {
        infosGx.id.Push(idx)
      }
    }

    ;如果当前没有该程序的任何窗口，启动程序
    if(infosGx.id.Length=0)
    {
      if FileExist(tempExe)
      {
        Run(tempExe)
      }
      Return
    }
    ;if only one windows
    else if(infosGx.id.Length=1)
    {
      tempId:=infosGx.id[1]
      if WinActive(tempId)
      {
        WinMinimize(tempId)
        return
      }
      WinActivate(tempId)
      return
    }

    ;判断当前激活窗口id是否id组中的一个,是的话，激活它的下一个窗口，都不是的话，激活第一个
    actWinId:=WinExist("A")
    Loop infosGx.id.Length
    {
      if(infosGx.id[A_Index]=actWinId)
      {
        if(A_Index=infosGx.id.Length) ;如果最后一个窗口才是激活的，那就激活第一个窗口
        {
          tempId:=infosGx.id[1]
          WinActivate(tempId)
          return
        }
        tempId:=infosGx.id[A_Index + 1]
        WinActivate(tempId)
        return
      }
    }
    tempId:=infosGx.id[1]
    WinActivate(tempId)
    return
  }
}

;当放开CapsLock后，对窗口排序，当前激活的窗口排到窗口组的第一位
winsSort(btnx)
{
  global
  infosGx:=winsInfos[btnx + 1]
  Loop infosGx.id.Length
  {
    actWinId:=WinExist("A")
    if(infosGx.id[A_Index]=actWinId)
    {
      ;~ MsgBox, % infosGx.id[A_Index-1]
      infosGx.id.InsertAt(1, infosGx.id.RemoveAt(A_Index))
    }
  }
  winTapedX:=-1 ;重置标记
  return
}


tapTimes(btnx) ;判断敲击次数,绑定按键的入口函数，判断完敲击次数会调用doGetWinInfo，再调用getWinInfo
{
  global
  gettingWinInfo:=1
  SetTimer(doGetWinInfo, -500)
  winTapCounts["tapBtn"]:=btnx ;记录按下了哪个按键
  if(winTapCounts["btn" .  btnx]<1)
  {
    winTapCounts["btn" .  btnx]:=1
  }
  if(A_ThisHotkey = A_PriorHotkey && A_TimeSincePriorHotkey < 500)
  {
    if(winTapCounts["btn" .  btnx]<2)
    {
      winTapCounts["btn" .  btnx]:=2
    }
    else
    {
      winTapCounts["btn" .  btnx]:=3
      ;~ gosub, doGetWinInfo
    }
  }
  return
}


doGetWinInfo() {
    global
    SetTimer(doGetWinInfo, 0)
    winBtnx:=winTapCounts["tapBtn"]
    tTapTimesx:=winTapCounts["btn" . winBtnx]
    if(tTapTimesx>0&&winBtnx>-1)
    {
      getWinInfo(winBtnx, tTapTimesx)
      ;~ SendInput, % winBtnx . "@" . tTapTimesx0@2
    }
    winTapCounts["btn" . winBtnx]:=0 ;重置敲击次数
    winTapCounts["tapBtn"]:=-1 ;重置winBtnx
    gettingWinInfo:=0
}

;=function=end============================================================================
