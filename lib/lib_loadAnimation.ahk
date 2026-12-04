; Modified by zionyang for the CapsLock+ v2 fork on 2026-11-27, 2026-12-04.
showLoading() {
    global
    ;~ global
    ;~ LoadingChar:=["—","/","|","\"]
    ;~ LoadingChar:=["1","2","3","4","5","6","7","8"]
    LoadingChar:=[   "_('<------"
                    ," _('=-----"
                    ," _('<-----"
                    ,"  _('=----"
                    ,"  _('<----"
                    ,"   _('=---"
                    ,"   _('<---"
                    ,"    _('=--"
                    ,"    _('<--"
                    ,"     _('=-"
                    ,"     _('<-"
                    ,"      _(*="
                    ,"------_(*="
                    ,"------_(^<"
                    ,"------_(^<"
                    ,"------ |  "
                    ,"------>')_"
                    ,"-----=')_ "
                    ,"----->')_ "
                    ,"----=')_  "
                    ,"---->')_  "
                    ,"---=')_   "
                    ,"--->')_   "
                    ,"--=')_    "
                    ,"-->')_    "
                    ,"-=')_     "
                    ,"->')_     "
                    ,"=*)_      "
                    ,"=*)_------"
                    ,">^)_------"
                    ,">^)_------"
                    ,"  | ------"]
    ;  LoadingChar:=[   "=---------"
    ;                  ,"-=--------"
    ;                  ,"--=-------"
    ;                  ,"---=------"
    ;                  ,"----=-----"
    ;                  ,"-----=----"
    ;                  ,"------=---"
    ;                  ,"-------=--"
    ;                  ,"--------=-"
    ;                  ,"---------="
    ;                  ,"--------=-"
    ;                  ,"-------=--"
    ;                  ,"------=---"
    ;                  ,"-----=----"
    ;                  ,"----=-----"
    ;                  ,"---=------"
    ;                  ,"--=-------"
    ;                  ,"-=--------"]
    loadingGui := Gui("-Caption +AlwaysOnTop +Owner")
    for font in ["Lucida Console", "Fixedsys", "Courier New", "Source Code Pro", "Consolas"]
        loadingGui.SetFont("s12 c555555", font)
    loadingText := loadingGui.AddText("h20 w100 Center", LoadingChar[1])
    loadingGui.BackColor := "FFFFFF"
    loadingGui.Show("Center NA")
    WinSetTransparent(230, loadingGui.Hwnd)


    charIndex := 1
    SetTimer(changeLoadingChar, 250, 777) ;优先级777
}


hideLoading() {
    global
    SetTimer(changeLoadingChar, 0)
    loadingGui.Destroy()
}


changeLoadingChar() {
    global
    charIndex := Mod(charIndex, LoadingChar.Length) + 1
    loadingText.Text := LoadingChar[charIndex]
    return

}
