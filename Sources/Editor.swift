import AppKit

final class PadWindow: NSWindow {
  weak var owner: Editor?
  override var canBecomeKey: Bool { true }
  override var canBecomeMain: Bool { true }
  override func performClose(_ sender: Any?) {
    if owner?.mayClose() == true { close() }
  }
  override func performKeyEquivalent(with event: NSEvent) -> Bool {
    if attachedSheet == nil, Editor.isFontShortcut(event), owner?.menuEvent(event) == true {
      return true
    }
    return super.performKeyEquivalent(with: event)
  }
  override func sendEvent(_ event: NSEvent) {
    if attachedSheet == nil && owner?.menuEvent(event) == true { return }
    super.sendEvent(event)
  }
}
final class Frame: Canvas {
  weak var owner: Editor?
  override func layout() {
    super.layout()
    owner?.layout()
  }
  override func draw(_ r: NSRect) {
    fill(bounds, 0xf0f0f0)
    color(0x12568c).setStroke()
    NSBezierPath(rect: bounds.insetBy(dx: 0.5, dy: 0.5)).stroke()
  }
}

final class TypeArea: NSTextView {
  weak var owner: Editor?
  private var lastCaret: NSRect?

  override func drawInsertionPoint(in rect: NSRect, color: NSColor, turnedOn flag: Bool) {
    if flag { lastCaret = rect }
    super.drawInsertionPoint(in: rect, color: color, turnedOn: flag)
  }

  // A deletion can shorten the line before its old insertion point gets erased.
  // Repaint the previous caret and both pixel edges, including fractional positions.
  func clearPreviousCaret() {
    guard let rect = lastCaret else { return }
    lastCaret = nil
    let dirty = rect.insetBy(dx: -3, dy: -2).integral.intersection(visibleRect)
    if !dirty.isEmpty { setNeedsDisplay(dirty) }
  }
  override func changeFont(_ sender: Any?) {
    if let manager = sender as? NSFontManager, let pad = owner {
      pad.setFont(manager.convert(pad.baseFont))
    }
  }
  override func paste(_ sender: Any?) { pasteAsPlainText(sender) }
  override func insertText(_ text: Any, replacementRange: NSRange) {
    if let s = text as? String, s.contains("\r") || s.contains("\r\n") {
      super.insertText(Document.normalized(s), replacementRange: replacementRange)
    } else {
      super.insertText(text, replacementRange: replacementRange)
    }
  }
}

