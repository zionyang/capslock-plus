; Modified by zionyang for the CapsLock+ v2 fork on 2026-11-27, 2026-12-02, 2026-12-04.
; 1. Include the .ahk file(s) containing custom key functions here,
;   or just put the functions here.
;   * A key function must start with "keyFunc_" (case insensitive)

; 2. Add a setting under the [Keys] section in `CapsLock+settings.ini`

; Example:
; 1. There is a key function `keyFunc_example2` in demo.ahk.
; 2. Add below setting under the [Keys] section in `CapsLock+settings.ini`:
;   caps_f7=keyFunc_example2
; 3. Save, reload Capslock++ (CapsLock+F5)
; 4. Press `CapsLock+F7` to invoke the function

#Include %A_ScriptDir%\userAHK\demo.ahk

keyFunc_example1(){
  MsgBox("example1")
}

; end demo


#Include %A_ScriptDir%\userAHK\translate.ahk
registerUserKeyFunctions() {
    registerKeyFunctions(keyFunc_example1, keyFunc_example2, keyFunc_translate_cus)
}


; keyFunc_translate_cus is a compatibility alias defined in translate.ahk.
; It uses the paid Youdao API configured under [TTranslate].
; To bind it:
;   caps_f9=keyFunc_translate_cus
