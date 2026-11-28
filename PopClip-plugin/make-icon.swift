#!/usr/bin/env swift
// Modified by Targo contributors.
import AppKit

// Use the two approved Composer outlines as a single even-odd mask. PopClip
// tints the opaque bubble; the goose must be transparent, not painted white.
guard CommandLine.arguments.count == 3 else { fatalError("Usage: make-icon.swift <composer icon> <output.png>") }
let assets = URL(fileURLWithPath: CommandLine.arguments[1]).appendingPathComponent("Assets")
func contour(_ name: String) throws -> String {
    let xml = try XMLDocument(contentsOf: assets.appendingPathComponent("\(name).svg"))
    guard let path = xml.rootElement()?.elements(forLocalName: "path", uri: "http://www.w3.org/2000/svg").first,
          let d = path.attribute(forName: "d")?.stringValue else { throw CocoaError(.fileReadCorruptFile) }
    return d
}
let svg = """
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="44 44 168 168">
  <path fill="black" fill-rule="evenodd" d="\(try contour("Bubble")) \(try contour("Goose"))"/>
</svg>
"""
guard let image = NSImage(data: Data(svg.utf8)),
      let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 512, pixelsHigh: 512, bitsPerSample: 8,
                                   samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                                   bytesPerRow: 0, bitsPerPixel: 0),
      let context = NSGraphicsContext(bitmapImageRep: bitmap) else { throw CocoaError(.fileReadCorruptFile) }
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = context
image.draw(in: NSRect(x: 0, y: 0, width: 512, height: 512))
NSGraphicsContext.restoreGraphicsState()
guard let png = bitmap.representation(using: .png, properties: [:]) else { throw CocoaError(.fileWriteUnknown) }
try png.write(to: URL(fileURLWithPath: CommandLine.arguments[2]), options: .atomic)
