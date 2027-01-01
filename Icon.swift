import AppKit

let base = "build/Outlet.iconset"
try FileManager.default.createDirectory(atPath: base, withIntermediateDirectories: true)
for n in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let size = n * scale
        let bmp = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8, samplesPerPixel: 4,
            hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bmp)
        let x = CGFloat(size) / 1024
        let tx = NSAffineTransform()
        tx.scale(by: x)
        tx.concat()
        let rect = NSRect(x: 88, y: 88, width: 848, height: 848)
        let shape = NSBezierPath(roundedRect: rect, xRadius: 201, yRadius: 201)
        let shadow = NSShadow()
        shadow.shadowColor = NSColor.black.withAlphaComponent(0.20)
        shadow.shadowOffset = NSSize(width: 0, height: -16)
        shadow.shadowBlurRadius = 23
        shadow.set()
        NSColor.systemBlue.setFill()
        shape.fill()
        NSShadow().set()
        NSGradient(
            starting: NSColor(srgbRed: 0.21, green: 0.62, blue: 1, alpha: 1),
            ending: NSColor(srgbRed: 0.065, green: 0.27, blue: 0.94, alpha: 1))!.draw(in: shape, angle: -74)
        NSColor.white.withAlphaComponent(0.45).setStroke()
        shape.lineWidth = 6
        shape.stroke()
        let p = NSBezierPath()
        p.lineWidth = 82
        p.lineCapStyle = .round
        p.lineJoinStyle = .round
        for dir: CGFloat in [-1, 1] {
            p.move(to: NSPoint(x: 512, y: 260))
            p.line(to: NSPoint(x: 512, y: 399))
            p.curve(
                to: NSPoint(x: 512 + dir * 123, y: 620), controlPoint1: NSPoint(x: 512, y: 510),
                controlPoint2: NSPoint(x: 512 + dir * 80, y: 578))
            p.line(to: NSPoint(x: 512 + dir * 245, y: 736))
            p.line(to: NSPoint(x: 512 + dir * 97, y: 736))
            p.move(to: NSPoint(x: 512 + dir * 245, y: 736))
            p.line(to: NSPoint(x: 512 + dir * 245, y: 586))
        }
        NSColor.white.setStroke()
        p.stroke()
        NSGraphicsContext.restoreGraphicsState()
        let suffix = scale == 2 ? "@2x" : ""
        try bmp.representation(using: .png, properties: [:])!.write(
            to: URL(fileURLWithPath: "\(base)/icon_\(n)x\(n)\(suffix).png"))
    }
}
