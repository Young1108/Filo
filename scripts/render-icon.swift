// 统一从折页路径导出应用图标、菜单栏模板与文档资源。运行 swift scripts/render-icon.swift。
import AppKit

let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
let assets = root.appending(path: "Filo/Assets.xcassets")

func render(_ pixels: Int, template: Bool = false) throws -> Data {
  let image = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
    bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
    colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
  let ctx = NSGraphicsContext(bitmapImageRep: image)!.cgContext
  let scale = CGFloat(pixels) / (template ? 360 : 1024)
  ctx.translateBy(x: 0, y: CGFloat(pixels))
  ctx.scaleBy(x: scale, y: -scale)
  if template {
    ctx.translateBy(x: -70, y: -66)
  } else {
    let tile = CGPath(roundedRect: CGRect(x: 100, y: 100, width: 824, height: 824),
                      cornerWidth: 190, cornerHeight: 190, transform: nil)
    ctx.addPath(tile)
    ctx.clip()
    let stops = [CGColor(red: 0.10, green: 0.41, blue: 1, alpha: 1),
                 CGColor(red: 0.01, green: 0.26, blue: 0.90, alpha: 1)]
    let gradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                              colors: stops as CFArray, locations: [0,1])!
    ctx.drawLinearGradient(gradient, start: CGPoint(x: 512,y: 100), end: CGPoint(x: 512,y: 924), options: [])
    ctx.translateBy(x: 100, y: 100)
    ctx.scaleBy(x: 1.648, y: 1.648)
  }
  func move(_ x: CGFloat, _ y: CGFloat) { ctx.move(to: CGPoint(x:x, y:y)) }
  func line(_ x: CGFloat, _ y: CGFloat) { ctx.addLine(to: CGPoint(x:x, y:y)) }
  func curve(_ x: CGFloat, _ y: CGFloat, _ a: CGFloat, _ b: CGFloat) {
    ctx.addQuadCurve(to: CGPoint(x:x, y:y), control: CGPoint(x:a, y:b))
  }
  ctx.setFillColor(template ? NSColor.black.cgColor : NSColor.white.cgColor)
  move(109, 275)
  line(162, 111); curve(200, 83, 170, 83)
  line(329, 83); line(402, 159); line(387, 208)
  curve(350, 234, 381, 234); line(185, 234)
  curve(165, 249, 170, 234); line(149, 301); line(126, 301)
  curve(109, 275, 101, 301); ctx.fillPath()
  move(127, 386); line(165, 274)
  curve(188, 256, 170, 256); line(335, 256)
  curve(350, 278, 357, 256); line(337, 318)
  curve(309, 339, 331, 339); line(247, 339)
  line(226, 398); curve(201, 417, 221, 417); line(148, 417)
  curve(127, 386, 116, 417); ctx.fillPath()
  // 单色模板留出透明折痕，避免小尺寸下两个平面粘在一起。
  if template { ctx.setBlendMode(.clear); ctx.setLineWidth(18) }
  ctx.setFillColor(CGColor(red: 0.55, green: 0.79, blue: 1, alpha: 1))
  move(329,83); line(318,136); curve(336,159, 313,159); line(402,159)
  if template { ctx.strokePath() } else { ctx.fillPath() }
  return image.representation(using: .png, properties: [:])!
}

let app = assets.appending(path: "AppIcon.appiconset")
let menu = assets.appending(path: "StatusBarMenuImage.imageset")
func catalog(_ folder: URL, sizes: [Int], template: Bool) throws {
  var images = [[String:String]]()
  for size in sizes {
    for scale in 1...2 {
      let file = "Filo-\(size)@\(scale)x.png"
      try render(size * scale, template: template).write(to: folder.appending(path: file))
      var entry = ["filename":file, "scale":"\(scale)x", "idiom":"mac"]
      if !template { entry["size"] = "\(size)x\(size)" }
      images.append(entry)
    }
  }
  var catalog: [String: Any] = ["images":images, "info":["author":"xcode", "version":1]]
  if template { catalog["properties"] = ["template-rendering-intent":"template"] }
  try JSONSerialization.data(withJSONObject: catalog, options: [.prettyPrinted, .sortedKeys])
    .write(to: folder.appending(path: "Contents.json"))
}
try catalog(app, sizes: [16,32,128,256,512], template: false)
try catalog(menu, sizes: [16], template: true)
try render(256).write(to: root.appending(path: "docs/assets/filo.png"))
