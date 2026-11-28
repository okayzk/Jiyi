// Modified by Targo contributors.
// Legacy bundle fallback for builders without Icon Composer support. Build a
// complete iconset from the checked-in default render, on the macOS icon grid.
import AppKit

let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
guard CommandLine.arguments.count == 3,
      let source = NSImage(contentsOf: root.appendingPathComponent(CommandLine.arguments[2])) else {
    fatalError("Usage: swift Scripts/generate-icons.swift <output.icns> <preview.png>")
}
let iconset = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID()).iconset")
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: false)
defer { try? FileManager.default.removeItem(at: iconset) }
for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let size = points * scale
        let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8,
                                      samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                                      bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        let context = NSGraphicsContext(bitmapImageRep: bitmap)!
        NSGraphicsContext.current = context
        context.imageInterpolation = .high
        let side = CGFloat(size)
        source.draw(in: NSRect(x: 0, y: 0, width: side, height: side).insetBy(dx: side * 100/1024, dy: side * 100/1024))
        NSGraphicsContext.restoreGraphicsState()
        let suffix = scale == 2 ? "@2x" : ""
        try bitmap.representation(using: .png, properties: [:])!.write(to: iconset.appendingPathComponent("icon_\(points)x\(points)\(suffix).png"))
    }
}
let task = Process()
task.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
task.arguments = ["-c", "icns", iconset.path, "-o", CommandLine.arguments[1]]
try task.run()
task.waitUntilExit()
if task.terminationStatus != 0 {
    throw NSError(domain: "jiyi.iconutil", code: Int(task.terminationStatus))
}
