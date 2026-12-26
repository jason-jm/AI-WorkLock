// Renders the app icon into an .iconset folder: swift make_icon.swift <output.iconset>
import AppKit

let output = URL(fileURLWithPath: CommandLine.arguments[1])
try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)

let variants: [(name: String, pixels: Int)] = [
    ("16x16", 16), ("16x16@2x", 32), ("32x32", 32), ("32x32@2x", 64),
    ("128x128", 128), ("128x128@2x", 256), ("256x256", 256), ("256x256@2x", 512),
    ("512x512", 512), ("512x512@2x", 1024),
]

func render(pixels: Int) -> Data {
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
    )!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

    let size = CGFloat(pixels)
    // Follow the macOS icon grid: an 824/1024 body with rounded corners.
    let body = NSRect(x: 0, y: 0, width: size, height: size).insetBy(dx: size * 0.0977, dy: size * 0.0977)
    let shape = NSBezierPath(roundedRect: body, xRadius: body.width * 0.225, yRadius: body.width * 0.225)
    NSGradient(colors: [
        NSColor(calibratedRed: 1.00, green: 0.66, blue: 0.28, alpha: 1),
        NSColor(calibratedRed: 0.91, green: 0.33, blue: 0.18, alpha: 1),
    ])!.draw(in: shape, angle: -90)

    // Draw our own cup and steam so the icon can be built entirely from source.
    let ctx = NSGraphicsContext.current!.cgContext
    ctx.scaleBy(x: size / 1024, y: size / 1024)
    NSColor.white.set()
    let handle = NSBezierPath()
    handle.move(to: NSPoint(x: 660, y: 564))
    handle.curve(to: NSPoint(x: 640, y: 401),
                 controlPoint1: NSPoint(x: 835, y: 605), controlPoint2: NSPoint(x: 816, y: 402))
    handle.lineWidth = 46
    handle.stroke()
    let cup = NSBezierPath()
    cup.move(to: NSPoint(x: 278, y: 598))
    cup.curve(to: NSPoint(x: 688, y: 598),
              controlPoint1: NSPoint(x: 278, y: 670), controlPoint2: NSPoint(x: 688, y: 670))
    cup.curve(to: NSPoint(x: 482, y: 339),
              controlPoint1: NSPoint(x: 688, y: 406), controlPoint2: NSPoint(x: 605, y: 339))
    cup.curve(to: NSPoint(x: 278, y: 598),
              controlPoint1: NSPoint(x: 359, y: 339), controlPoint2: NSPoint(x: 278, y: 406))
    cup.close()
    cup.appendOval(in: NSRect(x: 316, y: 566, width: 334, height: 50))
    cup.windingRule = .evenOdd
    cup.fill()
    NSBezierPath(roundedRect: NSRect(x: 235, y: 264, width: 536, height: 46),
                 xRadius: 23, yRadius: 23).fill()
    if pixels >= 32 {
        for (x, y) in [(436.0, 774.0), (533.0, 747.0)] {
            let steam = NSBezierPath()
            steam.move(to: NSPoint(x: x, y: 693))
            steam.curve(to: NSPoint(x: x + 9, y: y),
                        controlPoint1: NSPoint(x: x - 42, y: 727),
                        controlPoint2: NSPoint(x: x + 38, y: y - 29))
            steam.lineCapStyle = .round
            steam.lineWidth = 30
            steam.stroke()
        }
    }
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

for variant in variants {
    try render(pixels: variant.pixels).write(to: output.appendingPathComponent("icon_\(variant.name).png"))
}
