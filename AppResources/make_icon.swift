import AppKit

let output = CommandLine.arguments[1]
let sizes = [16, 32, 64, 128, 256, 512, 1024]

for size in sizes {
    let image = NSImage(size: NSSize(width: size, height: size))
    image.lockFocus()
    let rect = NSRect(x: 0, y: 0, width: size, height: size)
    let background = NSBezierPath(roundedRect: rect.insetBy(dx: CGFloat(size) * 0.055, dy: CGFloat(size) * 0.055), xRadius: CGFloat(size) * 0.24, yRadius: CGFloat(size) * 0.24)
    NSColor(calibratedRed: 0.97, green: 0.96, blue: 0.97, alpha: 1).setFill()
    background.fill()

    let barWidth = CGFloat(size) * 0.085
    let gap = CGFloat(size) * 0.07
    let startX = CGFloat(size) * 0.28
    let colors = [
        NSColor(calibratedRed: 0.85, green: 0.31, blue: 0.87, alpha: 1),
        NSColor(calibratedRed: 1.0, green: 0.52, blue: 0.08, alpha: 1),
        NSColor(calibratedRed: 0.26, green: 0.72, blue: 0.91, alpha: 1)
    ]
    let heights: [CGFloat] = [0.42, 0.58, 0.34]
    for index in 0..<3 {
        let height = CGFloat(size) * heights[index]
        let bar = NSBezierPath(roundedRect: NSRect(x: startX + CGFloat(index) * (barWidth + gap), y: CGFloat(size) * 0.22, width: barWidth, height: height), xRadius: barWidth / 2, yRadius: barWidth / 2)
        colors[index].setFill()
        bar.fill()
    }
    image.unlockFocus()

    guard let data = image.tiffRepresentation,
          let bitmap = NSBitmapImageRep(data: data),
          let png = bitmap.representation(using: .png, properties: [:])
    else { continue }
    try png.write(to: URL(fileURLWithPath: "\(output)/icon_\(size)x\(size).png"))
}
