import AppKit

let folder = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

func icon(size: Int) throws -> Data {
    guard let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size,
                                         bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
                                         isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0,
                                         bitsPerPixel: 32),
          let graphics = NSGraphicsContext(bitmapImageRep: bitmap) else { throw CocoaError(.fileWriteUnknown) }
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = graphics
    defer { NSGraphicsContext.restoreGraphicsState() }
    let context = graphics.cgContext
    let scale = CGFloat(size) / 1024
    context.scaleBy(x: scale, y: scale)
    let tile = NSBezierPath(roundedRect: CGRect(x: 100, y: 100, width: 824, height: 824),
                            xRadius: 188, yRadius: 188)
    context.saveGState()
    context.setShadow(offset: CGSize(width: 0, height: -12 * scale), blur: 17 * scale,
                      color: NSColor.black.withAlphaComponent(0.4).cgColor)
    NSColor.black.setFill()
    tile.fill()
    context.restoreGState()
    let navy = NSColor(srgbRed: 0.025, green: 0.08, blue: 0.24, alpha: 1)
    let blue = NSColor(srgbRed: 0.14, green: 0.38, blue: 0.96, alpha: 1)
    let mint = NSColor(srgbRed: 0.27, green: 1, blue: 0.85, alpha: 1)
    NSGradient(starting: navy, ending: blue)?.draw(in: tile, angle: 70)
    for index in 0...2 {
        let y = 250 + index * 147
        let drive = NSBezierPath(roundedRect: CGRect(x: 225, y: y, width: 574, height: 108),
                                 xRadius: 46, yRadius: 46)
        if index == 2 {
            NSColor.white.withAlphaComponent(0.45).setStroke()
            drive.lineWidth = 15
            drive.stroke()
        } else {
            NSGradient(starting: index == 0 ? mint : .white, ending: .white)?.draw(in: drive, angle: 25)
            navy.setFill()
            NSBezierPath(ovalIn: CGRect(x: 689, y: y + 30, width: 48, height: 48)).fill()
        }
    }
    let arrow = NSBezierPath()
    arrow.move(to: CGPoint(x: 393, y: 696))
    arrow.line(to: CGPoint(x: 512, y: 792))
    arrow.line(to: CGPoint(x: 631, y: 696))
    arrow.lineWidth = 60
    arrow.lineCapStyle = .round
    arrow.lineJoinStyle = .round
    mint.setStroke()
    arrow.stroke()
    guard let png = bitmap.representation(using: .png, properties: [:]) else { throw CocoaError(.fileWriteUnknown) }
    return png
}

for points in [16, 32, 128, 256, 512] {
    for factor in [1, 2] {
        let name = "icon_\(points)x\(points)\(factor == 2 ? "@2x" : "").png"
        try icon(size: points * factor).write(to: folder.appendingPathComponent(name))
    }
}
