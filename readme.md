# Capslock++

English | [简体中文](README_zh-CN.md)

Capslock++ is a Windows keyboard utility forked from Junkai Chen's CapsLock+ and maintained by zionyang under [GPLv2](LICENSE). This README was modified on 2026-11-27, 2026-12-02, 2026-12-03 and 2026-12-04. The fork replaced `capslock+icon.ico` on 2026-12-03. See the [third-party notices](THIRD-PARTY-NOTICES.md).

Hold CapsLock and press another key to move the cursor, select text, switch between clipboards or windows, or open Qbar to launch programs and search.

## AutoHotkey v2 migration status

Capslock++ starts its own version series at `0.1.0` and runs on AutoHotkey v2. The original CapsLock+ `3.3.0.0` uses AutoHotkey v1. Desktop comparisons are still in progress. The `legacy-v3.3.0.0` tag preserves the v1 source. New automated builds ship `Capslock++.exe` with license notices, the project source used for compilation, and the AutoHotkey interpreter source. See `build-manifest.json` for the source commit and EXE checksum.

- **Verified.** The source passed isolated checks with both 32-bit and 64-bit AutoHotkey 2.0.22. Desktop tests using the v2 source covered some hotkeys, clipboard operations, window switching and Qbar. The compiled EXE has been tested for startup and for reading existing INI settings and window bindings.
- **Still under test.** Full desktop testing of the compiled EXE is pending. Open cases include the order in which saved bindings activate windows and Excel clipboard data that uses delayed rendering.

### Migrating from v1

1. Back up the old program and your configuration. Copy `CapsLock+settings.ini` and `CapsLock+winsInfosRecorder.ini` into the v2 program directory to reuse your key bindings and window records. Keep the original INI encoding.
2. If you wrote v1 functions in `userAHK/`, port them to v2 and register them. Reload the script to pick up changes when running from source. For a standalone EXE, rebuild it to include the updated functions.
3. Exit the old instance before starting v2 so the two instances do not compete for global hotkeys. To roll back, exit v2 and start the backed-up version.

The [user migration guide](docs/ahk-v2-user-migration.md) covers configuration compatibility and in-place upgrades. The [migration and verification notes](docs/ahk-v2-migration.md) list test results by feature. Both documents are in Chinese.

## Running from source

1. Install [AutoHotkey v2](https://www.autohotkey.com/) on Windows.
2. Download or check out the full source tree from this branch and run `Capslock++.ahk` with the v2 interpreter. Normal startup requires administrator privileges.
3. On first run, Capslock++ creates the configuration files beside the script. Use `CapsLock+settingsDemo.ini` as a read-only reference and put your changes in `CapsLock+settings.ini`.

## Custom hotkeys

To try a binding, use the bundled `keyFunc_example1` action. Add or update this line in the `[Keys]` section of `CapsLock+settings.ini`.

```ini
caps_f7=keyFunc_example1
```

Save the file, press `CapsLock+F5` to reload, then press `CapsLock+F7`. A message box should display `example1`.

To add your own action, define a v2 function with a `keyFunc_` prefix in `userAHK/main.ahk` and register it by calling `registerKeyFunctions` inside the existing `registerUserKeyFunctions()`. Action names in the INI are case-insensitive. Use a bare name, empty parentheses, or up to three CSV string arguments in parentheses.

### Example custom keymap

These two maps show one user's CapsLock and CapsLock + left Alt layers. Click either image to see it at full size.

[![Custom keymap for the CapsLock layer](assets/keymaps/custom-capslock-en.png)](assets/keymaps/custom-capslock-en.png)

[![Custom keymap for the CapsLock + left Alt layer](assets/keymaps/custom-capslock-left-alt-en.png)](assets/keymaps/custom-capslock-left-alt-en.png)

To try the W key from these maps, add the following lines under `[Keys]`. CapsLock+W moves the cursor one word to the left. Holding left Alt as well moves it three words to the left.

```ini
caps_w=keyFunc_moveWordLeft
caps_lalt_w=keyFunc_moveWordLeft(3)
```

### Open Listary with CapsLock+Q

If you have configured `Win+F` to open Listary, this action opens it and types `gg ` followed by the selected text once the search window is active.

```ahk
keyFunc_listary() {
    selectedText := getSelText()
    SendInput("#f")
    if WinWaitActive("ahk_exe Listary.exe", , 0.5) && selectedText != "" {
        SendText("gg " selectedText)
        SendInput("{Home}")
    }
}
```

Put the function in `userAHK/main.ahk` and add `registerKeyFunctions(keyFunc_listary)` inside the existing `registerUserKeyFunctions()`. Set `caps_q=keyFunc_listary()` under `[Keys]`, save, and reload the script.

## Source layout

The entry point is [Capslock++.ahk](Capslock++.ahk). To change a built-in feature, start with the corresponding files below.

| Feature | Location |
| --- | --- |
| Initialization, settings and startup animation | `lib/lib_init.ahk`, `lib/lib_settings.ahk`, `lib/lib_loadAnimation.ahk` |
| Default key layouts, built-in actions and shared functions | `lib/lib_keysSet.ahk`, `lib/lib_keysFunction.ahk`, `lib/lib_functions.ahk` |
| Window binding, directional switching and transparency | `lib/lib_bindWins.ahk`, `lib/lib_winJump.ahk`, `lib/lib_winTransparent.ahk` |
| Mouse speed | `lib/lib_mouseSpeed.ahk` |
| Qbar and CapsLock+Tab | `lib/lib_clQ.ahk`, `lib/lib_clTab.ahk` |
| Math Board and JavaScript evaluation | `lib/lib_mathBoard.ahk`, `lib/lib_jsEval.ahk` |
| JSON parsing and Youdao translation | `lib/lib_json.ahk`, `lib/lib_ydTrans.ahk` |
| Interface strings and INI templates | `language/` |
