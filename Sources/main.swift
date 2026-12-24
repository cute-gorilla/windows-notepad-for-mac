import AppKit

final class PadApp: NSObject, NSApplicationDelegate {
  var recovery: RecoveryStore?
  var warned = false
  var pads = [Editor]()
  var current: Editor? { pads.first { $0.window.isMainWindow } ?? pads.last }
  func addWindow(note: Document = Document(), recovered: (UUID, Draft)? = nil) {
    let available = NSScreen.main?.visibleFrame.size ?? NSSize(width: 1200, height: 1000)
    let size = NSSize(
      width: min(890, available.width - 38), height: min(906, available.height - 56))
    let pad = Editor(app: self, size: size)
    pads.append(pad)
    if note.url != nil { pad.loadNote(note) }
    if let (id, draft) = recovered { pad.restore(id, draft) }
    pad.show()
  }
  func applicationDidFinishLaunching(_ notification: Notification) {
    setupMenu()
    startRecovery()
    if pads.isEmpty { addWindow() }
    NSApp.activate(ignoringOtherApps: true)
  }
  func applicationWillTerminate(_ notification: Notification) {
    // All windows consented. If any cancelled Quit, their snapshots are still intact.
    for pad in pads { pad.clearDraft() }
    recovery = nil
  }
  func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
  func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
    for p in pads where p.dirty {
      p.window.makeKeyAndOrderFront(nil)
      if !p.mayClose() { return .terminateCancel }
    }
    return .terminateNow
  }
  func application(_ application: NSApplication, open urls: [URL]) {
    for url in urls {
      do { addWindow(note: try Document.read(url)) } catch {
        let a = NSAlert()
        a.messageText = tr("열 수 없습니다", "Cannot Open File")
        a.informativeText = error.localizedDescription
        a.runModal()
      }
    }
  }
  func setupMenu() {
    let menu = NSMenu()
    NSApp.mainMenu = menu
    func add(_ name: String) -> NSMenu {
      let parent = NSMenuItem()
      let sub = NSMenu(title: name)
      parent.submenu = sub
      menu.addItem(parent)
      return sub
    }
    let app = add(tr("메모장", "Notepad"))
    app.addItem(
      withTitle: tr("메모장 정보", "About Notepad"), action: #selector(info),
      keyEquivalent: ""
    ).target = self
    app.addItem(.separator())
    app.addItem(
      withTitle: tr("메모장 가리기", "Hide Notepad"),
      action: #selector(NSApplication.hide(_:)),
      keyEquivalent: "h")
    app.addItem(
      withTitle: tr("메모장 종료", "Quit Notepad"),
      action: #selector(NSApplication.terminate(_:)),
      keyEquivalent: "q")
    let f = add(tr("파일", "File"))
    for (name, key, cmd) in [
      (tr("새로 만들기", "New"), "n", 0), (tr("새 창", "New Window"), "N", 1),
      (tr("열기…", "Open…"), "o", 2), (tr("저장", "Save"), "s", 3),
      (tr("다른 이름으로 저장…", "Save As…"), "S", 4),
      (tr("인쇄…", "Print…"), "p", 6), (tr("닫기", "Close"), "w", 8),
    ] {
      let item = f.addItem(withTitle: name, action: #selector(fileCommand(_:)), keyEquivalent: key)
      item.target = self
      item.tag = cmd
    }
    let edit = add(tr("편집", "Edit"))
    for (title, key, sel) in [
      (tr("실행 취소", "Undo"), "z", "undo:"), (tr("다시 실행", "Redo"), "Z", "redo:"),
      (tr("잘라내기", "Cut"), "x", "cut:"), (tr("복사", "Copy"), "c", "copy:"),
      (tr("붙여넣기", "Paste"), "v", "paste:"), (tr("모두 선택", "Select All"), "a", "selectAll:"),
    ] {
      edit.addItem(withTitle: title, action: NSSelectorFromString(sel), keyEquivalent: key)
    }
    edit.addItem(withTitle: tr("찾기…", "Find…"), action: #selector(search), keyEquivalent: "f")
      .target = self
    let format = add(tr("서식", "Format"))
    format.addItem(withTitle: tr("글꼴…", "Font…"), action: #selector(fontSettings), keyEquivalent: "t")
      .target = self
    let win = add(tr("윈도우", "Window"))
    NSApp.windowsMenu = win
    win.addItem(withTitle: tr("최소화", "Minimize"), action: #selector(minimize), keyEquivalent: "m")
      .target = self
    win.addItem(withTitle: tr("확대/축소", "Zoom"), action: #selector(maximize), keyEquivalent: "")
      .target = self
  }
  @objc func fontSettings() {
    guard NSApp.modalWindow == nil, let pad = current, pad.window.attachedSheet == nil else { return }
    pad.chooseFont()
  }
  @objc func info() { current?.about() }
  @objc func minimize() { current?.window.miniaturize(nil) }
  @objc func maximize() { current?.maximize() }
  @objc func fileCommand(_ item: NSMenuItem) { current?.menuItems(0)[item.tag].run() }
  @objc func search() { current?.find(.showFindInterface) }
}

let application = NSApplication.shared
#if CHECK
  try checks()
#else
  let appDelegate = PadApp()
  application.setActivationPolicy(.regular)
  application.delegate = appDelegate
  application.run()
#endif
