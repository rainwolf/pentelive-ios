import UIKit

/// The animated name effects, numbered as the server sends them (org.pente.gameServer.core.NameEffect).
enum NameEffect: Int, CaseIterable {
    case gleam = 1, comet, fiveInARow, stoneDrop, sparkle, wave

    /// Saved choice only, never sent as the effect to show.
    static let off = 7

    /// The effect to play for what the server sent, or nil. Only coloured names have one.
    static func shown(id: Int, hasColor: Bool) -> NameEffect? {
        hasColor ? NameEffect(rawValue: id) : nil
    }

    /// The effect in field `index` of a split text line; 0 when an older server left it out.
    static func id(in fields: [String], at index: Int) -> Int {
        guard fields.indices.contains(index) else { return 0 }
        return Int(fields[index].trimmingCharacters(in: .whitespacesAndNewlines)) ?? 0
    }

    /// Seconds.
    func duration(letters: Int) -> TimeInterval {
        switch self {
        case .gleam: return 1.2
        case .comet: return 2
        case .fiveInARow: return 1.48
        case .stoneDrop: return 0.42 + 0.07 * Double(letters)
        case .sparkle: return 1.41
        case .wave: return 1.9
        }
    }

    // MARK: Drawing

    /// One frame of the effect, `ms` milliseconds in, over a name whose text box is `box`.
    func draw(in g: CGContext, at ms: CGFloat, name: String, font: UIFont, color: UIColor, box: CGRect, dark: Bool) {
        let canvas = Canvas(g: g, t: ms, name: name, font: font, color: color, box: box, dark: dark)
        switch self {
        case .gleam:
            canvas.band([color, Self.mix(color, .white, 0.8), color], half: 0.24 * box.width, progress: ms / 1200)
        case .comet: canvas.comet()
        case .fiveInARow: canvas.fiveInARow()
        case .stoneDrop: canvas.stoneDrop()
        case .sparkle: canvas.sparkle()
        case .wave:
            let tints = [UIColor(red: 1, green: 47 / 255, blue: 160 / 255, alpha: 1),
                         UIColor(red: 1, green: 176 / 255, blue: 0, alpha: 1),
                         UIColor(red: 0, green: 200 / 255, blue: 180 / 255, alpha: 1)].map { Self.mix(color, $0, 0.65) }
            canvas.band([color] + tints + [color], half: 0.48 * box.width, progress: ms / 1900)
        }
    }

    fileprivate static func mix(_ a: UIColor, _ b: UIColor, _ f: CGFloat) -> UIColor {
        var r1: CGFloat = 0, g1: CGFloat = 0, b1: CGFloat = 0, r2: CGFloat = 0, g2: CGFloat = 0, b2: CGFloat = 0
        a.getRed(&r1, green: &g1, blue: &b1, alpha: nil)
        b.getRed(&r2, green: &g2, blue: &b2, alpha: nil)
        return UIColor(red: r1 + (r2 - r1) * f, green: g1 + (g2 - g1) * f, blue: b1 + (b2 - b1) * f, alpha: 1)
    }
}

private struct Canvas {
    let g: CGContext
    let t: CGFloat
    let name: String
    let font: UIFont
    let color: UIColor
    let box: CGRect
    let dark: Bool

    private var w: CGFloat { box.width }
    private var h: CGFloat { box.height }
    private static let everywhere: CGGradientDrawingOptions = [.drawsBeforeStartLocation, .drawsAfterEndLocation]

    /// Progress of a step that runs from `a` to `b` milliseconds.
    private func step(_ a: CGFloat, _ b: CGFloat) -> CGFloat { min(1, max(0, (t - a) / (b - a))) }
    private func ease(_ x: CGFloat) -> CGFloat { x * x * (3 - 2 * x) }

    /// Fixed per particle, so every frame agrees.
    private func random(_ i: Int, _ k: Int) -> CGFloat {
        let v = sin(Double(i * 127 + k * 311) + 0.5) * 43758.5453
        return CGFloat(v - floor(v))
    }

