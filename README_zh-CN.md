# Capslock++

[English](readme.md) | 简体中文

Capslock++ 是 zionyang 基于 Junkai Chen 的 CapsLock+ 开发的 Windows 键盘工具，沿用 [GPLv2](LICENSE)。本说明修改于 2026-11-27、12-02、12-03、12-04。2026-12-03 更换了 `capslock+icon.ico`。第三方代码的来源见[许可说明](THIRD-PARTY-NOTICES.md)。

按住 CapsLock，再配合其他键，可以移动光标、选取文字、切换剪贴板和窗口，也可以用 Qbar 启动程序或搜索。

## AutoHotkey v2 迁移状态

Capslock++ 从 `0.1.0` 开始独立编号，使用 AutoHotkey v2。原版 CapsLock+ 的版本号是 `3.3.0.0`，使用 AutoHotkey v1。目前仍在核对两版在实际应用中的行为差异。旧版源码保存在 `legacy-v3.3.0.0` 标签。自动构建包随 `Capslock++.exe` 附带许可证、本次编译使用的项目源码和 AutoHotkey 解释器源码。`build-manifest.json` 记录了源码提交和 EXE 校验值。

- **已验证**　源码通过了 AutoHotkey 2.0.22 的 32 位和 64 位隔离检查。部分快捷键、剪贴板、窗口切换和 Qbar 操作已用 v2 源码在 Windows 桌面实测。编译版已验证能启动并读取旧 INI 和窗口绑定记录。
- **仍待验证**　最终 EXE 尚待逐项桌面测试。旧窗口绑定在实际使用中的切换顺序、Excel 延迟生成的剪贴板内容也在待验清单中。

### 从旧版迁移

1. 备份旧版程序和个人配置。将 `CapsLock+settings.ini` 和 `CapsLock+winsInfosRecorder.ini` 的副本放到 v2 程序目录即可沿用原有键位和窗口绑定。INI 无需转码。
2. 如果在 `userAHK/` 中写过 v1 函数，将函数改为 v2 语法并注册。运行源码时，重载即可应用修改。使用单文件 EXE 时，需要重新编译才能纳入改动。
3. 试用前先退出旧版，以免两个实例争用全局热键。需要回退时，退出 v2，再启动备份的旧版。

配置兼容性和升级步骤见[用户迁移指南](docs/ahk-v2-user-migration.md)。各项实测结果见[迁移与验收记录](docs/ahk-v2-migration.md)。

## 运行源码

1. 在 Windows 上安装 [AutoHotkey v2](https://www.autohotkey.com/)。
2. 下载或检出本分支的完整源码，用 v2 解释器运行 `Capslock++.ahk`。正常启动需要管理员权限。
3. 首次启动会在脚本目录生成配置文件。`CapsLock+settingsDemo.ini` 是只读示例，个人设置写入 `CapsLock+settings.ini`。

## 自定义热键

可以先用内置的 `keyFunc_example1` 试一下绑定。在 `CapsLock+settings.ini` 的 `[Keys]` 节添加或修改下面这行设置。

```ini
caps_f7=keyFunc_example1
```

保存后按 `CapsLock+F5` 重载，再按 `CapsLock+F7`，应弹出显示 `example1` 的消息框。

添加自己的动作时，在 `userAHK/main.ahk` 定义以 `keyFunc_` 开头的 v2 函数，并在已有的 `registerUserKeyFunctions()` 中调用 `registerKeyFunctions` 注册它。INI 中的动作名不区分大小写，可以只写函数名、加空括号，或在括号内按 CSV 格式传入最多三个字符串参数。

### 个人键位示例

下面两张图来自同一份个人配置，分别展示按住 CapsLock 和同时按住 CapsLock 与左 Alt 时的键位。点击图片可查看原图。

[![CapsLock 层的自定义键位图](assets/keymaps/custom-capslock.png)](assets/keymaps/custom-capslock.png)

[![CapsLock + 左 Alt 层的自定义键位图](assets/keymaps/custom-capslock-left-alt.png)](assets/keymaps/custom-capslock-left-alt.png)

以图中的 W 键为例，在 `[Keys]` 中加入下面两行，CapsLock+W 会向左移动一个词，同时按住左 Alt 则向左移动三个词。

```ini
caps_w=keyFunc_moveWordLeft
caps_lalt_w=keyFunc_moveWordLeft(3)
```

### 用 CapsLock+Q 打开 Listary

如果已将 Listary 的呼出快捷键设为 `Win+F`，下面的动作会打开 Listary，并在搜索框获得焦点后填入 `gg ` 和当前选中的文字。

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

将函数放入 `userAHK/main.ahk`，在已有的 `registerUserKeyFunctions()` 中加入 `registerKeyFunctions(keyFunc_listary)`。然后在 `[Keys]` 中设置 `caps_q=keyFunc_listary()`，保存并重载源码。

## 源码导航

程序入口是 [Capslock++.ahk](Capslock++.ahk)。修改内置功能时，可以从下列文件入手。

| 功能 | 位置 |
| --- | --- |
| 初始化、配置读取和启动动画 | `lib/lib_init.ahk`、`lib/lib_settings.ahk`、`lib/lib_loadAnimation.ahk` |
| 默认键位、内置动作和共用函数 | `lib/lib_keysSet.ahk`、`lib/lib_keysFunction.ahk`、`lib/lib_functions.ahk` |
| 窗口绑定、方向切换和透明度 | `lib/lib_bindWins.ahk`、`lib/lib_winJump.ahk`、`lib/lib_winTransparent.ahk` |
| 鼠标速度 | `lib/lib_mouseSpeed.ahk` |
| Qbar 和 CapsLock+Tab | `lib/lib_clQ.ahk`、`lib/lib_clTab.ahk` |
| 计算板和 JavaScript 求值 | `lib/lib_mathBoard.ahk`、`lib/lib_jsEval.ahk` |
| JSON 解析和有道翻译 | `lib/lib_json.ahk`、`lib/lib_ydTrans.ahk` |
| 界面文案和 INI 模板 | `language/` |
