import AppKit
import CoreGraphics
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

var sourceRect = NSRect(origin: .zero, size: source.size)
guard let sourceCGImage = source.cgImage(
    forProposedRect: &sourceRect,
    context: nil,
    hints: nil
) else {
    fputs("Unable to decode VOX LIVE launcher artwork.\n", stderr)
    exit(1)
}

let side = 1024
guard let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
      let context = CGContext(
        data: nil,
        width: side,
        height: side,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: colorSpace,
        bitmapInfo: CGBitmapInfo.byteOrder32Big.rawValue
            | CGImageAlphaInfo.premultipliedLast.rawValue
      ) else {
    fputs("Unable to create sRGB iOS app icon bitmap.\n", stderr)
    exit(1)
}

// Render an opaque background first, then composite the source artwork over it.
context.setFillColor(
    CGColor(
        red: 10.0 / 255.0,
        green: 10.0 / 255.0,
        blue: 18.0 / 255.0,
        alpha: 1.0
    )
)
context.fill(CGRect(x: 0, y: 0, width: side, height: side))
context.interpolationQuality = .high
context.draw(
    sourceCGImage,
    in: CGRect(x: 0, y: 0, width: side, height: side)
)

guard let flattenedImage = context.makeImage() else {
    fputs("Unable to flatten VOX LIVE launcher artwork.\n", stderr)
    exit(1)
}

let bitmap = NSBitmapImageRep(cgImage: flattenedImage)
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
