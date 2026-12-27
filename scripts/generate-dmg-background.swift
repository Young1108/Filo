#!/usr/bin/env swift
// Generates the Finder background used by scripts/package-dmg.sh.
// Run: xcrun swift scripts/generate-dmg-background.swift
import AppKit
import Foundation

let width: CGFloat = 640
let height: CGFloat = 400
let repository = URL(fileURLWithPath: #filePath)
  .deletingLastPathComponent()
  .deletingLastPathComponent()
let packaging = repository.appendingPathComponent("packaging")

func color(_ hex: UInt32, alpha: CGFloat = 1) -> NSColor {
  NSColor(
    srgbRed: CGFloat((hex >> 16) & 0xff) / 255,
    green: CGFloat((hex >> 8) & 0xff) / 255,
    blue: CGFloat(hex & 0xff) / 255,
    alpha: alpha
  )
}

func rounded(_ rect: NSRect, radius: CGFloat, fill: NSColor, border: NSColor? = nil) {
  let path = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
  fill.setFill()
  path.fill()
  if let border {
    border.setStroke()
    path.lineWidth = 1
    path.stroke()
  }
}

func centeredText(
  _ text: String,
  atX x: CGFloat,
  top: CGFloat,
  font: NSFont,
  color: NSColor,
  kern: CGFloat = 0
) {
  let attributes: [NSAttributedString.Key: Any] = [
    .font: font,
    .foregroundColor: color,
    .kern: kern,
  ]
  let size = (text as NSString).size(withAttributes: attributes)
  (text as NSString).draw(
    at: NSPoint(x: x - size.width / 2, y: height - top - size.height),
    withAttributes: attributes
  )
}

func drawBackground() {
  let bounds = NSRect(x: 0, y: 0, width: width, height: height)

  // Warm paper-like base with a very soft blue lift behind the app icon.
  NSGradient(colors: [color(0xF7FAFF), color(0xE8F0FF)])?
    .draw(in: bounds, angle: -90)

  let glow = NSGradient(colors: [
    color(0x6EA8FE, alpha: 0.16),
    color(0x6EA8FE, alpha: 0),
  ])
  glow?.draw(
    in: NSBezierPath(ovalIn: NSRect(x: 42, y: 104, width: 300, height: 260)),
    relativeCenterPosition: NSPoint(x: -0.25, y: 0.1)
  )

  // Faint card silhouettes echo the app's horizontal shelf without competing
  // with the two real Finder icons.
  for (index, rect) in [
    NSRect(x: -48, y: -50, width: 230, height: 118),
    NSRect(x: 226, y: -62, width: 230, height: 118),
    NSRect(x: 486, y: -50, width: 230, height: 118),
  ].enumerated() {
    rounded(
      rect,
      radius: 22,
      fill: color(0xFFFFFF, alpha: index == 1 ? 0.28 : 0.18),
      border: color(0x8D877D, alpha: 0.08)
    )
  }

  centeredText(
    "Filo",
    atX: width / 2,
    top: 36,
    font: .systemFont(ofSize: 29, weight: .semibold),
    color: color(0x1D1D1F),
    kern: -0.7
  )
  centeredText(
    "Native clipboard history and smart search",
    atX: width / 2,
    top: 76,
    font: .systemFont(ofSize: 12.5, weight: .regular),
    color: color(0x465977)
  )

  // Drop targets. Finder draws the actual app and Applications icons on top.
  for x in [100.0, 380.0] {
    rounded(
      NSRect(x: x, y: 139, width: 160, height: 160),
      radius: 34,
      fill: color(0xFFFFFF, alpha: 0.52),
      border: color(0x8D877D, alpha: 0.13)
    )
  }

  // Drag guide between the two targets.
  let accent = color(0x3478F6)
  let guide = NSBezierPath()
  guide.move(to: NSPoint(x: 275, y: 219))
  guide.line(to: NSPoint(x: 365, y: 219))
  guide.lineWidth = 0.9
  guide.setLineDash([2, 4], count: 2, phase: 0)
  accent.withAlphaComponent(0.5).setStroke()
  guide.stroke()

  for direction in [-1.0, 1.0] {
    let chevron = NSBezierPath()
    chevron.move(to: NSPoint(x: 320 + direction * 10, y: 226))
    chevron.line(to: NSPoint(x: 320 + direction * 2, y: 219))
    chevron.line(to: NSPoint(x: 320 + direction * 10, y: 212))
    chevron.lineWidth = 1.4
    accent.withAlphaComponent(0.56).setStroke()
    chevron.stroke()
  }

  rounded(
    NSRect(x: 306, y: 202, width: 28, height: 34),
    radius: 14,
    fill: color(0xFFFFFF, alpha: 0.82),
    border: accent.withAlphaComponent(0.2)
  )
  let arrow = NSBezierPath()
  arrow.move(to: NSPoint(x: 316, y: 224))
  arrow.line(to: NSPoint(x: 324, y: 219))
  arrow.line(to: NSPoint(x: 316, y: 214))
  arrow.lineWidth = 1.5
  arrow.lineCapStyle = .round
  accent.setStroke()
  arrow.stroke()

  centeredText(
    "Drag to Applications",
    atX: width / 2,
    top: 320,
    font: .systemFont(ofSize: 11.5, weight: .medium),
    color: color(0x2C3B51)
  )
  centeredText(
    "macOS 26+  ·  Apple Silicon",
    atX: width / 2,
    top: 343,
    font: .systemFont(ofSize: 10, weight: .regular),
    color: color(0x8B857C)
  )

  // Small corner metadata, deliberately quiet.
  centeredText(
    "1.0.0",
    atX: 58,
    top: 367,
    font: .monospacedDigitSystemFont(ofSize: 9.5, weight: .regular),
    color: color(0x9A948B)
  )
  centeredText(
    "Filo",
    atX: width - 62,
    top: 367,
    font: .systemFont(ofSize: 9.5, weight: .regular),
    color: color(0x9A948B)
  )
}

func render(scale: Int, fileName: String) throws {
  let pixelsWide = Int(width) * scale
  let pixelsHigh = Int(height) * scale
  guard let rep = NSBitmapImageRep(
    bitmapDataPlanes: nil,
    pixelsWide: pixelsWide,
    pixelsHigh: pixelsHigh,
    bitsPerSample: 8,
    samplesPerPixel: 4,
    hasAlpha: true,
    isPlanar: false,
    colorSpaceName: .deviceRGB,
    bytesPerRow: 0,
    bitsPerPixel: 0
  ) else {
    fatalError("Unable to allocate \(fileName)")
  }
  rep.size = NSSize(width: width, height: height)

  guard let context = NSGraphicsContext(bitmapImageRep: rep) else {
    fatalError("Unable to create graphics context")
  }
  NSGraphicsContext.saveGraphicsState()
  NSGraphicsContext.current = context
  // NSBitmapImageRep already maps its 640×400pt logical size onto the pixel
  // buffer, so drawing stays in points for both the 1x and 2x renders.
  context.cgContext.setAllowsAntialiasing(true)
  context.cgContext.setShouldAntialias(true)
  drawBackground()
  NSGraphicsContext.restoreGraphicsState()

  guard let data = rep.representation(using: .png, properties: [:]) else {
    fatalError("Unable to encode \(fileName)")
  }
  try data.write(to: packaging.appendingPathComponent(fileName), options: .atomic)
  print("wrote packaging/\(fileName) (\(pixelsWide)×\(pixelsHigh))")
}

try render(scale: 1, fileName: "dmg-background.png")
try render(scale: 2, fileName: "dmg-background@2x.png")
