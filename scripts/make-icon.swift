#!/usr/bin/env swift
//
// scripts/make-icon.swift
//
// Regenerates the AutoSort app icon from code:
//   AutoSort/Resources/Assets.xcassets/AppIcon.appiconset/*.png
//   AutoSort/Resources/AppIcon.icns             (disk-image volume icon)
//
// Usage: ./scripts/make-icon.swift
// Nothing here touches user data; it only writes icon assets into the repo.

import AppKit
import Foundation

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let assetSet = root.appendingPathComponent("AutoSort/Resources/Assets.xcassets/AppIcon.appiconset")
let icnsWork = root.appendingPathComponent(".build/icon-work")
let icnsPath = root.appendingPathComponent("AutoSort/Resources/AppIcon.icns")

let masterSize: CGFloat = 1024

// Brand palette: deep blue body, warm amber accent for the sort arrow.
func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(
        srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
        green: CGFloat((hex >> 8) & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255,
        alpha: alpha
    )
}

/// z-rounded rectangle with continuous-ish corners, matching the macOS grid.
func squircle(_ rect: NSRect, radius: CGFloat) -> NSBezierPath {
    NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
}

/// Back plate plus tab. The angled step is what makes the silhouette read as a
/// folder instead of a plain card at 16 px.
func drawFolderBack(in rect: NSRect) {
    let w = rect.width
    let h = rect.height
    let radius = w * 0.09
    let tabDrop = h * 0.16
    let tabEnd = rect.minX + w * 0.40

    let back = NSBezierPath()
    let left = rect.minX
    let right = rect.maxX
    let top = rect.maxY
    let bottom = rect.minY

    back.move(to: NSPoint(x: left + radius, y: top))
    back.line(to: NSPoint(x: tabEnd - radius * 0.5, y: top))
    back.curve(
        to: NSPoint(x: tabEnd + radius * 0.55, y: top - tabDrop),
        controlPoint1: NSPoint(x: tabEnd + radius * 0.05, y: top),
        controlPoint2: NSPoint(x: tabEnd + radius * 0.35, y: top - tabDrop * 0.85)
    )
    back.line(to: NSPoint(x: right - radius, y: top - tabDrop))
    back.curve(
        to: NSPoint(x: right, y: top - tabDrop - radius * 0.6),
        controlPoint1: NSPoint(x: right - radius * 0.45, y: top - tabDrop),
        controlPoint2: NSPoint(x: right, y: top - tabDrop - radius * 0.2)
    )
    back.line(to: NSPoint(x: right, y: bottom + radius))
    back.curve(
        to: NSPoint(x: right - radius, y: bottom),
        controlPoint1: NSPoint(x: right, y: bottom + radius * 0.45),
        controlPoint2: NSPoint(x: right - radius * 0.45, y: bottom)
    )
    back.line(to: NSPoint(x: left + radius, y: bottom))
    back.curve(
        to: NSPoint(x: left, y: bottom + radius),
        controlPoint1: NSPoint(x: left + radius * 0.45, y: bottom),
        controlPoint2: NSPoint(x: left, y: bottom + radius * 0.45)
    )
    back.line(to: NSPoint(x: left, y: top - radius))
    back.curve(
        to: NSPoint(x: left + radius, y: top),
        controlPoint1: NSPoint(x: left, y: top - radius * 0.45),
        controlPoint2: NSPoint(x: left + radius * 0.45, y: top)
    )
    back.close()

    let backGradient = NSGradient(colors: [color(0xFFFFFF), color(0xE8EDF7)])!
    backGradient.draw(in: back, angle: -90)
}

