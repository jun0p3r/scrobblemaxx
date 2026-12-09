import AppKit
import UniformTypeIdentifiers

// Usage: swift make-pkg-icon.swift <app-icon-1024.png> <out.png>
// Draws the system package icon with its tile recolored maroon and the app icon laid on top.
let args = CommandLine.arguments
let appIcon = NSImage(contentsOfFile: args[1])!
let size = 1024
let maroon = (r: 0.581, g: 0.088, b: 0.319)

let base = NSWorkspace.shared.icon(for: UTType("com.apple.installer-package-archive")!)
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8,
                           samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                           colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
base.draw(in: NSRect(x: 0, y: 0, width: size, height: size))
NSGraphicsContext.restoreGraphicsState()

// Recolor the blue tile to maroon, keeping its shading.
let p = rep.bitmapData!
for i in 0..<(size * size) {
    let o = i * 4
    let r = Double(p[o]), g = Double(p[o+1]), b = Double(p[o+2]), a = Double(p[o+3])
    guard a > 0, b > r + 40, b > g + 10 else { continue }
    let shade = min(1.25, (b / max(a, 1)) * 0.95)
    p[o]   = UInt8(min(255, maroon.r * 255 * shade * a / 255))
    p[o+1] = UInt8(min(255, maroon.g * 255 * shade * a / 255))
    p[o+2] = UInt8(min(255, maroon.b * 255 * shade * a / 255))
}

// Lay the flat app icon onto the tile's top face (isometric: rotate 45°, squash vertically).
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
let ctx = NSGraphicsContext.current!.cgContext
let center = CGPoint(x: 507, y: CGFloat(size) - 253)   // flip: AppKit origin is bottom-left
let diagonal: CGFloat = 690, squash: CGFloat = 0.385
let side = diagonal / sqrt(2)
ctx.translateBy(x: center.x, y: center.y)
ctx.scaleBy(x: 1, y: squash)
ctx.rotate(by: .pi / 4)
appIcon.draw(in: NSRect(x: -side / 2, y: -side / 2, width: side, height: side))
NSGraphicsContext.restoreGraphicsState()

try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: args[2]))
