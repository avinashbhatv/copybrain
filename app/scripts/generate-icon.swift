#!/usr/bin/env swift
//
// generate-icon.swift — builds the CopyBrain app icon (.icns) from the artwork in
// CopyBrain/Resources/AppIcon-source.png.
//
// The artwork is masked to a clean rounded square (everything outside it becomes transparent,
// which also removes the small generator watermark in the corner of the source image).
//
// Usage: swift scripts/generate-icon.swift <output.icns|output.png> [source.png]
//

import AppKit
import Foundation

let args = CommandLine.arguments
guard args.count >= 2 else { print("Usage: generate-icon.swift <output.icns|output.png> [source.png]"); exit(1) }
let out = args[1]
let sourcePath = args.count >= 3 ? args[2] : "CopyBrain/Resources/AppIcon-source.png"
guard let source = NSImage(contentsOfFile: sourcePath) else { print("Cannot read \(sourcePath)"); exit(1) }

// Rounded-square bounds measured on the 1024 px source artwork.
let squircle = CGRect(x: 104, y: 104, width: 816, height: 816)
let cornerRadius: CGFloat = 188

func render(size: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8, samplesPerPixel: 4,
                               hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    let gc = NSGraphicsContext(bitmapImageRep: rep)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = gc
    let ctx = gc.cgContext
    ctx.interpolationQuality = .high
    let k = CGFloat(size) / 1024
    ctx.scaleBy(x: k, y: k)
    ctx.addPath(CGPath(roundedRect: squircle, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil))
    ctx.clip()
    source.draw(in: NSRect(x: 0, y: 0, width: 1024, height: 1024))
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

if out.hasSuffix(".png") {
    try render(size: 1024).write(to: URL(fileURLWithPath: out))
    print("Wrote \(out)")
} else {
    let dir = NSTemporaryDirectory() + "CopyBrain-\(UUID().uuidString).iconset"
    try FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
    let sizes: [(String, Int)] = [("16x16", 16), ("16x16@2x", 32), ("32x32", 32), ("32x32@2x", 64), ("128x128", 128), ("128x128@2x", 256),
                                  ("256x256", 256), ("256x256@2x", 512), ("512x512", 512), ("512x512@2x", 1024)]
    for (name, px) in sizes { try render(size: px).write(to: URL(fileURLWithPath: "\(dir)/icon_\(name).png")) }
    let p = Process()
    p.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
    p.arguments = ["-c", "icns", dir, "-o", out]
    try p.run(); p.waitUntilExit()
    try? FileManager.default.removeItem(atPath: dir)
    print(p.terminationStatus == 0 ? "Wrote \(out)" : "iconutil failed")
}
