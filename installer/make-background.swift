import AppKit

// Usage: swift make-background.swift <app-icon-1024.png> <out-prefix>
// Writes <out-prefix>.png (620x418) and <out-prefix>@2x.png for the Installer window background:
// the app icon in the bottom-left corner under the step list, with a soft maroon glow.
let args = CommandLine.arguments
let icon = NSImage(contentsOfFile: args[1])!
let maroon = NSColor(srgbRed: 0.581, green: 0.088, blue: 0.319, alpha: 1)

for scale in [1, 2] {
    let w = 620 * scale, h = 418 * scale
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: w, pixelsHigh: h, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    rep.size = NSSize(width: 620, height: 418)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

    let iconRect = NSRect(x: 26, y: 26, width: 116, height: 116)
    let glow = NSGradient(colors: [maroon.withAlphaComponent(0.35), maroon.withAlphaComponent(0)])!
    glow.draw(fromCenter: NSPoint(x: iconRect.midX, y: iconRect.midY), radius: 0,
              toCenter: NSPoint(x: iconRect.midX, y: iconRect.midY), radius: 150, options: [])
    icon.draw(in: iconRect)

    NSGraphicsContext.restoreGraphicsState()
    let suffix = scale == 2 ? "@2x" : ""
    try! rep.representation(using: .png, properties: [:])!
        .write(to: URL(fileURLWithPath: "\(args[2])\(suffix).png"))
}
