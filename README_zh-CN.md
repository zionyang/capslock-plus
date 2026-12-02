[English](readme.md) | 中文

---

> [!TIP]
> <a href="https://capslox.com/cn/"><img src="https://dl.capslox.com/static/assets/image/logo/capslox-app-logo_v3_128x128@2x.png" alt="Capslox" width="80" align="left"></a>
> **[Capslox](https://capslox.com/cn/) 是 Capslock+ 的跨平台继任者。**
> Capslock+ 增强了 Caps Lock 一个键。Capslox 把这个思路扩展到整个键盘 —— 用主键盘区驱动光标、文字、窗口和剪贴板，自带开箱即用的快捷键方案，分层的快捷键还可以按应用切换。支持 macOS 和 Windows。

---

此分支使用 AutoHotkey v2。原版源码基线保存在 `legacy-v3.3.0.0` 标签。

[官网（说明文档）](https://capslox.com/capslock-plus/)


## 怎么运行 CapsLock+ 的源码？

1. 在 Windows 安装 [AutoHotkey v2](https://www.autohotkey.com/)。
2. 获取此分支的源码，使用 v2 解释器运行 `CapsLock+.ahk`。
3. 首次启动会请求管理员权限，并在脚本目录生成 INI。迁移时可将原 `CapsLock+settings.ini` 和窗口绑定记录的副本放到该目录。

源码模式会在启动时读取同目录的 `userAHK/`。编译版由 Ahk2Exe 在构建时展开并嵌入
`#Include`；因此覆盖 EXE 后，继续修改目录中的 `userAHK/main.ahk` 不会改变已经
生成的 EXE。临时修改个人函数时请运行源码，需要把修改带入单文件 EXE 时必须重新
编译。

新旧版区别、旧配置沿用和待验边界见
[AutoHotkey v2 使用与迁移说明](docs/ahk-v2-user-migration.md)；工程测试进度和
回退方法见 [迁移与验收规范](docs/ahk-v2-migration.md)。

## 怎么修改某个热键为自定义功能？
1. 在 `userAHK/main.ahk` 编写 v2 函数，并在现有的 `registerUserKeyFunctions()` 中用 `registerKeyFunctions` 注册。内置的 `keyFunc_example1` 已注册。
2. 在 `CapsLock+settings.ini` 的 [Keys] 字段下添加设置按键设置，例如：
    `caps_f7=keyFunc_example1`
3. 保存后重载 Capslock+ (Capslock+F5)
4. 之后再按下 `CapsLock+F7` 就可以触发该函数。

可在 INI 里使用的自定义函数以 `keyFunc_` 开头。函数名不区分大小写，可省略空括号，也可传入最多三个按 CSV 规则解析的字符串参数。

下面提供一个例子：

### 把 Capslock+Q 替换成 Listary
有同学跟我吐槽`qbar`太弱鸡，让我参考`WOX`，`Listary`等把`qbar`写得厉害一点，但我觉得`qbar`就是够用就好，如果有更高的需求那就直接用它们代替`qbar`吧。以`Listary`为例子，`Listary`虽然强大，但是个人觉得跟`qbar`比有两个不足的地方：

1. 我觉得 Listary 的默认热键不如 `Capslock+Q` 顺手
2. 不能将选中的文字直接填入

那我们可以这样做来解决这两个问题：

1. 把下面代码复制到`/userAHK/main.ahk`里：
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

2. 在现有的 `registerUserKeyFunctions()` 函数内添加 `registerKeyFunctions(keyFunc_listary)`。
3. 在 `CapsLock+settings.ini` 的 `[Keys]` 下设置 `caps_q=keyFunc_listary()`，保存后按 `CapsLock+F5` 重新加载。

## 怎么修改原有的功能？
`CapsLock+.ahk`是入口文件，其他所有依赖文件都扔`/lib`里了，各文件说明如下：

|文件|说明|
|:---|:---|
|lib_bindWins.ahk|窗口绑定|
|lib_clQ.ahk|qbar|
|lib_clTab.ahk|CapsLock+Tab|
|lib_functions.ahk|一些依赖函数|
|lib_init.ahk|各种初始化从这里开始|
|lib_jsEval.ahk|调用ie引擎实现的计算功能，计算板和Caps+Tab的计算功能都用到|
|lib_json.ahk|json库|
|lib_keysFunction.ahk|几乎所有按键功能都在这实现|
|lib_keysSet.ahk|热键布局|
|language/|界面文案和 INI 模板|
|lib_loadAnimation.ahk|程序加载动画|
|lib_mathBoard.ahk|计算板|
|lib_mouseSpeed.ahk|鼠标变速|
|lib_settings.ahk|Capslock+settings.ini设置项提取|
|lib_ydTrans.ahk|翻译|

