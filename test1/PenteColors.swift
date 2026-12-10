import UIKit

/// Dark-mode-aware colours (visual-ideas.md section 2.1): V1 row highlights,
/// V12 readable donor name colours, V4 brand tint.
@objc final class PenteColors: NSObject {
    /// V4 brand tint (visual-ideas.md 2.1 brand.green).
    @objc static let brandGreen = UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0x81 / 255.0, green: 0xC7 / 255.0, blue: 0x84 / 255.0, alpha: 1)
            : UIColor(red: 0x2E / 255.0, green: 0x7D / 255.0, blue: 0x32 / 255.0, alpha: 1)
    }

    /// Unread message and KotH rows: the old mint in light mode, dark green in dark mode.
    @objc static let rowHighlight = UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0x1F / 255.0, green: 0x3A / 255.0, blue: 0x28 / 255.0, alpha: 1)
            : UIColor(red: 222.0 / 256, green: 236.0 / 256, blue: 222.0 / 256, alpha: 1)
    }

    /// Accept-style action text: the old dark green on light, brand light green on dark
    /// (about 10:1 on black; the old colour was 1.5:1).
    @objc static let acceptGreen = UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0x81 / 255.0, green: 0xC7 / 255.0, blue: 0x84 / 255.0, alpha: 1)
            : UIColor(red: 0, green: 0.259, blue: 0.145, alpha: 1)
    }

    /// Decline-style action text: the old firebrick on light, a light red on dark
    /// (about 8:1 on black; the old colour was 3.1:1).
    @objc static let declineRed = UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 1, green: 0x6B / 255.0, blue: 0x6B / 255.0, alpha: 1)
            : UIColor(red: 0.698, green: 0.133, blue: 0.133, alpha: 1)
    }

    /// Plain blue button text: pure blue on light, a lighter blue on dark
    /// (pure blue on black is 2.4:1; this is about 7:1).
    @objc static let actionBlue = UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0x5C / 255.0, green: 0x9D / 255.0, blue: 0xFF / 255.0, alpha: 1)
            : UIColor.blue
    }

    /// Beginner invitation rows: the old pale lime in light mode, dark olive in dark mode.
    @objc static let beginnerHighlight = UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0x2E / 255.0, green: 0x3A / 255.0, blue: 0x1F / 255.0, alpha: 1)
            : UIColor(red: 242.0 / 256, green: 249.0 / 256, blue: 222.0 / 256, alpha: 1)
    }

    /// A donor/subscriber name colour made readable on the current background:
    /// same hue, brightness moved until contrast is at least 4.5:1 (WCAG AA).
    /// The paid colour is kept, never replaced.
    @objc static func readableNameColor(_ color: UIColor) -> UIColor {
        UIColor { traits in
            adjusted(color, against: traits.userInterfaceStyle == .dark ? .black : .white)
        }
    }

    static func adjusted(_ color: UIColor, against background: UIColor, minimum: CGFloat = 4.5) -> UIColor {
        if contrastRatio(color, background) >= minimum { return color }
        var hue: CGFloat = 0, saturation: CGFloat = 0, brightness: CGFloat = 0, alpha: CGFloat = 0
        guard color.getHue(&hue, saturation: &saturation, brightness: &brightness, alpha: &alpha) else { return color }
        let towardLight = relativeLuminance(background) < 0.5
        var candidate = color
        for step in 1 ... 20 {
            let t = CGFloat(step) / 20
            let newBrightness = towardLight ? brightness + (1 - brightness) * t : brightness * (1 - t)
            let newSaturation = towardLight ? saturation * (1 - 0.6 * t) : saturation
            candidate = UIColor(hue: hue, saturation: newSaturation, brightness: newBrightness, alpha: alpha)
            if contrastRatio(candidate, background) >= minimum { return candidate }
        }
        return candidate
    }

    static func relativeLuminance(_ color: UIColor) -> CGFloat {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        guard color.getRed(&r, green: &g, blue: &b, alpha: &a) else { return 0 }
        func channel(_ value: CGFloat) -> CGFloat {
            let c = min(max(value, 0), 1)
            return c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * channel(r) + 0.7152 * channel(g) + 0.0722 * channel(b)
    }

    static func contrastRatio(_ first: UIColor, _ second: UIColor) -> CGFloat {
        let l1 = relativeLuminance(first), l2 = relativeLuminance(second)
        return (max(l1, l2) + 0.05) / (min(l1, l2) + 0.05)
    }
}
