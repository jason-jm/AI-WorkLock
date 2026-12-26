// Finder draws the two draggable icons and their labels over this artwork.
import AppKit

let size = NSSize(width: 580, height: 334)
let canvas = NSRect(origin: .zero, size: size)
func color(_ hex: Int) -> NSColor {
    NSColor(srgbRed: CGFloat(hex >> 16) / 255, green: CGFloat(hex >> 8 & 255) / 255,
            blue: CGFloat(hex & 255) / 255, alpha: 1)
}

func drawText(_ text: String, centerY: CGFloat, size: CGFloat, weight: NSFont.Weight, tint: Int) {
    let attrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: size, weight: weight), .foregroundColor: color(tint)
    ]
    let bounds = text.size(withAttributes: attrs)
    text.draw(at: NSPoint(x: round(canvas.midX - bounds.width / 2),
                          y: round(canvas.height - centerY - bounds.height / 2)), withAttributes: attrs)
}

for scale in [1, 2] {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width) * scale,
                               pixelsHigh: Int(size.height) * scale, bitsPerSample: 8, samplesPerPixel: 4,
                               hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                               bytesPerRow: 0, bitsPerPixel: 0)!
    rep.size = size
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    NSGradient(colors: [color(0xFFF3E4), color(0xFFFBF8), color(0xEFEEFF)])!
        .draw(in: canvas, angle: -16)
    drawText("AI-Awake Lockscreen", centerY: 51, size: 28, weight: .bold, tint: 0x302839)
    drawText("macOS 13+    ·    Apple silicon & Intel", centerY: 87, size: 14, weight: .regular, tint: 0x665C69)

    let arrow = NSBezierPath()
    arrow.lineWidth = 4
    arrow.lineCapStyle = .round
    arrow.lineJoinStyle = .round
    let y = size.height - 184
    arrow.move(to: NSPoint(x: 256, y: y))
    arrow.line(to: NSPoint(x: 324, y: y))
    arrow.move(to: NSPoint(x: 311, y: y + 13))
    arrow.line(to: NSPoint(x: 324, y: y))
    arrow.line(to: NSPoint(x: 311, y: y - 13))
    color(0xE96E36).setStroke()
    arrow.stroke()
    NSGraphicsContext.restoreGraphicsState()
    let suffix = scale == 2 ? "@2x" : ""
    let destination = URL(fileURLWithPath: "build/Installer\(suffix).png")
    try rep.representation(using: .png, properties: [:])!.write(to: destination)
}
