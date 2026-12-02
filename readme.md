English | [中文](README_zh-CN.md)

---

> [!TIP]
> <a href="https://capslox.com"><img src="https://dl.capslox.com/static/assets/image/logo/capslox-app-logo_v3_128x128@2x.png" alt="Capslox" width="80" align="left"></a>
> **[Capslox](https://capslox.com) is the cross-platform successor to Capslock+.**
> Capslock+ enriched the Caps Lock key. Capslox extends that idea across your whole keyboard — drive cursor, text, windows and clipboards from home row, with a default keymap that works out of the box and layered shortcuts you can change per app. Available on macOS and Windows.

---

This branch uses AutoHotkey v2. The original source is available at the `legacy-v3.3.0.0` tag.

[Docs](https://capslox.com/capslock-plus/en.html)


## How to run the source code?

1. Install [AutoHotkey v2](https://www.autohotkey.com/) on Windows.
2. Get the source from this branch and run `CapsLock+.ahk` with the v2 interpreter.
3. CapsLock+ requests administrator privileges at startup and creates INI files beside the script. To migrate your settings, copy your existing `CapsLock+settings.ini` and window binding records to that directory.

Source mode reads `userAHK/` from the program directory at startup. Ahk2Exe expands
and embeds those `#Include` files when a compiled EXE is built. Editing
`userAHK/main.ahk` next to an existing EXE therefore does not change that EXE;
run the source for temporary changes, and rebuild to include them in the
single-file executable.

See the [AutoHotkey v2 user migration guide](docs/ahk-v2-user-migration.md) for
version differences, configuration reuse and verification limits. Engineering
test status and rollback details are in the
[migration and verification notes](docs/ahk-v2-migration.md).

## How to set a custom function to a hotkey?
1. Define a v2 function in `userAHK/main.ahk` and register it with `registerKeyFunctions` inside the existing `registerUserKeyFunctions()` function. The bundled `keyFunc_example2` is already registered.
2. Add below setting under the [Keys] section in `CapsLock+settings.ini`:
    `caps_f7=keyFunc_example2`
3. Save, reload Capslock+ (CapsLock+F5)
4. Press `CapsLock+F7` to invoke the function

Custom actions in the INI use the `keyFunc_` prefix. Names are case-insensitive. You can use a bare name, empty parentheses, or up to three CSV string arguments.

An example here:

### Replace Capslock+Q with Listary
Listary is a good app launcher, now I want to add two features to it:

1. Activate Listary with `CapsLock+Q`
2. I want to fill the selected text into the pop-up text input box

We can make it like this:

1. Copy the following code to `/userAHK/main.ahk`:
```ahk
keyFunc_listary() {
    selectedText := getSelText()
    SendInput("#{f}")
    if WinWait("ahk_exe Listary.exe", , 0.5) && selectedText {
        SendText("gg " selectedText)
        SendInput("{Home}")
    }
}
```

2. In the existing `registerUserKeyFunctions()` function, add `registerKeyFunctions(keyFunc_listary)`.
3. Set `caps_q=keyFunc_listary()` under `[Keys]` in `CapsLock+settings.ini`, save, and press `CapsLock+F5` to reload.

## How to modify the original functions?
`CapsLock+.ahk` is the entry file, library files are in the `/lib` folder,
the function of each file is as follows:

|Filename|Description|
|:---|:---|
|lib_bindWins.ahk|Window binding|
|lib_clQ.ahk|qbar|
|lib_clTab.ahk|CapsLock+Tab|
|lib_functions.ahk|Some utils|
|lib_init.ahk|Program initialization|
|lib_jsEval.ahk|The calculation function implemented by using the IE engine, required by Math Board and CapsLock+Tab|
|lib_json.ahk|json library|
|lib_keysFunction.ahk|All the key functions|
|lib_keysSet.ahk|Hotkey layouts|
|lib_loadAnimation.ahk|Loading animation when the program starts|
|lib_mathBoard.ahk|Math Board|
|lib_mouseSpeed.ahk|Mouse speed modification|
|lib_settings.ahk|Load the settings in CapsLock+settings.ini|
|lib_ydTrans.ahk|Youdao Translation|

