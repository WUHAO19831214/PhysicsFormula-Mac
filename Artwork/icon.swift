// Redraw the application mark at all Finder sizes. Uses system typefaces only.
import AppKit

let path = URL(fileURLWithPath: ".build/AppIcon.iconset")
try FileManager.default.createDirectory(at: path, withIntermediateDirectories: true)
for side in [16, 32, 128, 256, 512] {
  for scale in [1, 2] {
    let px = side * scale
    let bitmap = NSBitmapImageRep(
      bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px,
      bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
      colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    let ctx = NSGraphicsContext(bitmapImageRep: bitmap)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = ctx
    let ratio = CGFloat(px) / 1024
    ctx.cgContext.scaleBy(x: ratio, y: ratio)
    let tile = NSBezierPath(
      roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824),
      xRadius: 186, yRadius: 186)
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = NSColor.black.withAlphaComponent(0.28)
    shadow.shadowOffset = NSSize(width: 0, height: -12 * ratio)
    shadow.shadowBlurRadius = 22 * ratio
    shadow.set()
    NSColor.black.setFill()
    tile.fill()
    NSGraphicsContext.restoreGraphicsState()
    NSGradient(
      starting: NSColor(srgbRed: 0.10, green: 0.63, blue: 0.54, alpha: 1),
      ending: NSColor(srgbRed: 0.02, green: 0.28, blue: 0.30, alpha: 1))!
      .draw(in: tile, angle: -70)
    tile.lineWidth = 6
    NSColor.white.withAlphaComponent(0.22).setStroke()
    tile.stroke()
    let font = NSFont(name: "Georgia-BoldItalic", size: 476) ?? .boldSystemFont(ofSize: 476)
    let str = NSAttributedString(
      string: "ƒx", attributes: [.font: font, .foregroundColor: NSColor.white])
    let line = CTLineCreateWithAttributedString(str)
    let bounds = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
    ctx.cgContext.textPosition = CGPoint(x: 512 - bounds.midX, y: 512 - bounds.midY)
    CTLineDraw(line, ctx.cgContext)
    NSGraphicsContext.restoreGraphicsState()
    let file = "icon_\(side)x\(side)" + (scale == 2 ? "@2x" : "") + ".png"
    try bitmap.representation(using: .png, properties: [:])!.write(
      to: path.appendingPathComponent(file))
  }
}
