// Compose two real, offscreen SwiftUI views for the localized GitHub readmes.
import AppKit

let input = URL(fileURLWithPath: CommandLine.arguments[1])
let output = URL(fileURLWithPath: CommandLine.arguments[2])
let size = NSSize(width: 1180, height: 620)
let image = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 2360, pixelsHigh: 1240, bitsPerSample: 8,
                             samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                             colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
image.size = size
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: image)
NSGraphicsContext.current?.imageInterpolation = .high
let rect = NSRect(origin: .zero, size: size)
NSGradient(colors: [NSColor(srgbRed: 1, green: 0.80, blue: 0.58, alpha: 1),
                    NSColor(srgbRed: 0.97, green: 0.62, blue: 0.43, alpha: 1),
                    NSColor(srgbRed: 0.51, green: 0.49, blue: 0.72, alpha: 1)])!
    .draw(in: rect, angle: -25)
func panel(_ name: String, x: CGFloat, top: CGFloat, width: CGFloat, corner: CGFloat) {
    let content = NSImage(contentsOf: input.appendingPathComponent(name + ".png"))!
    let height = width * content.size.height / content.size.width
    let frame = NSRect(x: x, y: size.height - top - height, width: width, height: height)
    let outline = NSBezierPath(roundedRect: frame, xRadius: corner, yRadius: corner)
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowBlurRadius = 30
    shadow.shadowOffset = .init(width: 0, height: -10)
    shadow.shadowColor = NSColor.black.withAlphaComponent(0.32)
    shadow.set()
    NSColor.black.setFill()
    outline.fill()
    NSGraphicsContext.restoreGraphicsState()
    NSGraphicsContext.saveGraphicsState()
    outline.addClip()
    content.draw(in: frame)
    NSGraphicsContext.restoreGraphicsState()
    NSColor.white.withAlphaComponent(0.32).setStroke()
    outline.lineWidth = 1
    outline.stroke()
}
panel("cover", x: 284, top: 45, width: 848, corner: 16)
panel("menu", x: 54, top: 117, width: 390, corner: 18)
NSGraphicsContext.restoreGraphicsState()
try image.representation(using: .jpeg, properties: [.compressionFactor: 0.91])!.write(to: output)