/// Front lip. Drawn after the arrow so the arrow appears to drop behind it.
func drawFolderFront(in rect: NSRect) {
    let w = rect.width
    let h = rect.height
    let radius = w * 0.09
    let flapTop = rect.minY + h * 0.40

    let inset = w * 0.015
    let flap = squircle(
        NSRect(
            x: rect.minX + inset,
            y: rect.minY,
            width: w - inset * 2,
            height: flapTop - rect.minY
        ),
        radius: radius * 0.9
    )

    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = color(0x0A1B4A, 0.22)
    shadow.shadowBlurRadius = 18
    shadow.shadowOffset = NSSize(width: 0, height: 10)
    shadow.set()
    let flapGradient = NSGradient(colors: [color(0xFFFFFF), color(0xD9E1EF)])!
    flapGradient.draw(in: flap, angle: -90)
    NSGraphicsContext.restoreGraphicsState()

    // Specular top edge on the lip.
    let edge = NSBezierPath()
    edge.move(to: NSPoint(x: rect.minX + w * 0.10, y: flapTop - h * 0.006))
    edge.line(to: NSPoint(x: rect.maxX - w * 0.10, y: flapTop - h * 0.006))
    edge.lineWidth = h * 0.014
    color(0xFFFFFF, 0.75).setStroke()
    edge.stroke()
}

func drawArrow(into folderRect: NSRect, endingAbove flapTop: CGFloat) {
    // Amber arrow dropping into the folder mouth.
    let shaftWidth = folderRect.width * 0.15
    let headWidth = folderRect.width * 0.33
    let cx = folderRect.minX + folderRect.width * 0.63
    let topY = folderRect.maxY - folderRect.height * 0.04
    let tipY = flapTop + folderRect.height * 0.02
    let headHeight = folderRect.height * 0.26

    let arrow = NSBezierPath()
    arrow.move(to: NSPoint(x: cx - shaftWidth / 2, y: topY))
    arrow.line(to: NSPoint(x: cx + shaftWidth / 2, y: topY))
    arrow.line(to: NSPoint(x: cx + shaftWidth / 2, y: tipY + headHeight))
    arrow.line(to: NSPoint(x: cx + headWidth / 2, y: tipY + headHeight))
    arrow.line(to: NSPoint(x: cx, y: tipY))
    arrow.line(to: NSPoint(x: cx - headWidth / 2, y: tipY + headHeight))
    arrow.line(to: NSPoint(x: cx - shaftWidth / 2, y: tipY + headHeight))
    arrow.close()

    let gradient = NSGradient(colors: [color(0xFFC64D), color(0xF08A00)])!
    gradient.draw(in: arrow, angle: -90)
}

func renderMaster() -> NSBitmapImageRep {
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: Int(masterSize),
        pixelsHigh: Int(masterSize),
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    )!
    rep.size = NSSize(width: masterSize, height: masterSize)

    NSGraphicsContext.saveGraphicsState()
    let context = NSGraphicsContext(bitmapImageRep: rep)!
    NSGraphicsContext.current = context
    context.imageInterpolation = .high
    context.shouldAntialias = true

    // Icon body follows Apple's 824/1024 macOS grid.
    let bodyInset: CGFloat = 100
    let body = NSRect(
        x: bodyInset,
        y: bodyInset,
        width: masterSize - bodyInset * 2,
        height: masterSize - bodyInset * 2
    )
    let bodyPath = squircle(body, radius: body.width * 0.2237)

    // Soft ambient shadow under the tile.
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = color(0x0B1B4D, 0.32)
    shadow.shadowBlurRadius = 36
    shadow.shadowOffset = NSSize(width: 0, height: -14)
    shadow.set()
    color(0x1B3FA8, 0.9).setFill()
    bodyPath.fill()
    NSGraphicsContext.restoreGraphicsState()

    // Body gradient with a light source from the top.
    let bodyGradient = NSGradient(colors: [color(0x4C86FF), color(0x1D46C8), color(0x14307F)])!
    bodyGradient.draw(in: bodyPath, angle: -90)

    // Inner top highlight.
    NSGraphicsContext.saveGraphicsState()
    bodyPath.addClip()
    let highlight = NSBezierPath(ovalIn: NSRect(
        x: body.minX - body.width * 0.15,
        y: body.midY + body.height * 0.08,
        width: body.width * 1.3,
        height: body.height * 0.95
    ))
    NSGradient(colors: [color(0xFFFFFF, 0.26), color(0xFFFFFF, 0.0)])!
        .draw(in: highlight, angle: -90)
    NSGraphicsContext.restoreGraphicsState()

    // Hairline inner edge keeps the tile crisp on light backgrounds.
    NSGraphicsContext.saveGraphicsState()
    let inner = squircle(body.insetBy(dx: 1.5, dy: 1.5), radius: body.width * 0.2237 - 1.5)
    inner.lineWidth = 3
    color(0xFFFFFF, 0.22).setStroke()
    inner.stroke()
    NSGraphicsContext.restoreGraphicsState()

    // Folder glyph, centred with optical bias.
    let folderWidth = body.width * 0.56
    let folderHeight = folderWidth * 0.80
    let folderRect = NSRect(
        x: body.midX - folderWidth / 2,
        y: body.midY - folderHeight / 2 - body.height * 0.01,
        width: folderWidth,
        height: folderHeight
    )

    drawFolderBack(in: folderRect)

    let flapTop = folderRect.minY + folderRect.height * 0.40
    drawArrow(into: folderRect, endingAbove: flapTop)

    drawFolderFront(in: folderRect)

    NSGraphicsContext.restoreGraphicsState()
    return rep
}

