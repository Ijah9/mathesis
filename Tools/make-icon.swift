import AppKit
import Foundation

// Generates Mathesis.app icon (matrix-style mark) into Assets/AppIcon.iconset
// and then packages it as Assets/AppIcon.icns using iconutil.

@main
struct MakeIcon {
    static func main() throws {
        let fm = FileManager.default
        let root = URL(fileURLWithPath: fm.currentDirectoryPath)
        let assets = root.appendingPathComponent("Assets", isDirectory: true)
        let iconset = assets.appendingPathComponent("AppIcon.iconset", isDirectory: true)
        try? fm.removeItem(at: iconset)
        try fm.createDirectory(at: iconset, withIntermediateDirectories: true)

        let sizes: [(String, Int)] = [
            ("icon_16x16.png", 16),
            ("icon_16x16@2x.png", 32),
            ("icon_32x32.png", 32),
            ("icon_32x32@2x.png", 64),
            ("icon_128x128.png", 128),
            ("icon_128x128@2x.png", 256),
            ("icon_256x256.png", 256),
            ("icon_256x256@2x.png", 512),
            ("icon_512x512.png", 512),
            ("icon_512x512@2x.png", 1024),
        ]

        for (name, px) in sizes {
            let rep = NSBitmapImageRep(
                bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px,
                bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
                isPlanar: false, colorSpaceName: .deviceRGB,
                bytesPerRow: 0, bitsPerPixel: 0)!
            rep.size = NSSize(width: px, height: px)

            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
            let ctx = NSGraphicsContext.current!.cgContext
            let r = CGRect(x: 0, y: 0, width: px, height: px)
            ctx.clear(r)

            // background
            let bg = NSColor(calibratedRed: 0, green: 0, blue: 0, alpha: 1)
            let corner = CGFloat(px) * 0.22
            let path = CGPath(roundedRect: r.insetBy(dx: CGFloat(px)*0.02, dy: CGFloat(px)*0.02), cornerWidth: corner, cornerHeight: corner, transform: nil)
            ctx.addPath(path)
            ctx.setFillColor(bg.cgColor)
            ctx.fillPath()

            ctx.saveGState()
            ctx.addPath(path)
            ctx.clip()

            // matrix columns
            let glyphs = Array("0123456789+-=×÷01")
            let cols = 14
            let colW = CGFloat(px) / CGFloat(cols)
            let fontSize = max(6, colW * 0.72)
            for c in 0..<cols {
                let x = CGFloat(c) * colW + colW * 0.15
                let rows = Int(CGFloat(px) / (fontSize * 1.2)) + 2
                for row in 0..<rows {
                    let idx = (row * 7 + c * 3) % glyphs.count
                    let ch = String(glyphs[idx])
                    let y = CGFloat(px) - CGFloat(row) * fontSize * 1.2 - fontSize
                    let head = row == (c % 5) + 2
                    let alpha: CGFloat = head ? 0.95 : max(0.08, 0.35 - CGFloat(row % 6) * 0.04)
                    let color = head ? NSColor.white : NSColor(calibratedRed: 0, green: 1, blue: 0.4, alpha: alpha)
                    let attrs: [NSAttributedString.Key: Any] = [
                        .font: NSFont.monospacedSystemFont(ofSize: fontSize, weight: head ? .bold : .regular),
                        .foregroundColor: color
                    ]
                    ch.draw(at: NSPoint(x: x, y: y), withAttributes: attrs)
                }
            }

            // center M
            let mSize = CGFloat(px) * 0.42
            let mAttrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.monospacedSystemFont(ofSize: mSize, weight: .heavy),
                .foregroundColor: NSColor(calibratedRed: 0, green: 1, blue: 0.4, alpha: 1)
            ]
            let m = "M" as NSString
            let mBox = m.size(withAttributes: mAttrs)
            let mRect = NSRect(x: (CGFloat(px)-mBox.width)/2, y: (CGFloat(px)-mBox.height)/2 - CGFloat(px)*0.03, width: mBox.width, height: mBox.height)
            // glow
            let shadow = NSShadow()
            shadow.shadowColor = NSColor(calibratedRed: 0, green: 1, blue: 0.4, alpha: 0.9)
            shadow.shadowBlurRadius = CGFloat(px) * 0.05
            shadow.shadowOffset = .zero
            var glowAttrs = mAttrs
            glowAttrs[.shadow] = shadow
            m.draw(in: mRect, withAttributes: glowAttrs)

            // name
            let nameSize = CGFloat(px) * 0.08
            let nameAttrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.monospacedSystemFont(ofSize: nameSize, weight: .bold),
                .foregroundColor: NSColor(calibratedRed: 0.75, green: 1, blue: 0.82, alpha: 0.95)
            ]
            let brand = "MATHESIS" as NSString
            let nBox = brand.size(withAttributes: nameAttrs)
            brand.draw(at: NSPoint(x: (CGFloat(px)-nBox.width)/2, y: CGFloat(px)*0.16), withAttributes: nameAttrs)

            ctx.restoreGState()

            // border
            ctx.addPath(path)
            ctx.setStrokeColor(NSColor(calibratedRed: 0, green: 1, blue: 0.4, alpha: 0.6).cgColor)
            ctx.setLineWidth(max(1, CGFloat(px) * 0.01))
            ctx.strokePath()

            NSGraphicsContext.restoreGraphicsState()

            let data = rep.representation(using: .png, properties: [:])!
            try data.write(to: iconset.appendingPathComponent(name))
        }

        // Package to icns
        let icns = assets.appendingPathComponent("AppIcon.icns")
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
        proc.arguments = ["-c", "icns", iconset.path, "-o", icns.path]
        try proc.run()
        proc.waitUntilExit()
        if proc.terminationStatus != 0 {
            fputs("iconutil failed\n", stderr)
            exit(1)
        }
        print("Wrote \(icns.path)")
    }
}
