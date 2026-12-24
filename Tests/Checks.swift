import AppKit

func checks() throws {
  Language.english = false
  if CommandLine.arguments.count == 3, CommandLine.arguments[1] == "--crash-test" {
    try simulateCrash(at: URL(fileURLWithPath: CommandLine.arguments[2]))
    return
  }
  try recoveryChecks()
  let temp = URL(fileURLWithPath: "work/roundtrip.txt")
  defer { try? FileManager.default.removeItem(at: temp) }
  for encoding in CharacterSetID.allCases {
    for ending in LineEnding.allCases {
      var doc = Document(encoding: encoding, ending: ending)
      let str = "가나다 한글 2026\n두 번째 줄\n"
      try doc.write(str, to: temp)
      let check = try Document.read(temp)
      precondition(check.contents == str && check.ending == ending && check.encoding == encoding)
      precondition(!doc.diskChanged())
      try Data([1, 2]).write(to: temp)
      precondition(doc.diskChanged())
    }
    print("✓", encoding.rawValue)
  }
  let bad = Document(encoding: .korean)
  precondition((try? bad.encoded("📘")) == nil)
  precondition((try? Document.decode(Data([0, 1, 0, 2]))) == nil)
  let mixed = try Document.decode(Data("a\r\nb\nc".utf8))
  precondition(mixed.mixed)
  let pad = Editor(app: nil)
  let sample = """
    1. 새 메모
    오늘은 오래된 메모장을 꺼냈다.
    창을 열고 한 줄을 쓴다.
    그리고 한 줄 더.

    2. 이번 주에 할 일
    우체국 들르기
    필름 현상 맡기기
    도서관에 책 반납하기

    3. 장보기
    사과, 식빵, 딸기잼
    파스타 한 봉지와 토마토 두 개

    4. 다음 약속
    토요일 오후 3시 30분
    시청역 2번 출구 앞
    """
  pad.editor.insertText(sample, replacementRange: NSRange(location: 0, length: 0))
  pad.editor.setSelectedRange(
    .init(location: (sample as NSString).range(of: "창을").location + 12, length: 0))
  pad.updateStatus()
  precondition(pad.statusBar.values[0] == "Ln 3, Col 13")
  print("font", pad.baseFont, "dirty", pad.dirty, "pos", pad.statusBar.values)
  func shot(_ file: String) throws {
    pad.root.layoutSubtreeIfNeeded()
    pad.scroll.tile()
    pad.manager.ensureLayout(for: pad.container)
    print(
      "root", pad.root.frame, "editor", pad.editor.frame, "visible", pad.editor.visibleRect, "used",
      pad.manager.usedRect(for: pad.container))
    let rep = pad.root.bitmapImageRepForCachingDisplay(in: pad.root.bounds)!
    pad.root.cacheDisplay(in: pad.root.bounds, to: rep)
    try rep.representation(using: .png, properties: [:])!.write(
      to: URL(fileURLWithPath: "work/" + file + ".png"))
  }
  try shot("preview")
  Language.english = true
  pad.updateTitle()
  precondition(pad.window.title == "*Untitled - Notepad")
  precondition(pad.menuItems(4)[0].title == "About Notepad")
  precondition(pad.menuItems(0)[0].title == "New")
  precondition(pad.bar.names[2] == "Format")
  try shot("english")
  pad.menu(3)
  try shot("english-menu")
  pad.closeMenu()
  Language.english = false
  pad.updateTitle()
  precondition(pad.window.title == "*제목 없음 - 메모장")
  precondition(pad.menuItems(4)[0].title == "메모장 정보(A)")
  precondition(pad.menuItems(0)[0].title == "새로 만들기(N)")
  precondition(pad.editor.string == sample)
  print("✓ English and Korean menus, title and unchanged document")
  pad.menu(2)
  pad.dropdown.selected = 1
  try shot("menu")
  pad.closeMenu()
  precondition(pad.editor.string == sample && pad.dirty)
  let fontPanel = FontDialog(font: pad.baseFont)
  precondition(fontPanel.selection?.fontName == pad.baseFont.fontName)
  precondition(abs(fontPanel.selection!.pointSize - 21.65) < 0.001)
  precondition(pad.menuItems(2)[1].key == "t")
  precondition(fontPanel.panel.title == "글꼴")
  func shortcut(_ flags: NSEvent.ModifierFlags, _ key: String) -> Bool {
    let event = NSEvent.keyEvent(
      with: .keyDown, location: .zero, modifierFlags: flags, timestamp: 0, windowNumber: 0,
      context: nil, characters: key, charactersIgnoringModifiers: key, isARepeat: false, keyCode: 17)!
    return Editor.isFontShortcut(event)
  }
  precondition(shortcut(.command, "t") && shortcut(.control, "t"))
  precondition(shortcut(.control, "\u{14}") && shortcut(.command, "ㅅ"))
  precondition(!shortcut([], "t") && !shortcut([.command, .shift], "t"))
  precondition(FontDialog.parseSize(" 6 ") == 6 && FontDialog.parseSize("120") == 120)
  for input in ["", "5", "120.5", "NaN", "12pt", "-10", "12.3.4"] {
    fontPanel.sizeField.stringValue = input
    fontPanel.refresh()
    precondition(!fontPanel.ok.isEnabled && fontPanel.selection == nil)
  }
  fontPanel.sizeField.stringValue = "16,5"
  fontPanel.refresh()
  precondition(fontPanel.ok.isEnabled && fontPanel.selection?.pointSize == 16.5)
  fontPanel.step.doubleValue = 17.5
  fontPanel.stepped()
  precondition(fontPanel.selection?.pointSize == 17.5)
  let originalSelection = pad.editor.selectedRange()
  let originalFont = pad.baseFont
  fontPanel.sizes.selectRowIndexes(IndexSet(integer: 9), byExtendingSelection: false)
  precondition(fontPanel.selection?.pointSize == 18 && fontPanel.sizeField.stringValue == "18")
  precondition(pad.baseFont == originalFont && fontPanel.result == nil)
  let alternate = fontPanel.families.selectedRow == 0 ? 1 : 0
  fontPanel.families.selectRowIndexes(IndexSet(integer: alternate), byExtendingSelection: false)
  precondition(fontPanel.selection?.fontName != originalFont.fontName)
  fontPanel.resetFont()
  precondition(fontPanel.selection?.fontName == originalFont.fontName)
  fontPanel.sizeField.stringValue = "18"
  fontPanel.refresh()
  let dialogView = fontPanel.panel.contentView!
  dialogView.layoutSubtreeIfNeeded()
  let image = dialogView.bitmapImageRepForCachingDisplay(in: dialogView.bounds)!
  dialogView.cacheDisplay(in: dialogView.bounds, to: image)
  try image.representation(using: .png, properties: [:])!.write(
    to: URL(fileURLWithPath: "work/font.png"))
  pad.setFont(fontPanel.selection!)
  precondition(pad.baseFont.pointSize == 18 && pad.editor.font?.pointSize == 18)
  precondition(pad.editor.selectedRange() == originalSelection && pad.editor.string == sample)
  pad.zoom(10)
  precondition(abs(pad.editor.font!.pointSize - 19.8) < 0.001 && pad.baseFont.pointSize == 18)
  pad.zoom(0)
  pad.setFont(originalFont)
  print(
    "✓ font selection, custom sizes, stepper, validation, reset, zoom and selection preservation")
  pad.loadNote(Document(contents: String(repeating: "메모장", count: 50)))
  pad.toggleWrap()
  try shot("wrap")
  precondition(pad.manager.usedRect(for: pad.container).height > 30)
  pad.toggleWrap()
  try shot("horizontal")
  precondition(pad.editor.frame.width > pad.scroll.contentSize.width)
  pad.loadNote(Document())
  pad.editor.setMarkedText(
    "ㅎ", selectedRange: NSRange(location: 1, length: 0),
    replacementRange: NSRange(location: NSNotFound, length: 0))
  pad.editor.setMarkedText(
    "하", selectedRange: NSRange(location: 1, length: 0),
    replacementRange: NSRange(location: NSNotFound, length: 0))
  pad.editor.insertText("한", replacementRange: NSRange(location: NSNotFound, length: 0))
  precondition(pad.editor.string == "한" && !pad.editor.hasMarkedText())
  pad.editor.insertText("글\r\n입력", replacementRange: NSRange(location: NSNotFound, length: 0))
  precondition(pad.editor.string == "한글\n입력")
  print("✓ IME, paste, wrapping, status")
  pad.zoom(10)
  precondition(pad.percent == 110)
  pad.zoom(0)
  precondition(pad.percent == 100)
  pad.loadNote(Document(contents: "한글 테스트 abc"))
  let end = (pad.editor.string as NSString).length
  pad.editor.setSelectedRange(.init(location: end, length: 0))
  pad.editor.deleteBackward(nil)
  pad.editor.deleteBackward(nil)
  precondition(pad.editor.string == "한글 테스트 a" && pad.editor.selectedRange().location == end - 2)
  print("✓ editor, repeated delete")
  pad.loadNote(Document())
  pad.window.setContentSize(NSSize(width: 955, height: 640))
  pad.editor.insertText("가나다", replacementRange: .init(location: 0, length: 0))
  pad.menu(2)
  precondition(pad.editor.string == "가나다" && pad.statusBar.values[0] == "Ln 1, Col 4")
  try shot("comparison")
  pad.closeMenu()
}

