import AppKit
import CoreText

guard CommandLine.arguments.count == 2 else {
  FileHandle.standardError.write(
    Data("Usage: swift Scripts/render-icon.swift <output.iconset>\n".utf8))
  exit(2)
}

let output = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)

func drawWord(_ word: String, at center: CGPoint, size: CGFloat, in context: CGContext) {
  let base = NSFont.systemFont(ofSize: size, weight: .black)
  let descriptor = base.fontDescriptor.withDesign(.rounded) ?? base.fontDescriptor
  let font = NSFont(descriptor: descriptor, size: size) ?? base
  let text = NSAttributedString(
    string: word,
    attributes: [
      .font: font, .kern: -size * 0.071,
      .foregroundColor: NSColor(srgbRed: 0.08, green: 0.17, blue: 0.28, alpha: 1),
    ]
  )
  let line = CTLineCreateWithAttributedString(text)
  let bounds = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
  context.textMatrix = .identity
  context.textPosition = CGPoint(x: center.x - bounds.midX, y: center.y - bounds.midY)
  CTLineDraw(line, context)
}

func icon(size: Int) -> Data? {
  guard let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
    let context = CGContext(
      data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
      space: colorSpace, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )
  else { return nil }

  context.scaleBy(x: CGFloat(size) / 1024, y: CGFloat(size) / 1024)
  let tile = CGRect(x: 92, y: 92, width: 840, height: 840)
  let shape = CGPath(roundedRect: tile, cornerWidth: 196, cornerHeight: 196, transform: nil)
  context.addPath(shape)
  context.clip()

  let colors = [
    CGColor(srgbRed: 0.91, green: 0.96, blue: 1.00, alpha: 1),
    CGColor(srgbRed: 0.69, green: 0.83, blue: 0.97, alpha: 1),
  ]
  if let gradient = CGGradient(colorsSpace: colorSpace, colors: colors as CFArray, locations: nil) {
    context.drawLinearGradient(
      gradient, start: CGPoint(x: 160, y: 936), end: CGPoint(x: 840, y: 86),
      options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
    )
  }

  context.addPath(shape)
  context.setStrokeColor(CGColor(gray: 1, alpha: 0.28))
  context.setLineWidth(7)
  context.strokePath()

  context.translateBy(x: 512, y: 512)
  context.rotate(by: .pi / 22)
  drawWord("To", at: CGPoint(x: -53, y: 150), size: 326, in: context)
  drawWord("Do", at: CGPoint(x: 44, y: -132), size: 326, in: context)
  context.setLineWidth(18)
  context.setLineCap(.round)
  context.setStrokeColor(CGColor(srgbRed: 0.08, green: 0.17, blue: 0.28, alpha: 1))
  context.move(to: CGPoint(x: 43, y: -282))
  context.addQuadCurve(to: CGPoint(x: 216, y: -266), control: CGPoint(x: 138, y: -265))
  context.strokePath()
  guard let image = context.makeImage() else { return nil }
  return NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
}

for base in [16, 32, 128, 256, 512] {
  for scale in [1, 2] {
    let suffix = scale == 2 ? "@2x" : ""
    guard let data = icon(size: base * scale) else { throw CocoaError(.fileWriteUnknown) }
    try data.write(to: output.appending(path: "icon_\(base)x\(base)\(suffix).png"))
  }
}
