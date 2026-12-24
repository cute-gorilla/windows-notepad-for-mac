import AppKit

class Canvas: NSView {
  override var isFlipped: Bool { true }
  var hoverPoint = NSPoint(x: -1, y: -1)
  private var tracking: NSTrackingArea?
  override func updateTrackingAreas() {
    super.updateTrackingAreas()
    if let tracking { removeTrackingArea(tracking) }
    let t = NSTrackingArea(
      rect: .zero,
      options: [.inVisibleRect, .activeInKeyWindow, .mouseEnteredAndExited, .mouseMoved],
      owner: self, userInfo: nil)
    addTrackingArea(t)
    tracking = t
  }
  func point(_ event: NSEvent) -> NSPoint { convert(event.locationInWindow, from: nil) }
  override func mouseMoved(with event: NSEvent) {
    hoverPoint = point(event)
    needsDisplay = true
  }
  override func mouseExited(with event: NSEvent) {
    hoverPoint = NSPoint(x: -1, y: -1)
    needsDisplay = true
  }
  override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}
func pageIcon(_ r: NSRect) {
  NSGraphicsContext.saveGraphicsState()
  let t = NSAffineTransform()
  t.translateX(by: r.minX, yBy: r.minY)
  t.scaleX(by: r.width / 24, yBy: r.height / 24)
  t.concat()
  fill(NSRect(x: 3, y: 3, width: 18, height: 20), 0x528eac)
  fill(NSRect(x: 2, y: 2, width: 18, height: 20), 0x8bc7e0)
  fill(NSRect(x: 3, y: 4, width: 16, height: 16), 0xe6f6fc)
  for n: CGFloat in [4, 7, 10, 13, 16] { fill(NSRect(x: n, y: 1, width: 1.4, height: 4), 0x507687) }
  for n: CGFloat in [7, 10, 13, 16] {
    fill(NSRect(x: 5, y: n, width: n == 16 ? 7 : 12, height: 0.8), 0x79aecc)
  }
  NSGraphicsContext.restoreGraphicsState()
}

final class TopBar: Canvas {
  weak var owner: Editor?
  var names: [String] {
    Language.english
      ? ["File", "Edit", "Format", "View", "Help"] : ["파일(F)", "편집(E)", "서식(O)", "보기(V)", "도움말(H)"]
  }
  var widths: [CGFloat] { Language.english ? [46, 48, 78, 58, 58] : [67, 67, 71, 69, 92] }
  var active: Int? { didSet { needsDisplay = true } }
  var title = "" { didSet { if title != oldValue { needsDisplay = true } } }
  func slot(_ i: Int) -> NSRect {
    NSRect(x: widths.prefix(i).reduce(0, +), y: 39, width: widths[i], height: 27)
  }
  func hit(_ p: NSPoint) -> Int? { names.indices.first { slot($0).contains(p) } }
  func control(_ i: Int) -> NSRect {
    NSRect(x: bounds.width - 64 * CGFloat(3 - i), y: 0, width: 64, height: 39)
  }
  override func draw(_ dirtyRect: NSRect) {
    fill(bounds, 0xffffff)
    fill(NSRect(x: 0, y: 66, width: bounds.width, height: 1), 0xe4e4e4)
    pageIcon(NSRect(x: 10, y: 8, width: 22, height: 22))
    label(title, NSRect(x: 36, y: 0, width: max(0, bounds.width - 230), height: 39))
    for i in 0...2 {
      let b = control(i)
      let hover = b.contains(hoverPoint)
      if hover { fill(b, i == 2 ? 0xe81123 : 0xe5e5e5) }
      let x = b.midX.rounded() + 0.5
      let y: CGFloat = 19.5
      let c = hover && i == 2 ? 0xffffff : 0x151515
      switch i {
      case 0: stroke(.init(x: x - 7, y: y), .init(x: x + 7, y: y), c)
      case 1:
        color(c).setStroke()
        if owner?.maximized == true {
          NSBezierPath(rect: NSRect(x: x - 4, y: y - 6, width: 10, height: 10)).stroke()
          let f = NSRect(x: x - 7, y: y - 3, width: 10, height: 10)
          fill(f, hover ? 0xe5e5e5 : 0xffffff)
          NSBezierPath(rect: f).stroke()
        } else {
          NSBezierPath(rect: NSRect(x: x - 6, y: y - 6, width: 12, height: 12)).stroke()
        }
      default:
        stroke(.init(x: x - 6, y: y - 6), .init(x: x + 6, y: y + 6), c)
        stroke(.init(x: x - 6, y: y + 6), .init(x: x + 6, y: y - 6), c)
      }
    }
    for (i, s) in names.enumerated() {
      let b = slot(i)
      if active == i || b.contains(hoverPoint) { fill(b, active == i ? 0xcce8ff : 0xe5f3ff) }
      label(s, b.insetBy(dx: 7, dy: 0))
    }
  }
  override func mouseDown(with event: NSEvent) {
    let p = point(event)
    if let n = hit(p) {
      owner?.menu(n)
      return
    }
    if let i = (0...2).first(where: { control($0).contains(p) }) {
      while let e = window?.nextEvent(matching: [.leftMouseDragged, .leftMouseUp]) {
        if e.type == .leftMouseUp {
          guard control(i).contains(point(e)) else { return }
          if i == 2 {
            window?.performClose(nil)
          } else if i == 1 {
            owner?.maximize()
          } else {
            window?.miniaturize(nil)
          }
          break
        }
      }
    } else if p.y < 39 {
      if event.clickCount == 2 { owner?.maximize() } else { window?.performDrag(with: event) }
    }
  }
}

