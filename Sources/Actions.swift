import AppKit

extension Editor {
  func alert(_ title: String, _ body: String, _ buttons: [String]) -> Int {
    let a = NSAlert()
    a.messageText = title
    a.informativeText = body
    for name in buttons { a.addButton(withTitle: name) }
    return a.runModal().rawValue - NSApplication.ModalResponse.alertFirstButtonReturn.rawValue
  }
  func mayClose() -> Bool {
    if !dirty { return true }
    let name = doc.url?.lastPathComponent ?? recoveredName ?? tr("제목 없음", "Untitled")
    switch alert(
      tr("변경 내용을 저장하시겠습니까?", "Do you want to save your changes?"), name,
      [tr("저장", "Save"), tr("저장 안 함", "Don’t Save"), tr("취소", "Cancel")])
    {
    case 0: return save()
    case 1: return true
    default: return false
    }
  }
  func new() { if mayClose() { loadNote(Document()) } }
  func browse() {
    let p = NSOpenPanel()
    p.canChooseDirectories = false
    p.allowsMultipleSelection = false
    guard p.runModal() == .OK, let url = p.url else { return }
    do {
      var note = try Document.read(url)
      let same = doc.url?.standardizedFileURL == url.standardizedFileURL
      if mayClose() {
        if same { note = try Document.read(url) }
        loadNote(note)
      }
    } catch {
      _ = alert(tr("열 수 없습니다", "Cannot Open File"), error.localizedDescription, [tr("확인", "OK")])
    }
  }
  @discardableResult func save(copy: Bool = false) -> Bool {
    var url = doc.url
    if copy || url == nil {
      let p = NSSavePanel()
      p.nameFieldStringValue =
        url?.lastPathComponent ?? recoveredName ?? tr("제목 없음.txt", "Untitled.txt")
      p.directoryURL = url?.deletingLastPathComponent()
      guard p.runModal() == .OK, let output = p.url else { return false }
      url = output
    }
    guard let url else { return false }
    if url == doc.url, doc.diskChanged() {
      let n = alert(
        tr("디스크의 파일이 변경되었습니다.", "File changed on disk"),
        tr("다른 프로그램에서 수정했거나 삭제한 파일입니다.", "Another application modified or deleted this file."),
        [tr("취소", "Cancel"), tr("다른 이름으로 저장", "Save As"), tr("덮어쓰기", "Overwrite")])
      if n == 1 { return save(copy: true) }
      if n != 2 { return false }
    }
    if doc.mixed,
      alert(
        tr("서로 다른 줄 바꿈이 있습니다.", "Mixed line endings"),
        tr(
          "저장하면 모든 줄 바꿈이 \(doc.ending.rawValue) 형식으로 통일됩니다.",
          "Saving will convert every line ending to \(doc.ending.rawValue)."),
        [tr("취소", "Cancel"), tr("저장", "Save")])
        != 1
    {
      return false
    }
    do {
      try doc.write(editor.string, to: url)
      clearDraft()
      dirty = false
      return true
    } catch {
      _ = alert(tr("저장할 수 없습니다", "Cannot Save File"), error.localizedDescription, [tr("확인", "OK")])
      return false
    }
  }
  func chooseFormat(_ encoding: Bool) {
    let a = NSAlert()
    a.messageText = encoding ? tr("저장할 인코딩", "Save with Encoding") : tr("줄 바꿈 형식", "Line Endings")
    a.informativeText = tr("다음에 저장할 때 적용됩니다.", "This change applies the next time you save.")
    let pick = NSPopUpButton(frame: NSRect(x: 0, y: 0, width: 240, height: 28))
    pick.addItems(
      withTitles: encoding
        ? CharacterSetID.allCases.map { $0.rawValue } : LineEnding.allCases.map { $0.rawValue })
    pick.selectItem(withTitle: encoding ? doc.encoding.rawValue : doc.ending.rawValue)
    a.accessoryView = pick
    a.addButton(withTitle: tr("확인", "OK"))
    a.addButton(withTitle: tr("취소", "Cancel"))
    guard a.runModal() == .alertFirstButtonReturn else { return }
    if encoding {
      let new = CharacterSetID.allCases[pick.indexOfSelectedItem]
      if new != doc.encoding {
        doc.encoding = new
        dirty = true
        scheduleDraft()
      }
    } else {
      let new = LineEnding.allCases[pick.indexOfSelectedItem]
      if new != doc.ending {
        doc.ending = new
        dirty = true
        scheduleDraft()
      }
    }
    updateStatus()
  }
  func chooseFont() {
    window.makeFirstResponder(editor)
    if let font = FontDialog(font: baseFont).run(over: window) {
      setFont(font)
      editor.scrollRangeToVisible(editor.selectedRange())
    }
    window.makeFirstResponder(editor)
  }
  func goTo() {
    let a = NSAlert()
    a.messageText = tr("줄 이동", "Go to Line")
    let input = NSTextField(frame: NSRect(x: 0, y: 0, width: 220, height: 24))
    input.integerValue =
      lineColumn(editor.string as NSString, at: editor.selectedRange().location).0
    a.accessoryView = input
    a.window.initialFirstResponder = input
    a.addButton(withTitle: tr("이동", "Go"))
    a.addButton(withTitle: tr("취소", "Cancel"))
    guard a.runModal() == .alertFirstButtonReturn else { return }
    let s = editor.string as NSString
    var at = 0
    var line = 1
    while at < s.length && line < input.integerValue {
      let next = s.lineRange(for: NSRange(location: at, length: 0)).upperBound
      if next == at || s.character(at: next - 1) != 10 { break }
      at = next
      line += 1
    }
    if line != input.integerValue {
      _ = alert(
        tr("해당 줄이 없습니다.", "Line not found"),
        tr("문서에 있는 줄 번호를 입력하세요.", "Enter a line number within this document."), [tr("확인", "OK")])
      return
    }
    let r = NSRange(location: at, length: 0)
    editor.setSelectedRange(r)
    editor.scrollRangeToVisible(r)
  }
  func find(_ action: NSTextFinder.Action) {
    let sender = NSMenuItem()
    sender.tag = Int(action.rawValue)
    editor.performTextFinderAction(sender)
  }
  func insertDate() {
    let fmt = DateFormatter()
    fmt.locale = Locale(identifier: tr("ko_KR", "en_US"))
    fmt.dateFormat = tr("a h:mm yyyy-MM-dd", "h:mm a M/d/yyyy")
    editor.insertText(fmt.string(from: Date()), replacementRange: editor.selectedRange())
  }
  func printNote() {
    let pi = NSPrintInfo.shared.copy() as! NSPrintInfo
    pi.horizontalPagination = .fit
    pi.isVerticallyCentered = false
    let view = NSTextView(
      frame: NSRect(
        x: 0, y: 0, width: max(100, pi.paperSize.width - pi.leftMargin - pi.rightMargin), height: 1)
    )
    view.string = editor.string
    view.font = baseFont
    view.isVerticallyResizable = true
    view.isHorizontallyResizable = false
    view.sizeToFit()
    NSPrintOperation(view: view, printInfo: pi).run()
  }
  func about() {
    let version =
      Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
    let info =
      tr(
        "메모장 \(version)  ·  MIT\nmacOS용 독립 오픈소스 일반 텍스트 편집기\n\n현재 글꼴  \(baseFont.displayName ?? baseFont.fontName)  \(baseFont.pointSize) pt\n\n글꼴은 이 Mac에서 불러옵니다. Microsoft 공식 제품이 아닙니다.",
        "Notepad \(version)  ·  MIT\nAn open-source plain text editor for macOS\n\nCurrent font  \(baseFont.displayName ?? baseFont.fontName)  \(baseFont.pointSize) pt\n\nFonts come from this Mac. Notepad is independent of Microsoft."
      )
    _ = alert(tr("메모장", "Notepad"), info, [tr("확인", "OK")])
  }
}