    private func gradient(_ colors: [UIColor]) -> CGGradient {
        CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors.map { $0.cgColor } as CFArray, locations: nil)!
    }

    private func saved(alpha: CGFloat = 1, _ body: () -> Void) {
        g.saveGState()
        g.setAlpha(alpha)
        body()
        g.restoreGState()
    }

    private func drawName() {
        (name as NSString).draw(at: box.origin, withAttributes: [.font: font, .foregroundColor: color])
    }

    /// The name, combined through `mode` with whatever `paint` draws.
    private func maskedName(_ mode: CGBlendMode, _ paint: () -> Void) {
        saved {
            g.clip(to: box.insetBy(dx: -2, dy: 0))
            g.beginTransparencyLayer(auxiliaryInfo: nil)
            drawName()
            g.setBlendMode(mode)
            paint()
            g.endTransparencyLayer()
        }
    }

    func band(_ colors: [UIColor], half: CGFloat, progress: CGFloat) {
        let cx = box.minX - 0.5 * w + 2 * w * ease(progress)
        maskedName(.sourceIn) {
            g.drawLinearGradient(gradient(colors), start: CGPoint(x: cx - half, y: box.minY),
                                 end: CGPoint(x: cx + half, y: box.minY + h * 0.3), options: Self.everywhere)
        }
    }

    func stoneDrop() {
        var before = ""
        for (n, letter) in name.enumerated() {
            let s = String(letter) as NSString
            let x = (before as NSString).size(withAttributes: [.font: font]).width
            let width = s.size(withAttributes: [.font: font]).width
            before.append(letter)
            let p = step(CGFloat(n) * 70, CGFloat(n) * 70 + 420)
            if p <= 0 { continue }
            var sx: CGFloat = 1, sy: CGFloat = 1, dy: CGFloat = 0, alpha: CGFloat = 1
            if p < 0.6 {
                let q = (p / 0.6) * (p / 0.6)
                sx = 1.7 - 0.7 * q
                sy = sx
                dy = -0.9 * font.pointSize * (1 - q)
                alpha = q
            } else if p < 0.75 {
                let q = (p - 0.6) / 0.15
                sx = 1 + 0.14 * q
                sy = 1 - 0.16 * q
            } else {
                let q = (p - 0.75) / 0.25
                sx = 1.14 - 0.14 * q
                sy = 0.84 + 0.16 * q
            }
            saved(alpha: alpha) {
                g.translateBy(x: box.minX + x + width / 2, y: box.midY + dy)
                g.scaleBy(x: sx, y: sy)
                s.draw(at: CGPoint(x: -width / 2, y: -h / 2), withAttributes: [.font: font, .foregroundColor: color])
            }
        }
    }

    func fiveInARow() {
        saved(alpha: ease(step(1000, 1350))) { drawName() }
        let line = step(740, 1028), lineAlpha = 1 - step(1028, 1220)
        if line > 0, lineAlpha > 0 {
            saved(alpha: lineAlpha) {
                color.setFill()
                UIBezierPath(roundedRect: CGRect(x: box.minX, y: box.midY - 1.5, width: w * line, height: 3), cornerRadius: 1.5).fill()
            }
        }
        let d = min(h * 0.62, w / 6)
        for n in 0 ..< 5 {
            let i = step(CGFloat(n) * 140, CGFloat(n) * 140 + 170), o = step(980 + CGFloat(n) * 30, 1360 + CGFloat(n) * 30)
            if i <= 0 || o >= 1 { continue }
            saved(alpha: i * (1 - o)) {
                let scale = (1.9 - 0.9 * i * i) * (1 + 0.5 * o)
                g.translateBy(x: box.minX + w * (CGFloat(n) + 0.5) / 5, y: box.midY)
                g.scaleBy(x: scale, y: scale)
                g.addEllipse(in: CGRect(x: -d / 2, y: -d / 2, width: d, height: d))
                g.clip()
                let light = CGPoint(x: -d * 0.15, y: -d * 0.2)
                g.drawRadialGradient(gradient([NameEffect.mix(color, .white, 0.65), color]), startCenter: light, startRadius: 0,
                                     endCenter: light, endRadius: d * 0.6, options: Self.everywhere)
            }
        }
    }

    func sparkle() {
        drawName()
        let places: [(CGFloat, CGFloat)] = [(0.06, 0.25), (0.3, 0.8), (0.52, 0.12), (0.73, 0.72), (0.95, 0.3)]
        let star: [(CGFloat, CGFloat)] = [(50, 0), (57, 43), (100, 50), (57, 57), (50, 100), (43, 57), (0, 50), (43, 43)]
        let starColor = dark ? UIColor.white : NameEffect.mix(color, UIColor(red: 1, green: 0.706, blue: 0, alpha: 1), 0.75)
        for (n, place) in places.enumerated() {
            let p = step(CGFloat(n) * 190, CGFloat(n) * 190 + 650)
            if p <= 0 || p >= 1 { continue }
            let size = h * (n % 2 == 1 ? 0.55 : 0.8), growing = p < 0.5, k = ease(growing ? p * 2 : 2 - p * 2)
            saved {
                g.translateBy(x: box.minX + w * place.0, y: box.minY + h * place.1)
                g.rotate(by: (growing ? -30 + 40 * k : 45 - 35 * k) * .pi / 180)
                g.scaleBy(x: k, y: k)
                let path = UIBezierPath()
                for (i, v) in star.enumerated() {
                    let point = CGPoint(x: (v.0 / 100 - 0.5) * size, y: (v.1 / 100 - 0.5) * size)
                    i == 0 ? path.move(to: point) : path.addLine(to: point)
                }
                path.close()
                starColor.setFill()
                path.fill()
            }
        }
    }

    func comet() {
        let k = h / 19, core = dark ? UIColor.white : color, flight: CGFloat = 1100
        func headX(_ p: CGFloat) -> CGFloat { -12 + (w + 12 + 14 * k) * p }
        func headY(_ p: CGFloat) -> CGFloat { h * (0.62 - 0.24 * p) }
        let p = min(1, t / flight), x = box.minX + headX(p), y = box.minY + headY(p)
        if p >= 1 {
            drawName()
        } else {
            maskedName(.destinationIn) {
                g.drawLinearGradient(gradient([.black, .clear]), start: CGPoint(x: x - 14 * k, y: 0),
                                     end: CGPoint(x: x, y: 0), options: Self.everywhere)
            }
        }
        for i in 0 ..< 200 {
            let born = CGFloat(i) / 200 * flight, age = t - born, life = 350 + random(i, 1) * 540
            if age < 0 || age >= life { continue }
            let q = born / flight, radius = (0.5 + random(i, 2) * 1.1) * sqrt(k)
            let px = box.minX + headX(q) - random(i, 3) * 6 - (0.012 + random(i, 4) * 0.03) * age
            let py = box.minY + headY(q) + (random(i, 5) - 0.5) * h * 0.55 + (random(i, 6) - 0.3) * 0.016 * age
            g.setFillColor((radius > 1.1 * sqrt(k) ? core : color).withAlphaComponent((1 - age / life) * 0.85).cgColor)
            g.fillEllipse(in: CGRect(x: px - radius, y: py - radius, width: 2 * radius, height: 2 * radius))
        }
        guard p < 1 else { return }
        let tail = 30 * k, clear = color.withAlphaComponent(0)
        saved(alpha: 0.7) {
            g.move(to: CGPoint(x: x - tail, y: y + 3 * k))
            g.addLine(to: CGPoint(x: x, y: y - 2.4 * k))
            g.addLine(to: CGPoint(x: x, y: y + 2.4 * k))
            g.clip()
            g.drawLinearGradient(gradient([clear, color]), start: CGPoint(x: x - tail, y: 0), end: CGPoint(x: x, y: 0), options: [])
        }
        let head = CGPoint(x: x, y: y)
        g.drawRadialGradient(gradient([color.withAlphaComponent(0.55), clear]), startCenter: head, startRadius: 0,
                             endCenter: head, endRadius: 8 * k, options: [])
        core.setFill()
        UIBezierPath(arcCenter: head, radius: 2.4 * k, startAngle: 0, endAngle: 7, clockwise: true).fill()
    }
}
