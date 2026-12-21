import AppKit

/// メニューバーのアイコン。ロゴ（Wi-Fi の扇を回る矢印が囲む）を単色にしたもの。
/// オン・オフが色で分かるようにする：オンは色つき、オフ（止めている）は色なし。
/// 色なしのときだけテンプレート画像にして、メニューバーの明暗に合わせる。
enum MenuBarIcon {
    enum Kind: CaseIterable {
        /// つながっている：輪と扇（緑）
        case connected
        /// つなぎ直し中：輪を濃く、扇を薄く（オレンジ）
        case rejoining
        /// つなげなかった：扇の代わりに「!」（赤）
        case failed
        /// 止めている：輪を薄く、扇の代わりに「‖」（色なし）
        case paused
    }

    static let size = NSSize(width: 18, height: 18)

    static func image(_ kind: Kind) -> NSImage {
        let image = NSImage(size: size, flipped: false) { _ in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            draw(kind, in: ctx)
            return true
        }
        image.isTemplate = (tint(kind) == nil)
        return image
    }

    /// 状態ごとの色。nil は色なし（メニューバーの文字と同じ色）。
    static func tint(_ kind: Kind) -> NSColor? {
        switch kind {
        case .connected: .systemGreen
        case .rejoining: .systemOrange
        case .failed: .systemRed
        case .paused: nil
        }
    }

    static func draw(_ kind: Kind, in ctx: CGContext) {
        let color = (tint(kind) ?? .black).cgColor
        ctx.setStrokeColor(color)
        ctx.setFillColor(color)
        ctx.setLineCap(.round)

        // 回る矢印（右上を空け、反時計回りに進む）
        ctx.saveGState()
        ctx.setAlpha(kind == .paused ? 0.4 : 1)
        ctx.beginTransparencyLayer(auxiliaryInfo: nil)
        let c = CGPoint(x: 9, y: 9)
        let r: CGFloat = 6.8
        let start: CGFloat = 75 * .pi / 180
        let end: CGFloat = 375 * .pi / 180
        ctx.setLineWidth(1.4)
        ctx.addArc(center: c, radius: r, startAngle: start, endAngle: end, clockwise: false)
        ctx.strokePath()
        let tip = CGPoint(x: c.x + r * cos(end), y: c.y + r * sin(end))
        let dir = CGVector(dx: -sin(end), dy: cos(end))
        let nrm = CGVector(dx: cos(end), dy: sin(end))
        let len: CGFloat = 3.0, half: CGFloat = 1.9
        ctx.move(to: CGPoint(x: tip.x + dir.dx * len * 0.6, y: tip.y + dir.dy * len * 0.6))
        ctx.addLine(to: CGPoint(x: tip.x - dir.dx * len * 0.4 + nrm.dx * half, y: tip.y - dir.dy * len * 0.4 + nrm.dy * half))
        ctx.addLine(to: CGPoint(x: tip.x - dir.dx * len * 0.4 - nrm.dx * half, y: tip.y - dir.dy * len * 0.4 - nrm.dy * half))
        ctx.closePath()
        ctx.fillPath()
        ctx.endTransparencyLayer()
        ctx.restoreGState()

        // 真ん中
        switch kind {
        case .connected, .rejoining:
            ctx.saveGState()
            ctx.setAlpha(kind == .rejoining ? 0.4 : 1)
            let w = CGPoint(x: 9, y: 6.8) // 点の下端〜扇の上端の真ん中を、輪の中心（y=9）に合わせる
            ctx.setLineWidth(1.5)
            for radius: CGFloat in [2.6, 4.6] {
                ctx.addArc(center: w, radius: radius, startAngle: 45 * .pi / 180, endAngle: 135 * .pi / 180, clockwise: false)
                ctx.strokePath()
            }
            ctx.fillEllipse(in: CGRect(x: w.x - 0.95, y: w.y - 0.95, width: 1.9, height: 1.9))
            ctx.restoreGState()
        case .failed:
            ctx.setLineWidth(1.7)
            ctx.move(to: CGPoint(x: 9, y: 11.6))
            ctx.addLine(to: CGPoint(x: 9, y: 8))
            ctx.strokePath()
            ctx.fillEllipse(in: CGRect(x: 8.05, y: 5.1, width: 1.9, height: 1.9))
        case .paused:
            ctx.setLineWidth(1.6)
            for x: CGFloat in [7.6, 10.4] {
                ctx.move(to: CGPoint(x: x, y: 6.6))
                ctx.addLine(to: CGPoint(x: x, y: 11.4))
                ctx.strokePath()
            }
        }
    }
}
