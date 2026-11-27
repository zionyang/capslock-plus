checkClipboardMigration() {
    global clipboardIO, clipboardSlots, clipboardSequence, whichClipboardNow, CapsLock, CapsLock2
    original := clipboardIO
    fixture := {
        data: "原生剪贴板", version: 1, nextData: "", keys: [], pasted: "",
        waitFor: [], anyFormat: true
    }
    fileDrop := Buffer(12, 0x71)
    image := Buffer(32, 0x4A)
    write := (data) => (fixture.data := data, fixture.version++)
    send(keys) {
        fixture.keys.Push(keys)
        if keys = "^{v}"
            fixture.pasted := fixture.data
    }
    wait(seconds, anyFormat) {
        fixture.anyFormat := fixture.anyFormat && anyFormat
        if !fixture.waitFor.Length || !fixture.waitFor.RemoveAt(1)
            return false
        write(fixture.nextData)
        return true
    }
    clipboardIO := {read: (*) => fixture.data, write: write,
        sequence: (*) => fixture.version, send: send, wait: wait}
    CapsLock := false
    try {
        clipboardChanged(1)
        Critical(false)
        check(clipboardSlots[0] = "原生剪贴板", "Observe the native clipboard")
        fixture.nextData := fileDrop
        fixture.waitFor := [true]
        keyFunc_copy_1()
        check(clipboardSlots[1] = fileDrop && whichClipboardNow = 1, "Copy keeps the full buffer in slot 1")
        fixture.nextData := image
        fixture.waitFor := [false, true]
        keyFunc_cut_2()
        check(clipboardSlots[2] = image && fixture.anyFormat, "Cut stores an image after a retry")
        check(fixture.keys[1] = "^{insert}" && fixture.keys[2] = "^{x}"
            && fixture.keys[3] = "{Home}+{End}^{x}", "Legacy copy and cut key paths")

        keyFunc_paste_1()
        check(fixture.pasted = fileDrop, "Paste slot 1 buffer")
        keyFunc_paste_2()
        check(fixture.pasted = image, "Paste slot 2 buffer")
        keyFunc_pasteSystem()
        check(fixture.pasted = "原生剪贴板" && whichClipboardNow = 0, "Restore the original system clipboard")

        fixture.waitFor := [false, false]
        keyFunc_copy_2()
        check(fixture.data = "原生剪贴板" && clipboardSlots[2] = image, "Copy timeout preserves both slots")
        activateClipboardSlot(1)
        saved := beginClipboardEdit()
        write("temporary")
        restoreClipboardEdit(saved)
        check(whichClipboardNow = 1 && fixture.data = fileDrop, "Temporary edit restores the active slot")
        write("external update")
        keyFunc_pasteSystem()
        check(fixture.pasted = "external update", "Observe a new system copy before its callback runs")
        activateClipboardSlot(1)
        write("")
        clipboardChanged(0)
        Critical(false)
        check(whichClipboardNow = 0 && clipboardSlots[0] = "", "Accept a genuinely empty system clipboard")
        activateClipboardSlot(2)
        restoreSystemClipboard()
        check(whichClipboardNow = 0 && fixture.data = "", "Exit restores the system clipboard")
        CLSets["Global"]["allowClipboard"] := 0
        sendsBefore := fixture.keys.Length
        keyFunc_copy_1()
        keyFunc_paste_2()
        check(fixture.keys.Length = sendsBefore && fixture.data = "", "Disabled private clipboard stays inactive")
    } finally {
        CLSets["Global"]["allowClipboard"] := 1
        clipboardIO := original
        clipboardSlots := Map(0, "", 1, "", 2, "")
        whichClipboardNow := 0
        clipboardSequence := -1
        Critical(false)
    }
}
