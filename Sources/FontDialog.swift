import AppKit

// The lists and preview only edit a draft. Nothing is applied to the document until OK.
final class FontDialog: NSObject, NSWindowDelegate, NSTableViewDataSource, NSTableViewDelegate,
  NSTextFieldDelegate
{
  let panel = NSPanel(
    contentRect: NSRect(x: 0, y: 0, width: 560, height: 410),
    styleMask: [.titled, .closable], backing: .buffered, defer: false)
  let families = NSTableView(), styles = NSTableView(), sizes = NSTableView()
  let sizeField = NSTextField(), step = NSStepper()
  let ok = NSButton(title: tr("확인", "OK"), target: nil, action: nil)
  private let error = NSTextField(labelWithString: "")
  private let sample = FontSample()
  private let manager = NSFontManager.shared
  private var names: [String] = []
  private var faces: [(name: String, label: String)] = []
  private let presets = [
    "6", "7", "8", "9", "10", "11", "12", "14", "16", "18", "20", "22", "24", "26", "28", "32",
    "36", "48", "72", "96", "120",
  ]
  private var changing = false
  private(set) var result: NSFont?

  init(font: NSFont) {
    super.init()
    panel.isReleasedWhenClosed = false
    panel.hidesOnDeactivate = false
    panel.appearance = NSAppearance(named: .aqua)
    panel.title = tr("글꼴", "Font")
    panel.delegate = self
    panel.backgroundColor = color(0xf0f0f0)
    let base = DialogBackground(frame: panel.contentView!.bounds)
    panel.contentView = base
    func label(_ text: String, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat) {
      let l = NSTextField(labelWithString: text)
      l.frame = NSRect(x: x, y: y, width: w, height: 20)
      base.addSubview(l)
    }
    func list(_ table: NSTableView, _ name: String, _ x: CGFloat, _ w: CGFloat, _ h: CGFloat) {
      label(name, x, 370, w)
      table.setAccessibilityLabel(name)
      let box = NSScrollView(frame: NSRect(x: x, y: 185, width: w, height: h))
      box.hasVerticalScroller = true
      box.borderType = .lineBorder
      box.autohidesScrollers = true
      let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier(name))
      column.width = w - 6
      column.resizingMask = .autoresizingMask
      table.addTableColumn(column)
      table.headerView = nil
      table.rowHeight = 21
      table.allowsEmptySelection = table === sizes
      table.columnAutoresizingStyle = .lastColumnOnlyAutoresizingStyle
      table.dataSource = self
      table.delegate = self
      box.documentView = table
      base.addSubview(box)
    }
    list(families, tr("글꼴", "Font"), 18, 236, 181)
    list(styles, tr("글꼴 스타일", "Font style"), 266, 162, 181)
    list(sizes, tr("크기 (pt)", "Size (pt)"), 440, 102, 149)
    sizeField.frame = NSRect(x: 440, y: 342, width: 79, height: 24)
    sizeField.setAccessibilityLabel(tr("글자 크기", "Font size"))
    sizeField.delegate = self
    sizeField.target = self
    sizeField.action = #selector(accept)
    (sizeField.cell as? NSTextFieldCell)?.sendsActionOnEndEditing = false
    base.addSubview(sizeField)
    step.frame = NSRect(x: 524, y: 341, width: 19, height: 26)
    step.minValue = 6
    step.maxValue = 120
    step.valueWraps = false
    step.target = self
    step.action = #selector(stepped)
    step.setAccessibilityLabel(tr("글자 크기 조절", "Adjust font size"))
    base.addSubview(step)
    label(tr("미리 보기", "Sample"), 18, 151, 120)
    error.frame = NSRect(x: 140, y: 151, width: 402, height: 20)
    error.alignment = .right
    error.textColor = color(0xa32117)
    base.addSubview(error)
    sample.frame = NSRect(x: 18, y: 61, width: 524, height: 87)
    base.addSubview(sample)
    let reset = NSButton(title: tr("기본값", "Defaults"), target: self, action: #selector(resetFont))
    let cancel = NSButton(title: tr("취소", "Cancel"), target: self, action: #selector(cancelDialog))
    ok.target = self
    ok.action = #selector(accept)
    ok.keyEquivalent = "\r"
    cancel.keyEquivalent = "\u{1b}"
    for (button, x) in [(reset, 12), (ok, 355), (cancel, 453)] {
      button.frame = NSRect(x: x, y: 12, width: 95, height: 34)
      base.addSubview(button)
    }
    panel.initialFirstResponder = sizeField
    load(font)
  }

  private func load(_ font: NSFont) {
    changing = true
    let current = font.familyName ?? font.fontName
    names = Array(Set(manager.availableFontFamilies + [current])).sorted {
      $0.localizedStandardCompare($1) == .orderedAscending
    }
    families.reloadData()
    select(families, names.firstIndex(of: current)!)
    loadStyles(preferred: font)
    sizes.reloadData()
    if let i = presets.firstIndex(where: { (Double($0) ?? 0) >= font.pointSize }) {
      sizes.scrollRowToVisible(min(i + 2, presets.count - 1))
    }
    sizeField.stringValue = Self.number(font.pointSize)
    changing = false
    refresh()
  }

  private func loadStyles(preferred: NSFont? = nil) {
    let family = names[families.selectedRow]
    faces = (manager.availableMembers(ofFontFamily: family) ?? []).compactMap { item in
      guard item.count >= 2, let name = item[0] as? String, let style = item[1] as? String else {
        return nil
      }
      return (name, style)
    }
    let preferredFont = preferred ?? NSFont(name: family, size: 14)
    if let f = preferredFont, !faces.contains(where: { $0.name == f.fontName }) {
      faces.insert((f.fontName, f.displayName ?? family), at: 0)
    }
    styles.reloadData()
    if !faces.isEmpty {
      select(
        styles,
        faces.firstIndex(where: { $0.name == preferredFont?.fontName }) ?? faces.firstIndex(where: {
          $0.label == "Regular"
        }) ?? 0)
    }
  }

  func numberOfRows(in tableView: NSTableView) -> Int {
    tableView === families ? names.count : tableView === styles ? faces.count : presets.count
  }
  func tableView(_ tableView: NSTableView, objectValueFor tableColumn: NSTableColumn?, row: Int)
    -> Any?
  {
    if tableView === sizes { return presets[row] }
    if tableView === families {
      return names[row] == "Malgun Gothic" ? tr("맑은 고딕", "Malgun Gothic") : names[row]
    }
    let style = faces[row].label
    if Language.english { return style }
    return ["Regular": "보통", "Bold": "굵게", "Italic": "기울임꼴", "Bold Italic": "굵은 기울임꼴"][style]
      ?? style
  }

  private func select(_ table: NSTableView, _ row: Int) {
    table.selectRowIndexes(IndexSet(integer: row), byExtendingSelection: false)
    table.scrollRowToVisible(min(row + 3, table.numberOfRows - 1))
    table.scrollRowToVisible(max(row - 2, 0))
    table.scrollRowToVisible(row)
  }
  func tableViewSelectionDidChange(_ notification: Notification) {
    guard !changing, let table = notification.object as? NSTableView, table.selectedRow >= 0 else {
      return
    }
    changing = true
    if table === families { loadStyles() }
    if table === sizes { sizeField.stringValue = presets[table.selectedRow] }
    changing = false
    refresh()
  }
  static func number(_ n: CGFloat) -> String {
    n.rounded() == n ? String(Int(n)) : String(Double(n))
  }
  static func parseSize(_ text: String) -> CGFloat? {
    let s = text.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(
      of: ",", with: ".")
    guard s.allSatisfy({ "0123456789.".contains($0) }), let n = Double(s), (6...120).contains(n)
    else { return nil }
    return CGFloat(n)
  }
  var selection: NSFont? {
    guard faces.indices.contains(styles.selectedRow), let n = Self.parseSize(sizeField.stringValue)
    else { return nil }
    return NSFont(name: faces[styles.selectedRow].name, size: n)
  }
  func controlTextDidChange(_ obj: Notification) { refresh() }
  func refresh() {
    let font = selection
    ok.isEnabled = font != nil
    sample.face = font
    error.stringValue =
      font != nil
      ? ""
      : (Self.parseSize(sizeField.stringValue) == nil
        ? tr("6~120 사이의 숫자를 입력하세요.", "Enter a size from 6 to 120.")
        : tr("다른 글꼴을 선택하세요.", "Select another font."))
    changing = true
    defer { changing = false }
    if let n = Self.parseSize(sizeField.stringValue) {
      step.doubleValue = Double(n)
      if let row = presets.firstIndex(of: Self.number(n)) {
        if sizes.selectedRow != row { select(sizes, row) }
        return
      }
    }
    sizes.deselectAll(nil)
  }
  @objc func stepped() {
    sizeField.stringValue = Self.number(CGFloat(step.doubleValue))
    refresh()
  }
  @objc func resetFont() { load(Faces.ui(21.65)) }
  @objc func accept() {
    guard let chosen = selection else {
      refresh()
      return
    }
    result = chosen
    NSApp.stopModal(withCode: .OK)
  }
  @objc func cancelDialog() { NSApp.stopModal(withCode: .cancel) }
  func windowShouldClose(_ sender: NSWindow) -> Bool {
    cancelDialog()
    return false
  }
  func run(over parent: NSWindow) -> NSFont? {
    panel.setFrameOrigin(
      NSPoint(
        x: parent.frame.midX - panel.frame.width / 2, y: parent.frame.midY - panel.frame.height / 2)
    )
    panel.setFrame(panel.constrainFrameRect(panel.frame, to: parent.screen), display: false)
    defer { panel.orderOut(nil) }
    return NSApp.runModal(for: panel) == .OK ? result : nil
  }
}

private final class DialogBackground: NSView {
  override func draw(_ rect: NSRect) { fill(rect, 0xf0f0f0) }
}

private final class FontSample: NSView {
  override var isFlipped: Bool { true }
  var face: NSFont? { didSet { needsDisplay = true } }
  override func draw(_ dirtyRect: NSRect) {
    fill(bounds, 0xa5a5a5)
    fill(bounds.insetBy(dx: 1, dy: 1), 0xffffff)
    guard let font = face else { return }
    let area = bounds.insetBy(dx: 5, dy: 2)
    let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: NSColor.black]
    let text = (font.pointSize > 60 ? "가Aa" : "가나다 AaBb 123") as NSString
    let size = text.size(withAttributes: attributes)
    // Fit unusually large samples within the preview while keeping their aspect ratio.
    let scale = min(1, area.width / max(1, size.width), area.height / max(1, size.height))
    NSGraphicsContext.saveGraphicsState()
    NSBezierPath(rect: area).addClip()
    Ink.render(area) {
      let transform = NSAffineTransform()
      transform.translateX(by: area.midX, yBy: area.midY)
      transform.scale(by: scale)
      transform.concat()
      text.draw(
        at: NSPoint(x: round(-size.width / 2), y: round(-size.height / 2)),
        withAttributes: attributes)
    }
    NSGraphicsContext.restoreGraphicsState()
  }
}
