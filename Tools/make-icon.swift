// Draws the app icon: a card and its fading echoes. Run: swift Tools/make-icon.swift
import AppKit

let folder = URL(fileURLWithPath: "Resources/Assets.xcassets/AppIcon.appiconset")
let space = CGColorSpace(name: CGColorSpace.sRGB)!

func color(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> CGColor {
    CGColor(colorSpace: space, components: [r, g, b, a])!
}

func draw(_ pixels: Int) -> Data {
    let c = CGContext(data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0,
                      space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    c.scaleBy(x: CGFloat(pixels) / 1024, y: CGFloat(pixels) / 1024)
    let tile = CGPath(roundedRect: CGRect(x: 100, y: 100, width: 824, height: 824),
                      cornerWidth: 186, cornerHeight: 186, transform: nil)
    c.addPath(tile)
    c.clip()
    let background = CGGradient(colorsSpace: space,
                                colors: [color(0.17, 0.18, 0.24), color(0.03, 0.03, 0.05)] as CFArray,
                                locations: nil)!
    c.drawLinearGradient(background, start: CGPoint(x: 512, y: 924), end: CGPoint(x: 512, y: 100), options: [])

    let card = CGPath(roundedRect: CGRect(x: -150, y: -215, width: 300, height: 430),
                      cornerWidth: 38, cornerHeight: 38, transform: nil)
    for (x, angle, alpha) in [(360.0, 0.24, 0.10), (430.0, 0.12, 0.24), (500.0, 0.0, 0.48), (580.0, -0.12, 1.0)] {
        c.saveGState()
        c.translateBy(x: x, y: 512)
        c.rotate(by: angle)
        if alpha == 1 { c.setShadow(offset: CGSize(width: 0, height: -14), blur: 50, color: color(0, 0, 0, 0.5)) }
        c.addPath(card)
        c.setFillColor(color(0.97, 0.96, 0.93, alpha))
        c.fillPath()
        if alpha == 1 {
            c.setShadow(offset: .zero, blur: 0, color: nil)
            // Spade
            let p = CGMutablePath()
            p.move(to: CGPoint(x: 0, y: 105))
            p.addCurve(to: CGPoint(x: -88, y: -22), control1: CGPoint(x: -22, y: 60), control2: CGPoint(x: -88, y: 34))
            p.addCurve(to: CGPoint(x: -10, y: -44), control1: CGPoint(x: -88, y: -80), control2: CGPoint(x: -30, y: -84))
            p.addQuadCurve(to: CGPoint(x: -38, y: -100), control: CGPoint(x: -12, y: -84))
            p.addLine(to: CGPoint(x: 38, y: -100))
            p.addQuadCurve(to: CGPoint(x: 10, y: -44), control: CGPoint(x: 12, y: -84))
            p.addCurve(to: CGPoint(x: 88, y: -22), control1: CGPoint(x: 30, y: -84), control2: CGPoint(x: 88, y: -80))
            p.addCurve(to: CGPoint(x: 0, y: 105), control1: CGPoint(x: 88, y: 34), control2: CGPoint(x: 22, y: 60))
            c.addPath(p)
            c.setFillColor(color(0.07, 0.07, 0.10))
            c.fillPath()
        }
        c.restoreGState()
    }
    return NSBitmapImageRep(cgImage: c.makeImage()!).representation(using: .png, properties: [:])!
}

var images: [[String: String]] = []
for size in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let name = "icon_\(size)@\(scale)x.png"
        try draw(size * scale).write(to: folder.appendingPathComponent(name))
        images.append(["idiom": "mac", "size": "\(size)x\(size)", "scale": "\(scale)x", "filename": name])
    }
}
let contents: [String: Any] = ["images": images, "info": ["version": 1, "author": "xcode"]]
try JSONSerialization.data(withJSONObject: contents, options: [.prettyPrinted, .sortedKeys])
    .write(to: folder.appendingPathComponent("Contents.json"))