// Only this test executable can run this scenario, on synthetic documents.
private func simulateCrash(at root: URL) throws {
  let app = PadApp()
  app.recovery = try RecoveryStore(root: root)
  let a = Editor(app: app)
  let b = Editor(app: app)
  app.pads = [a, b]
  a.loadNote(try Document.read(root.appendingPathComponent("untouched.txt")))
  a.editor.insertText("추가 ", replacementRange: .init(location: 0, length: 0))
  b.editor.insertText("Untitled 한글 🌱", replacementRange: .init(location: 0, length: 0))
  RunLoop.current.run(until: Date().addingTimeInterval(1.25))
  precondition(a.draftTimer == nil && b.draftTimer == nil)
  let concurrent = try RecoveryStore(root: root)
  let issues = try concurrent.recover { _, _ in fatalError("Restored a live session") }
  precondition(issues == 0)
  withExtendedLifetime(app) { _ = Darwin.kill(getpid(), SIGKILL) }
}

private func recoveryChecks() throws {
  let fm = FileManager.default
  let root = URL(fileURLWithPath: "work").appendingPathComponent(UUID().uuidString)
  try fm.createDirectory(at: root, withIntermediateDirectories: true)
  defer { try? fm.removeItem(at: root) }
  let original = root.appendingPathComponent("untouched.txt")
  var note = Document(encoding: .korean, ending: .unix)
  try note.write("원본\n유지", to: original)
  let child = Process()
  child.executableURL = URL(fileURLWithPath: CommandLine.arguments[0])
  child.arguments = ["--crash-test", root.path]
  try child.run()
  child.waitUntilExit()
  precondition(child.terminationReason == .uncaughtSignal && child.terminationStatus == SIGKILL)
  let app = PadApp()
  app.recovery = try RecoveryStore(root: root)
  var windows = [Editor]()
  let errors = try app.recovery!.recover { id, draft in
    let win = Editor(app: app)
    win.restore(id, draft)
    windows.append(win)
    precondition(win.dirty && win.doc.url == nil && win.recovered)
    precondition(win.window.title.contains("복구됨"))
    if draft.name == "untouched.txt" {
      precondition(win.editor.string == "추가 원본\n유지")
      precondition(win.doc.encoding == .korean && win.doc.ending == .unix)
      precondition(win.editor.selectedRange().location == 3)
    } else {
      precondition(draft.name == nil && win.editor.string == "Untitled 한글 🌱")
    }
  }
  precondition(errors == 0 && windows.count == 2)
  let unchanged = try Document.read(original)
  precondition(unchanged.contents == "원본\n유지")
  for win in windows { win.loadNote(Document()) }
  let saved = windows[0]
  saved.loadNote(unchanged)
  saved.editor.insertText("저장 ", replacementRange: .init(location: 0, length: 0))
  saved.flushDraft()
  precondition(saved.save())
  precondition(!saved.dirty && saved.draftTimer == nil)
  app.recovery = nil
  let next = try RecoveryStore(root: root)
  let remaining = try next.recover { _, _ in fatalError("Restored discarded or saved text") }
  precondition(remaining == 0)
  let broken = root.appendingPathComponent(UUID().uuidString)
  try fm.createDirectory(at: broken, withIntermediateDirectories: true)
  let path = broken.appendingPathComponent("broken.json")
  try Data("incomplete".utf8).write(to: path)
  let count = try next.recover { _, _ in fatalError("Restored invalid data") }
  precondition(count == 1 && fm.fileExists(atPath: path.path))
  print(
    "✓ SIGKILL, two windows, original preserved, caret, encoding, active session, save and discard, damaged draft"
  )
}