final class StatusBar: Canvas {
  weak var owner: Editor?
  var values = ["Ln 1, Col 1", "100%", "Windows (CRLF)", "UTF-8"] {
    didSet { if values != oldValue { needsDisplay = true } }
  }
  override func draw(_ dirtyRect: NSRect) {
    fill(bounds, 0xf0f0f0)
    fill(NSRect(x: 0, y: 0, width: bounds.width, height: 1), 0xdadada)
    let total = min(584, bounds.width)
    let widths: [CGFloat] = [total - 396, 72, 183, 141]
    var x = bounds.width - total
    for (i, w) in widths.enumerated() {
      fill(NSRect(x: x, y: 3, width: 1, height: bounds.height - 5), 0xd7d7d7)
      label(
        values[i], NSRect(x: x + 12, y: 0, width: w - 15, height: bounds.height), size: 16.5,
        color: color(0x111111))
      x += w
    }
    for n in [5, 9, 13] {
      stroke(
        .init(x: bounds.width - CGFloat(n), y: bounds.height - 2),
        .init(x: bounds.width - 2, y: bounds.height - CGFloat(n)), 0xaaaaaa)
    }
  }
  override func resetCursorRects() {
    super.resetCursorRects()
    addCursorRect(
      NSRect(x: bounds.width - 20, y: bounds.height - 20, width: 20, height: 20), cursor: .crosshair
    )
  }
  override func mouseDown(with event: NSEvent) {
    let right = bounds.width - point(event).x
    if right < 20, point(event).y > bounds.height - 20, let window {
      let start = NSEvent.mouseLocation
      let rect = window.frame
      while let e = window.nextEvent(matching: [.leftMouseDragged, .leftMouseUp]),
        e.type != .leftMouseUp
      {
        let now = NSEvent.mouseLocation
        let w = max(window.minSize.width, rect.width + now.x - start.x)
        let h = max(window.minSize.height, rect.height - now.y + start.y)
        window.setFrame(NSRect(x: rect.minX, y: rect.maxY - h, width: w, height: h), display: true)
      }
      return
    }
    if right < 141 {
      owner?.chooseFormat(true)
    } else if right < 324 {
      owner?.chooseFormat(false)
    } else if right < 396 {
      owner?.zoom(0)
    }
  }
}

final class Rail: Canvas {
  weak var scroll: NSScrollView?
  let vertical: Bool
  init(_ vertical: Bool) {
    self.vertical = vertical
    super.init(frame: .zero)
  }
  required init?(coder: NSCoder) { fatalError() }
  private var length: CGFloat { vertical ? bounds.height : bounds.width }
  private func along(_ p: NSPoint) -> CGFloat { vertical ? p.y : p.x }
  private func part(_ d: CGFloat, _ size: CGFloat) -> NSRect {
    vertical
      ? NSRect(x: 0, y: d, width: 22, height: size) : NSRect(x: d, y: 0, width: size, height: 22)
  }
  private var metrics: (limit: CGFloat, start: CGFloat, len: CGFloat, track: CGFloat) {
    guard let clip = scroll?.contentView, let doc = clip.documentView else { return (0, 0, 0, 0) }
    let size = vertical ? doc.frame.height : doc.frame.width
    let page = vertical ? clip.bounds.height : clip.bounds.width
    let limit = max(0, size - page)
    let track = length - 44
    let len = max(25, floor(track * page / max(size, 1)))
    return (
      limit, 22 + ((track - len) * along(clip.bounds.origin) / max(1, limit)).rounded(), len,
      track - len
    )
  }
  override func draw(_ dirtyRect: NSRect) {
    fill(bounds, 0xf1f1f1)
    let m = metrics
    if m.limit > 0.5 {
      let thumb = part(m.start, m.len)
      fill(thumb, thumb.contains(hoverPoint) ? 0xa6a6a6 : 0xcdcdcd)
    }
    for sign: CGFloat in [-1, 1] {
      let b = part(sign < 0 ? 0 : length - 22, 22)
      if b.contains(hoverPoint) && m.limit > 0 { fill(b, 0xd8d8d8) }
      let c = m.limit > 0 ? 0x606060 : 0xc6c6c6
      for dx: CGFloat in [-5, 5] {
        stroke(
          .init(x: b.midX + (vertical ? dx : -2 * sign), y: b.midY + (vertical ? -2 * sign : dx)),
          .init(x: b.midX + (vertical ? 0 : 2 * sign), y: b.midY + (vertical ? 2 * sign : 0)), c,
          width: 1.5)
      }
    }
  }
  override func mouseDown(with event: NSEvent) {
    let m = metrics
    guard let scroll, m.limit > 0, let doc = scroll.documentView else { return }
    let clip = scroll.contentView
    let p = along(point(event))
    let base = along(clip.bounds.origin)
    func go(_ offset: CGFloat) {
      let pos = min(m.limit, max(0, offset))
      var pt = clip.bounds.origin
      if vertical { pt.y = pos } else { pt.x = pos }
      doc.scroll(pt)
    }
    if part(m.start, m.len).contains(point(event)) {
      while let e = window?.nextEvent(matching: [.leftMouseDragged, .leftMouseUp]),
        e.type != .leftMouseUp
      {
        go(base + (along(point(e)) - p) * m.limit / max(m.track, 1))
      }
    } else {
      let step: CGFloat =
        (p < 22 || p > length - 22) ? 30 : (vertical ? clip.bounds.height : clip.bounds.width) * 0.9
      go(base + (p < m.start ? -step : step))
    }
  }
  override func scrollWheel(with event: NSEvent) { scroll?.scrollWheel(with: event) }
}