final class Editor: NSObject, NSWindowDelegate, NSTextViewDelegate {
  weak var app: PadApp?
  let window: PadWindow
  let root = Frame(), bar = TopBar(), statusBar = StatusBar(), dropdown = DropMenu()
  let vertical = Rail(true), horizontal = Rail(false), scroll = NSScrollView()
  let editor: TypeArea, manager = PaperLayout(), storage = NSTextStorage()
  let container = NSTextContainer(containerSize: NSSize(width: 10_000_000, height: 10_000_000))
  var draftID = UUID()
  var draftTimer: Timer?
  var recoveredName: String?
  var recovered = false
  var doc = Document()
  var dirty = false { didSet { updateTitle() } }
  var percent = 100
  var status = true, wrap = false
  var restoreFrame: NSRect?
  var maximized: Bool { restoreFrame != nil }
  var baseFont = Faces.ui(21.65)
  var updating = false
  init(app: PadApp?, size: NSSize = NSSize(width: 890, height: 906)) {
    self.app = app
    let rect = NSRect(origin: .zero, size: size)
    window = PadWindow(
      contentRect: rect, styleMask: [.borderless, .resizable, .closable, .miniaturizable],
      backing: .buffered, defer: false)
    storage.addLayoutManager(manager)
    manager.addTextContainer(container)
    editor = TypeArea(frame: NSRect(x: 0, y: 0, width: 860, height: 780), textContainer: container)
    super.init()
    let prefs = UserDefaults.standard
    if app != nil {
      if let name = prefs.string(forKey: "font"),
        let f = NSFont(name: name, size: min(120, max(6, prefs.double(forKey: "size"))))
      {
        baseFont = f
      }
      wrap = prefs.bool(forKey: "wrap")
      status = !prefs.bool(forKey: "hideStatus")
      Ink.classic = !prefs.bool(forKey: "smooth")
    }
    window.contentView = root
    root.owner = self
    window.appearance = NSAppearance(named: .aqua)
    window.owner = self
    window.delegate = self
    window.acceptsMouseMovedEvents = true
    window.isReleasedWhenClosed = false
    window.hasShadow = true
    window.minSize = NSSize(width: 520, height: 472)
    window.backgroundColor = .white
    bar.owner = self
    statusBar.owner = self
    for rail in [vertical, horizontal] { rail.scroll = scroll }
    [bar, scroll, vertical, horizontal, statusBar, dropdown].forEach { root.addSubview($0) }
    dropdown.isHidden = true
    let sh = NSShadow()
    sh.shadowColor = NSColor.black.withAlphaComponent(0.30)
    sh.shadowBlurRadius = 5
    sh.shadowOffset = NSSize(width: 3, height: -3)
    dropdown.shadow = sh
    scroll.backgroundColor = .white
    scroll.drawsBackground = true
    scroll.hasVerticalScroller = false
    scroll.hasHorizontalScroller = false
    scroll.automaticallyAdjustsContentInsets = false
    scroll.contentInsets = .init(top: 0, left: 0, bottom: 0, right: 0)
    scroll.documentView = editor
    editor.owner = self
    editor.delegate = self
    editor.allowsUndo = true
    editor.isRichText = false
    editor.importsGraphics = false
    editor.allowsImageEditing = false
    editor.usesFindBar = true
    editor.isIncrementalSearchingEnabled = true
    editor.isContinuousSpellCheckingEnabled = false
    editor.isGrammarCheckingEnabled = false
    editor.isAutomaticQuoteSubstitutionEnabled = false
    editor.isAutomaticDashSubstitutionEnabled = false
    editor.isAutomaticSpellingCorrectionEnabled = false
    editor.isAutomaticTextReplacementEnabled = false
    editor.smartInsertDeleteEnabled = false
    editor.isAutomaticLinkDetectionEnabled = false
    editor.isAutomaticDataDetectionEnabled = false
    if #available(macOS 15.0, *) { editor.writingToolsBehavior = .none }
    editor.drawsBackground = true
    editor.backgroundColor = .white
    editor.textColor = .black
    // Keep AppKit's exact insertion rect. Rounding the x coordinate independently
    // can leave a one-device-pixel stripe outside its erase rect on Retina.
    editor.insertionPointColor = .black
    editor.selectedTextAttributes = [
      .backgroundColor: color(0x0078d7), .foregroundColor: NSColor.white,
    ]
    editor.textContainerInset = NSSize(width: 5, height: 0)
    editor.isVerticallyResizable = true
    editor.isHorizontallyResizable = true
    editor.maxSize = NSSize(width: 10_000_000, height: 10_000_000)
    container.lineFragmentPadding = 0
    container.heightTracksTextView = false
    manager.usesFontLeading = false
    manager.allowsNonContiguousLayout = false
    for name in [NSView.boundsDidChangeNotification, NSView.frameDidChangeNotification] {
      NotificationCenter.default.addObserver(
        self, selector: #selector(scrolled), name: name, object: scroll.contentView)
    }
    NotificationCenter.default.addObserver(
      self, selector: #selector(scrolled), name: NSView.frameDidChangeNotification, object: editor)
    scroll.contentView.postsBoundsChangedNotifications = true
    editor.postsFrameChangedNotifications = true
    layout()
    loadNote(doc)
    window.makeFirstResponder(editor)
  }
  func show() {
    window.center()
    let cascade = CGFloat((app?.pads.count ?? 1) - 1).truncatingRemainder(dividingBy: 6) * 18
    window.setFrameOrigin(NSPoint(x: window.frame.minX + cascade, y: window.frame.minY - cascade))
    window.makeKeyAndOrderFront(nil)
  }
  func layout() {
    let w = root.bounds.width - 2
    let h = root.bounds.height - 2
    guard w > 0, h > 0 else { return }
    let sh: CGFloat = status ? 31 : 0
    let hh: CGFloat = wrap ? 0 : 22
    let paper = NSRect(x: 1, y: 68, width: w - 22, height: max(1, h - 67 - sh - hh))
    bar.frame = NSRect(x: 1, y: 1, width: w, height: 67)
    scroll.frame = paper
    vertical.frame = NSRect(x: paper.maxX, y: 68, width: 22, height: paper.height)
    horizontal.isHidden = wrap
    horizontal.frame = NSRect(x: 1, y: paper.maxY, width: paper.width, height: hh)
    statusBar.isHidden = !status
    statusBar.frame = NSRect(x: 1, y: paper.maxY + hh, width: w, height: sh)
    updatePaper()
  }
  func updatePaper() {
    let size = scroll.contentSize
    editor.minSize = size
    editor.isHorizontallyResizable = !wrap
    editor.autoresizingMask = wrap ? [.width] : []
    container.widthTracksTextView = wrap
    if wrap {
      editor.setFrameSize(.init(width: size.width, height: max(editor.frame.height, size.height)))
    } else {
      container.containerSize = NSSize(width: 10_000_000, height: 10_000_000)
    }
    editor.sizeToFit()
    scrolled()
  }
  @objc func scrolled() {
    vertical.needsDisplay = true
    horizontal.needsDisplay = true
  }
  func updateTitle() {
    let name = doc.url?.lastPathComponent ?? recoveredName ?? tr("제목 없음", "Untitled")
    let title =
      (dirty ? "*" : "") + name + (recovered ? tr(" (복구됨)", " (Recovered)") : "")
      + tr(" - 메모장", " - Notepad")
    bar.title = title
    window.title = title
    window.isDocumentEdited = dirty
  }
  func updateStatus() {
    let pos = lineColumn(editor.string as NSString, at: editor.selectedRange().location)
    statusBar.values = [
      "Ln \(pos.0), Col \(pos.1)", "\(percent)%", doc.ending.rawValue, doc.encoding.rawValue,
    ]
  }
  func loadNote(_ note: Document) {
    updating = true
    clearDraft()
    editor.unmarkText()
    doc = note
    editor.string = note.contents
    editor.setSelectedRange(NSRange(location: 0, length: 0))
    applyFont()
    editor.undoManager?.removeAllActions()
    editor.scroll(.zero)
    updating = false
    dirty = false
    updateStatus()
  }
  func setFont(_ f: NSFont) {
    guard f.pointSize >= 6, f.pointSize <= 120 else { return }
    baseFont = f
    if app != nil {
      UserDefaults.standard.set(f.fontName, forKey: "font")
      UserDefaults.standard.set(f.pointSize, forKey: "size")
    }
    applyFont()
  }
  func applyFont() {
    let pointSize = baseFont.pointSize * CGFloat(percent) / 100
    let font = NSFont(descriptor: baseFont.fontDescriptor, size: pointSize) ?? Faces.ui(pointSize)
    let style = NSMutableParagraphStyle()
    let height = max(round(pointSize * 30 / 21.65), ceil(font.ascender - font.descender))
    style.minimumLineHeight = height
    style.maximumLineHeight = height
    style.lineBreakMode = .byWordWrapping
    style.tabStops = []
    style.defaultTabInterval = round(pointSize * 2.8)
    let attributes: [NSAttributedString.Key: Any] = [
      .font: font, .foregroundColor: NSColor.black, .paragraphStyle: style, .ligature: 0,
    ]
    editor.font = font
    editor.defaultParagraphStyle = style
    storage.setAttributes(attributes, range: NSRange(location: 0, length: storage.length))
    editor.typingAttributes = attributes
    updatePaper()
    editor.needsDisplay = true
    updateStatus()
  }
  func toggleInk() {
    Ink.classic.toggle()
    UserDefaults.standard.set(!Ink.classic, forKey: "smooth")
    for pad in app?.pads ?? [self] {
      [pad.editor, pad.bar, pad.statusBar].forEach { $0.needsDisplay = true }
    }
  }
  func zoom(_ by: Int) {
    percent = by == 0 ? 100 : max(30, min(400, percent + by))
    applyFont()
    editor.scrollRangeToVisible(editor.selectedRange())
  }
  func toggleWrap() {
    wrap.toggle()
    if app != nil { UserDefaults.standard.set(wrap, forKey: "wrap") }
    layout()
    editor.scrollRangeToVisible(editor.selectedRange())
  }
  func toggleStatus() {
    status.toggle()
    if app != nil { UserDefaults.standard.set(!status, forKey: "hideStatus") }
    layout()
  }
  func textDidChange(_ notification: Notification) {
    editor.clearPreviousCaret()
    guard !updating else { return }
    dirty = true
    scheduleDraft()
    updateStatus()
    scrolled()
  }
  func textViewDidChangeSelection(_ notification: Notification) {
    editor.clearPreviousCaret()
    if !updating && status { updateStatus() }
  }
  func windowWillClose(_ notification: Notification) {
    closeMenu()
    clearDraft()
    app?.pads.removeAll { $0 === self }
  }
  func windowShouldClose(_ sender: NSWindow) -> Bool { mayClose() }
  func windowDidResize(_ notification: Notification) { layout() }
  func windowDidResignKey(_ notification: Notification) {
    editor.clearPreviousCaret()
    if draftTimer != nil { flushDraft() }
    closeMenu()
  }
  func windowDidBecomeKey(_ notification: Notification) {
    NSFontManager.shared.setSelectedFont(baseFont, isMultiple: false)
  }
  func maximize() {
    if let frame = restoreFrame {
      restoreFrame = nil
      window.setFrame(frame, display: true)
    } else if let frame = window.screen?.visibleFrame {
      restoreFrame = window.frame
      window.setFrame(frame, display: true)
    }
    bar.needsDisplay = true
  }
}
