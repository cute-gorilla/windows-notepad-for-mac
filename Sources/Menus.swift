import AppKit

struct Item {
  let title: String
  let mnemonic: String
  var key: String = ""
  var flags: NSEvent.ModifierFlags = .command
  var checked = false
  var enabled = true
  var run: () -> Void
  init(
    _ title: String, _ key: String = "", _ flags: NSEvent.ModifierFlags = .command,
    mnemonic: String? = nil, check: Bool = false, enabled: Bool = true,
    _ run: @escaping () -> Void = {}
  ) {
    self.title = title
    self.mnemonic = mnemonic ?? title
    self.key = key
    self.flags = flags
    self.checked = check
    self.enabled = enabled
    self.run = run
  }
  var height: CGFloat { title.isEmpty ? 9 : 30 }
  var hint: String {
    if key == f5 { return "F5" }
    if key == "g" { return "⌘G" }
    if key.isEmpty { return "" }
    return "Ctrl+" + (flags.contains(.shift) ? "Shift+" : "") + key.uppercased()
  }
  static var divider: Item { Item("", enabled: false) }
}
let f5 = String(UnicodeScalar(NSF5FunctionKey)!)

final class DropMenu: Canvas {
  var items = [Item]()
  var selected: Int? { didSet { if selected != oldValue { needsDisplay = true } } }
  func row(_ i: Int) -> NSRect {
    NSRect(
      x: 3, y: 3 + items.prefix(i).map { $0.height }.reduce(0, +), width: bounds.width - 6,
      height: items[i].height)
  }
  func at(_ p: NSPoint) -> Int? { items.indices.first { items[$0].enabled && row($0).contains(p) } }
  override func draw(_ dirtyRect: NSRect) {
    fill(bounds, 0x999999)
    fill(bounds.insetBy(dx: 1, dy: 1), 0xf2f2f2)
    for (i, item) in items.enumerated() {
      let r = row(i)
      if item.title.isEmpty {
        fill(NSRect(x: 37, y: r.midY.rounded(), width: r.width - 37, height: 1), 0xd6d6d6)
        continue
      }
      if i == selected { fill(r, 0x91c9f7) }
      if item.checked {
        stroke(.init(x: 13, y: r.midY), .init(x: 17, y: r.midY + 4), 0x111111, width: 2)
        stroke(.init(x: 17, y: r.midY + 4), .init(x: 25, y: r.midY - 5), 0x111111, width: 2)
      }
      let c = color(item.enabled ? 0x111111 : 0x929292)
      label(item.title, NSRect(x: 40, y: r.minY, width: r.width - 42, height: r.height), color: c)
      if !item.key.isEmpty {
        let w = (item.hint as NSString).size(withAttributes: [.font: Faces.ui()]).width.rounded(.up)
        label(
          item.hint, NSRect(x: bounds.width - w - 25, y: r.minY, width: w + 2, height: r.height),
          color: c)
      }
    }
  }
}
extension Editor {
  func menuItems(_ id: Int) -> [Item] {
    let t = editor
    let has = t.selectedRange().length > 0
    switch id {
    case 0:
      return [
        Item(tr("새로 만들기(N)", "New"), "n", mnemonic: "(N)") { self.new() },
        Item(tr("새 창(W)", "New Window"), "n", [.command, .shift], mnemonic: "(W)") {
          self.app?.addWindow()
        },
        Item(tr("열기(O)...", "Open..."), "o", mnemonic: "(O)") { self.browse() },
        Item(tr("저장(S)", "Save"), "s", mnemonic: "(S)") { self.save() },
        Item(tr("다른 이름으로 저장(A)...", "Save As..."), "s", [.command, .shift], mnemonic: "(A)") {
          self.save(copy: true)
        },
        .divider,
        Item(tr("인쇄(P)...", "Print..."), "p", mnemonic: "(P)") { self.printNote() },
        .divider,
        Item(tr("끝내기(X)", "Exit"), "w", mnemonic: "(X)") { self.window.performClose(nil) },
      ]
    case 1:
      return [
        Item(tr("실행 취소(U)", "Undo"), "z", mnemonic: "(U)", enabled: t.undoManager?.canUndo == true)
        { t.undoManager?.undo() },
        Item(
          tr("다시 실행(R)", "Redo"), "z", [.command, .shift], mnemonic: "(R)",
          enabled: t.undoManager?.canRedo == true
        ) {
          t.undoManager?.redo()
        },
        .divider, Item(tr("잘라내기(T)", "Cut"), "x", mnemonic: "(T)", enabled: has) { t.cut(nil) },
        Item(tr("복사(C)", "Copy"), "c", mnemonic: "(C)", enabled: has) { t.copy(nil) },
        Item(tr("붙여넣기(P)", "Paste"), "v", mnemonic: "(P)") { t.pasteAsPlainText(nil) },
        Item(tr("삭제(L)", "Delete"), mnemonic: "(L)", enabled: has) { t.delete(nil) }, .divider,
        Item(tr("찾기(F)...", "Find..."), "f", mnemonic: "(F)") { self.find(.showFindInterface) },
        Item(tr("다음 찾기(N)", "Find Next"), "g", mnemonic: "(N)") { self.find(.nextMatch) },
        Item(tr("바꾸기(R)...", "Replace..."), "h", mnemonic: "(R)") {
          self.find(.showReplaceInterface)
        },
        .divider, Item(tr("모두 선택(A)", "Select All"), "a", mnemonic: "(A)") { t.selectAll(nil) },
        Item(tr("시간/날짜(D)", "Time/Date"), f5, [], mnemonic: "(D)") { self.insertDate() },
      ]
    case 2:
      return [
        Item(tr("자동 줄 바꿈(W)", "Word Wrap"), mnemonic: "(W)", check: wrap) { self.toggleWrap() },
        Item(tr("글꼴(F)...", "Font..."), "t", mnemonic: "(F)") { self.chooseFont() },
      ]
    case 3:
      return [
        Item(tr("확대(I)", "Zoom In"), "=", mnemonic: "(I)") { self.zoom(10) },
        Item(tr("축소(O)", "Zoom Out"), "-", mnemonic: "(O)") { self.zoom(-10) },
        Item(tr("기본 확대/축소 복원(R)", "Restore Default Zoom"), "0", mnemonic: "(R)") { self.zoom(0) },
        .divider,
        Item(tr("상태 표시줄(S)", "Status Bar"), mnemonic: "(S)", check: status) { self.toggleStatus() },
        Item(tr("윈도우식 선명한 글자", "Classic Text Rendering"), mnemonic: "", check: Ink.classic) {
          self.toggleInk()
        },
        Item(tr("기본 글꼴 복원", "Restore Default Font"), mnemonic: "") {
          self.setFont(Faces.ui(21.65))
        },
        .divider,
        Item(tr("줄 바꿈 형식...", "Line Endings..."), mnemonic: "") { self.chooseFormat(false) },
        Item(tr("인코딩...", "Encoding..."), mnemonic: "") { self.chooseFormat(true) },
        .divider, Item(tr("언어 변경 · English", "Language · 한국어")) { Language.toggle() },
      ]
    default:
      return [
        Item(tr("메모장 정보(A)", "About Notepad"), mnemonic: "(A)") { self.about() }
      ]
    }
  }
  func menu(_ id: Int) {
    let items = menuItems(id)
    dropdown.items = items
    dropdown.selected = nil
    let font = Faces.ui()
    let w = items.reduce(CGFloat([394, 306, 224, 300, 232][id])) { width, item in
      let label = (item.title as NSString).size(withAttributes: [.font: font]).width
      let hint = (item.hint as NSString).size(withAttributes: [.font: font]).width
      return max(width, ceil(label + hint) + 86)
    }
    let x = min(bar.slot(id).minX + 1, root.bounds.width - w - 1)
    dropdown.frame = NSRect(x: x, y: 67, width: w, height: items.map { $0.height }.reduce(6, +))
    bar.active = id
    dropdown.isHidden = false
    dropdown.needsDisplay = true
  }
  func closeMenu() {
    dropdown.isHidden = true
    dropdown.items = []
    bar.active = nil
    dropdown.selected = nil
  }
  static func isFontShortcut(_ event: NSEvent) -> Bool {
    let flags = event.modifierFlags.intersection([.control, .command, .option, .shift])
    guard event.type == .keyDown, flags == .control || flags == .command else { return false }
    // Control can produce a control character, and a Korean layout can report ㅅ.
    let key = event.charactersIgnoringModifiers?.lowercased() ?? ""
    return key == "t" || (event.keyCode == 17 && (key == "ㅅ" || key == "\u{14}" || key.isEmpty))
  }
  func menuEvent(_ e: NSEvent) -> Bool {
    if e.type == .keyDown {
      let flags = e.modifierFlags.intersection([.control, .command, .option, .shift])
      let key = Self.isFontShortcut(e) ? "t" : (e.charactersIgnoringModifiers?.lowercased() ?? "")
      if flags == .option, let idx = ["f", "e", "o", "v", "h"].firstIndex(of: key) {
        menu(idx)
        return true
      }
      if let id = bar.active {
        switch e.keyCode {
        case 123, 124: menu((id + (e.keyCode == 123 ? 4 : 1)) % 5)
        case 125, 126:
          let step = e.keyCode == 125 ? 1 : -1
          let n = dropdown.items.count
          var i = dropdown.selected ?? (step == 1 ? -1 : 0)
          for _ in 0..<n {
            i = (i + n + step) % n
            if dropdown.items[i].enabled {
              dropdown.selected = i
              break
            }
          }
        case 36, 76:
          if let i = dropdown.selected {
            let act = dropdown.items[i].run
            closeMenu()
            act()
          }
        default:
          let choice = dropdown.items.first {
            $0.enabled && $0.mnemonic.contains("(" + key.uppercased() + ")")
          }
          closeMenu()
          choice?.run()
        }
        return true
      }
      if editor.hasMarkedText() { return false }
      if key == f5 && flags.isEmpty {
        insertDate()
        return true
      }
      if flags.contains(.command) || flags.contains(.control), !flags.contains(.option),
        window.firstResponder === editor
      {
        var normalized = flags
        if normalized.contains(.control) {
          normalized.remove(.control)
          normalized.insert(.command)
        }
        if key == "+" {
          zoom(10)
          return true
        }
        if normalized == .command && key == "y" {
          editor.undoManager?.redo()
          return true
        }
        if key == "g" && flags == .control {
          goTo()
          return true
        }
        for i in 0...3 {
          if let item = menuItems(i).first(where: {
            !$0.key.isEmpty && $0.key == key && $0.flags == normalized
          }) {
            if item.enabled { item.run() }
            return true
          }
        }
      }
    }
    guard let active = bar.active else { return false }
    switch e.type {
    case .mouseMoved, .leftMouseDragged, .leftMouseDown, .leftMouseUp, .rightMouseDown,
      .scrollWheel:
      let p = dropdown.point(e)
      let item = dropdown.at(p)
      let top = bar.hit(bar.point(e))
      if e.type == .mouseMoved || e.type == .leftMouseDragged {
        if let top, top != active { menu(top) } else { dropdown.selected = item }
        return true
      }
      if e.type == .leftMouseUp {
        if let item {
          let act = dropdown.items[item].run
          closeMenu()
          act()
        } else if top == nil {
          closeMenu()
        }
      } else if let top, top != active {
        menu(top)
      } else if !dropdown.bounds.contains(p) {
        closeMenu()
      }
      return true
    default: return false
    }
  }
}