func pngData(from rep: NSBitmapImageRep, size: Int) -> Data {
    let bitmap = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: size,
        pixelsHigh: size,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    )!

    let image = NSImage(size: NSSize(width: masterSize, height: masterSize))
    image.addRepresentation(rep)

    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
    NSGraphicsContext.current?.imageInterpolation = .high
    image.draw(
        in: NSRect(x: 0, y: 0, width: size, height: size),
        from: NSRect(x: 0, y: 0, width: masterSize, height: masterSize),
        operation: .copy,
        fraction: 1,
        respectFlipped: false,
        hints: [.interpolation: NSImageInterpolation.high]
    )
    NSGraphicsContext.restoreGraphicsState()
    return bitmap.representation(using: .png, properties: [:])!
}

let master = renderMaster()

// Asset catalog entries required for macOS.
let entries: [(point: Int, scale: Int)] = [
    (16, 1), (16, 2),
    (32, 1), (32, 2),
    (128, 1), (128, 2),
    (256, 1), (256, 2),
    (512, 1), (512, 2),
]

try FileManager.default.createDirectory(at: assetSet, withIntermediateDirectories: true)

var imagesJSON: [String] = []
for entry in entries {
    let pixels = entry.point * entry.scale
    let name = "icon_\(entry.point)x\(entry.point)\(entry.scale == 2 ? "@2x" : "").png"
    let data = pngData(from: master, size: pixels)
    try data.write(to: assetSet.appendingPathComponent(name))
    imagesJSON.append("""
        {
          "filename" : "\(name)",
          "idiom" : "mac",
          "scale" : "\(entry.scale)x",
          "size" : "\(entry.point)x\(entry.point)"
        }
    """)
}

let contents = """
{
  "images" : [
\(imagesJSON.joined(separator: ",\n"))
  ],
  "info" : {
    "author" : "xcode",
    "version" : 1
  }
}

"""
try contents.write(
    to: assetSet.appendingPathComponent("Contents.json"),
    atomically: true,
    encoding: .utf8
)
try """
{
  "info" : {
    "author" : "xcode",
    "version" : 1
  }
}

""".write(
    to: root.appendingPathComponent("AutoSort/Resources/Assets.xcassets/Contents.json"),
    atomically: true,
    encoding: .utf8
)

// The .icns doubles as the disk-image volume icon, so it lives outside the
// asset catalog where the packaging script can copy it into the DMG.
try? FileManager.default.removeItem(at: icnsWork)
let iconset = icnsWork.appendingPathComponent("AutoSort.iconset")
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
for entry in entries {
    let pixels = entry.point * entry.scale
    let name = "icon_\(entry.point)x\(entry.point)\(entry.scale == 2 ? "@2x" : "").png"
    try pngData(from: master, size: pixels).write(to: iconset.appendingPathComponent(name))
}

let iconutil = Process()
iconutil.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
iconutil.arguments = ["-c", "icns", iconset.path, "-o", icnsPath.path]
try iconutil.run()
iconutil.waitUntilExit()
guard iconutil.terminationStatus == 0 else {
    FileHandle.standardError.write("iconutil failed\n".data(using: .utf8)!)
    exit(1)
}

print("wrote \(assetSet.path)")
print("wrote \(icnsPath.path)")
