import AppKit
import CoreGraphics

let out = URL(fileURLWithPath: CommandLine.arguments[1])
// ICNS chunks contain a four-byte type, a big-endian length and a PNG payload.
func chunk(_ id: String, _ bytes: Data) -> Data {
  let count = UInt32(bytes.count + 8).bigEndian
  return Data(id.utf8) + withUnsafeBytes(of: count) { Data($0) } + bytes
}
let types = [
  ["icp4", "ic11"], ["icp5", "ic12"], ["ic07", "ic13"], ["ic08", "ic14"], ["ic09", "ic10"],
]
var body = Data()
for (index, n) in [16, 32, 128, 256, 512].enumerated() {
  for mult in 1...2 {
    let w = n * mult
    let ctx = CGContext(
      data: nil, width: w, height: w, bitsPerComponent: 8, bytesPerRow: w * 4,
      space: CGColorSpace(name: CGColorSpace.sRGB)!,
      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    let scale = CGFloat(w) / 1024
    ctx.scaleBy(x: scale, y: scale)
    func box(
      _ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, _ r: CGFloat, _ rgb: Int
    ) {
      ctx.setFillColor(
        red: CGFloat(rgb >> 16) / 255, green: CGFloat(rgb >> 8 & 255) / 255,
        blue: CGFloat(rgb & 255) / 255, alpha: 1)
      ctx.addPath(
        CGPath(
          roundedRect: CGRect(x: x, y: y, width: width, height: height), cornerWidth: r,
          cornerHeight: r, transform: nil))
      ctx.fillPath()
    }
    box(102, 90, 820, 820, 178, 0x00519b)
    box(102, 112, 820, 808, 178, 0x1587db)
    box(121, 147, 782, 768, 161, 0x2299ec)
    box(203, 173, 618, 587, 47, 0x064685)
    box(203, 220, 618, 555, 47, 0x98c8e6)
    box(203, 250, 618, 534, 47, 0xffffff)
    for i in 0..<6 {
      let x = CGFloat(i * 91 + 264)
      box(x - 7, 698, 55, 55, 26, 0x215189)
      box(x, 708, 40, 134, 20, 0xbeddeb)
      box(x + 6, 729, 23, 109, 11, 0xffffff)
    }
    box(291, 565, 442, 39, 12, 0x217bc0)
    box(291, 459, 442, 39, 12, 0x217bc0)
    box(291, 353, 255, 39, 12, 0x217bc0)
    let bitmap = NSBitmapImageRep(cgImage: ctx.makeImage()!)
    body += chunk(types[index][mult - 1], bitmap.representation(using: .png, properties: [:])!)
  }
}
try chunk("icns", body).write(to: out)
precondition(NSImage(contentsOf: out)?.isValid == true)
