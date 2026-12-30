import AppKit

let output = URL(fileURLWithPath: CommandLine.arguments[1])
for points in [16, 32, 128, 256, 512] {
  for scale in [1, 2] {
    let pixels = points * scale
    let bitmap = NSBitmapImageRep(
      bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8,
      samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
      bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
    let factor = CGFloat(pixels) / 1024
    NSGraphicsContext.current!.cgContext.scaleBy(x: factor, y: factor)
    let tile = NSBezierPath(
      roundedRect: NSRect(x: 92, y: 92, width: 840, height: 840), xRadius: 190, yRadius: 190)
    NSGradient(
      starting: NSColor(srgbRed: 0.04, green: 0.76, blue: 0.72, alpha: 1),
      ending: NSColor(srgbRed: 0.11, green: 0.22, blue: 0.69, alpha: 1))!.draw(in: tile, angle: -65)
    let rotation = NSAffineTransform()
    rotation.translateX(by: 512, yBy: 512)
    rotation.rotate(byDegrees: 45)
    rotation.concat()
    NSColor.white.setStroke()
    for offset in [CGFloat(-175), 175] {
      let ring = NSBezierPath(
        roundedRect: NSRect(x: offset - 178, y: -139, width: 356, height: 278), xRadius: 139,
        yRadius: 139)
      ring.lineWidth = 70
      ring.stroke()
    }
    let bridge = NSBezierPath()
    bridge.move(to: NSPoint(x: -130, y: 0))
    bridge.line(to: NSPoint(x: 130, y: 0))
    bridge.lineWidth = 68
    bridge.lineCapStyle = .round
    bridge.stroke()
    NSGraphicsContext.restoreGraphicsState()
    let suffix = scale == 2 ? "@2x" : ""
    try bitmap.representation(using: .png, properties: [:])!.write(
      to: output.appendingPathComponent("icon_\(points)x\(points)\(suffix).png"))
  }
}
