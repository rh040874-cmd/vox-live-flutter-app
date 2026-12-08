import AppKit
import Foundation

guard CommandLine.arguments.count == 3 else {
    fputs("Usage: render-ios-app-icon.swift SOURCE DESTINATION\n", stderr)
    exit(2)
}

let sourcePath = CommandLine.arguments[1]
let destinationPath = CommandLine.arguments[2]
guard let source = NSImage(contentsOfFile: sourcePath) else {
    fputs("Unable to load VOX LIVE launcher artwork.\n", stderr)
    exit(1)
}

let side = 1024
guard let bitmap = NSBitmapImageRep(
    bitmapDataPlanes: nil,
    pixelsWide: side,
    pixelsHigh: side,
    bitsPerSample: 8,
    samplesPerPixel: 3,
    hasAlpha: false,
    isPlanar: false,
    colorSpaceName: .deviceRGB,
    bytesPerRow: 0,
    bitsPerPixel: 0
), let context = NSGraphicsContext(bitmapImageRep: bitmap) else {
    fputs("Unable to create opaque iOS app icon bitmap.\n", stderr)
    exit(1)
}

NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = context
context.imageInterpolation = .high

// Match the dark navy/purple VOX LIVE launcher background.
NSColor(calibratedRed: 10.0 / 255.0,
        green: 10.0 / 255.0,
        blue: 18.0 / 255.0,
        alpha: 1.0).setFill()
NSBezierPath(rect: NSRect(x: 0, y: 0, width: side, height: side)).fill()

source.draw(
    in: NSRect(x: 0, y: 0, width: side, height: side),
    from: NSRect(origin: .zero, size: source.size),
    operation: .sourceOver,
    fraction: 1.0
)
context.flushGraphics()
NSGraphicsContext.restoreGraphicsState()

guard let png = bitmap.representation(using: .png, properties: [:]) else {
    fputs("Unable to encode opaque VOX LIVE app icon.\n", stderr)
    exit(1)
}
do {
    try png.write(to: URL(fileURLWithPath: destinationPath), options: .atomic)
} catch {
    fputs("Unable to save VOX LIVE app icon: \(error)\n", stderr)
    exit(1)
}
