import AppKit
import CoreText

/// Only resolves fonts already present on this Mac. No font file is copied or bundled.
enum Faces {
  static let family: String = {
    if NSFont(name: "Malgun Gothic", size: 16) == nil {
      for base in ["/Applications", NSHomeDirectory() + "/Applications"] {
        for app in ["Word", "Excel", "PowerPoint", "OneNote", "Outlook"] {
          let path = base + "/Microsoft \(app).app/Contents/Resources/DFonts/malgun.ttf"
          guard FileManager.default.fileExists(atPath: path) else { continue }
          if CTFontManagerRegisterFontsForURL(URL(fileURLWithPath: path) as CFURL, .process, nil) {
            return "MalgunGothic"
          }
        }
      }
    }
    return NSFont(name: "Malgun Gothic", size: 16)?.fontName ?? "AppleSDGothicNeo-Regular"
  }()
  static func ui(_ size: CGFloat = 17) -> NSFont {
    NSFont(name: family, size: size) ?? NSFont.systemFont(ofSize: size)
  }
}

/// Win10-like logical pixel grid. Rasterize a transparent ink layer at 3x horizontal resolution,
/// then apply a small reconstruction filter. Never quantize the document or the IME state.
enum Ink {
  static var classic = true
  private static let srgb = CGColorSpace(name: CGColorSpace.sRGB)!
  static func render(_ area: NSRect, _ draw: () -> Void) {
    guard classic, let output = NSGraphicsContext.current?.cgContext else {
      draw()
      return
    }
    let rect = area.integral
    guard !rect.isNull, rect.width > 0, rect.height > 0 else { return }
    guard rect.width < 6000, rect.height < 4500, rect.width * rect.height < 6_000_000 else {
      draw()
      return
    }
    let w = Int(rect.width)
    let h = Int(rect.height)
    let flags = CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
    guard
      let tmp = CGContext(
        data: nil, width: w * 3, height: h, bitsPerComponent: 8, bytesPerRow: w * 12, space: srgb,
        bitmapInfo: flags),
      let dest = CGContext(
        data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: srgb,
        bitmapInfo: flags),
      let input = tmp.data?.assumingMemoryBound(to: UInt8.self),
      let pix = dest.data?.assumingMemoryBound(to: UInt8.self)
    else {
      draw()
      return
    }
    tmp.translateBy(x: 0, y: CGFloat(h))
    tmp.scaleBy(x: 3, y: -1)
    tmp.translateBy(x: -rect.minX, y: -rect.minY)
    tmp.setShouldSmoothFonts(false)
    tmp.setShouldAntialias(true)
    tmp.setShouldSubpixelPositionFonts(true)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: tmp, flipped: true)
    draw()
    NSGraphicsContext.restoreGraphicsState()
    tmp.flush()
    // Neutral coverage avoids colored fringes on scaled displays. Preserve highlighted text and emoji.
    for i in 0..<(w * h) {
      let a = i * 12
      let b = i * 4
      let x = Int(input[a + 3])
      let y = Int(input[a + 7])
      let z = Int(input[a + 11])
      if x + y + z == 0 { continue }
      let alpha = (x + y + z + 1) / 3
      let tuned = (alpha * 229 + 127) / 255
      pix[b + 3] = UInt8(tuned)
      for c in 0...2 {
        let n = a + c
        let channel = (Int(input[n]) + Int(input[n + 4]) + Int(input[n + 8]) + 1) / 3
        pix[b + c] = UInt8(min(tuned, channel * tuned / max(1, alpha)))
      }
    }
    guard let bitmap = dest.makeImage() else {
      draw()
      return
    }
    output.saveGState()
    output.interpolationQuality = .none
    output.translateBy(x: rect.minX, y: rect.maxY)
    output.scaleBy(x: 1, y: -1)
    output.draw(bitmap, in: NSRect(origin: .zero, size: rect.size))
    output.restoreGState()
  }
}
final class PaperLayout: NSLayoutManager {
  override func drawGlyphs(forGlyphRange range: NSRange, at origin: NSPoint) {
    guard let context = NSGraphicsContext.current,
      let container = textContainers.first, let view = container.textView, !view.hasMarkedText(),
      let storage = textStorage, storage.length > 0
    else {
      super.drawGlyphs(forGlyphRange: range, at: origin)
      return
    }
    let area = context.cgContext.boundingBoxOfClipPath.intersection(view.visibleRect).insetBy(
      dx: -1, dy: -1)
    guard !area.isNull else { return }
    Ink.render(area) { super.drawGlyphs(forGlyphRange: range, at: origin) }
  }
}
func label(_ s: String, _ rect: NSRect, size: CGFloat = 17, color: NSColor = .black) {
  let font = Faces.ui(size)
  let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color]
  let h = (s as NSString).size(withAttributes: attrs).height
  NSGraphicsContext.saveGraphicsState()
  NSBezierPath(rect: rect).addClip()
  Ink.render(rect) {
    (s as NSString).draw(
      at: NSPoint(x: rect.minX, y: rect.minY + round((rect.height - h) / 2)), withAttributes: attrs)
  }
  NSGraphicsContext.restoreGraphicsState()
}
func color(_ hex: Int) -> NSColor {
  NSColor(
    srgbRed: CGFloat((hex >> 16) & 255) / 255, green: CGFloat((hex >> 8) & 255) / 255,
    blue: CGFloat(hex & 255) / 255, alpha: 1)
}
func fill(_ r: NSRect, _ hex: Int) {
  color(hex).setFill()
  r.fill()
}
func stroke(_ p: NSPoint, _ q: NSPoint, _ c: Int, width: CGFloat = 1) {
  let path = NSBezierPath()
  path.lineWidth = width
  path.move(to: p)
  path.line(to: q)
  color(c).setStroke()
  path.stroke()
}
