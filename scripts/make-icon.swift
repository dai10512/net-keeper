// 仮のロゴを描き、assets/ に PNG（1024）と AppIcon.icns を作る。
//   swift scripts/make-icon.swift
// 図柄：青緑の角丸の中に Wi-Fi の扇、まわりを「つなぎ直し」の回る矢印が囲む。
import AppKit
import Foundation

let root = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent().deletingLastPathComponent()
let assets = root.appendingPathComponent("assets")
try FileManager.default.createDirectory(at: assets, withIntermediateDirectories: true)

func draw(size: Int) -> Data {
    let s = CGFloat(size)
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8,
        samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
        bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let ctx = NSGraphicsContext.current!.cgContext
    ctx.scaleBy(x: s / 1024, y: s / 1024)

    // 角丸の土台（macOS のアイコンの枠：824×824、余白100）
    let base = CGRect(x: 100, y: 100, width: 824, height: 824)
    let rounded = CGPath(roundedRect: base, cornerWidth: 185, cornerHeight: 185, transform: nil)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -12), blur: 28, color: NSColor.black.withAlphaComponent(0.3).cgColor)
    ctx.addPath(rounded)
    ctx.setFillColor(NSColor.black.cgColor)
    ctx.fillPath()
    ctx.restoreGState()

    ctx.saveGState()
    ctx.addPath(rounded)
    ctx.clip()
    let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [
        NSColor(red: 0.12, green: 0.74, blue: 0.66, alpha: 1).cgColor, // 上：青緑
        NSColor(red: 0.08, green: 0.36, blue: 0.75, alpha: 1).cgColor, // 下：青
    ] as CFArray, locations: [0, 1])!
    ctx.drawLinearGradient(gradient, start: CGPoint(x: 512, y: 924), end: CGPoint(x: 512, y: 100), options: [])
    ctx.restoreGState()

    let white = NSColor.white.cgColor
    ctx.setLineCap(.round)

    // 回る矢印（右上を空け、先に矢じり）
    let c = CGPoint(x: 512, y: 512)
    let r: CGFloat = 320
    ctx.setAlpha(0.55)
    ctx.beginTransparencyLayer(auxiliaryInfo: nil) // 輪と矢じりの重なりを濃くしない
    ctx.setStrokeColor(white)
    ctx.setLineWidth(40)
    let start: CGFloat = 70 * .pi / 180
    let end: CGFloat = 375 * .pi / 180 // = 15°
    ctx.addArc(center: c, radius: r, startAngle: start, endAngle: end, clockwise: false)
    ctx.strokePath()
    // 矢じり（反時計回りに進む向き）
    let tip = CGPoint(x: c.x + r * cos(end), y: c.y + r * sin(end))
    let dir = CGVector(dx: -sin(end), dy: cos(end))      // 進む向き
    let nrm = CGVector(dx: cos(end), dy: sin(end))       // 外向き
    let len: CGFloat = 90, half: CGFloat = 62
    ctx.setFillColor(white)
    ctx.move(to: CGPoint(x: tip.x + dir.dx * len * 0.6, y: tip.y + dir.dy * len * 0.6))
    ctx.addLine(to: CGPoint(x: tip.x - dir.dx * len * 0.4 + nrm.dx * half, y: tip.y - dir.dy * len * 0.4 + nrm.dy * half))
    ctx.addLine(to: CGPoint(x: tip.x - dir.dx * len * 0.4 - nrm.dx * half, y: tip.y - dir.dy * len * 0.4 - nrm.dy * half))
    ctx.closePath()
    ctx.fillPath()
    ctx.endTransparencyLayer()
    ctx.setAlpha(1)

    // Wi-Fi の扇
    let w = CGPoint(x: 512, y: 380)
    ctx.setStrokeColor(white)
    ctx.setLineWidth(54)
    for radius: CGFloat in [115, 205, 295] {
        ctx.addArc(center: w, radius: radius, startAngle: 45 * .pi / 180, endAngle: 135 * .pi / 180, clockwise: false)
        ctx.strokePath()
    }
    ctx.setFillColor(white)
    ctx.fillEllipse(in: CGRect(x: w.x - 42, y: w.y - 42, width: 84, height: 84))

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

try draw(size: 1024).write(to: assets.appendingPathComponent("icon-1024.png"))

// .iconset → .icns
let iconset = FileManager.default.temporaryDirectory.appendingPathComponent("AppIcon-\(UUID().uuidString).iconset")
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
for base in [16, 32, 128, 256, 512] {
    try draw(size: base).write(to: iconset.appendingPathComponent("icon_\(base)x\(base).png"))
    try draw(size: base * 2).write(to: iconset.appendingPathComponent("icon_\(base)x\(base)@2x.png"))
}
let p = Process()
p.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
p.arguments = ["-c", "icns", iconset.path, "-o", assets.appendingPathComponent("AppIcon.icns").path]
try p.run()
p.waitUntilExit()
try? FileManager.default.removeItem(at: iconset)
print(p.terminationStatus == 0 ? "作成: assets/icon-1024.png・assets/AppIcon.icns" : "iconutil が失敗しました")
exit(p.terminationStatus)
