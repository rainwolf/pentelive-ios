import UIKit

/// Decides when a name's effect plays: once each time the name comes into view. A redraw hands the
/// name to another label (or takes it away and brings it back at once) and is not coming into view,
/// so a running effect goes on where it was.
struct NameEffectGate {
    /// A name that is back within this many seconds never left: a table reload, not a scroll.
    static let redrawGap: TimeInterval = 0.3

    private struct Visit {
        var owner: ObjectIdentifier
        let start: TimeInterval
        var left: TimeInterval?
    }

    private var visits = [String: Visit]()

    /// `name` is on screen in `owner`. Returns when its effect started, or nil when nothing is to be drawn.
    mutating func appear(_ name: String, owner: ObjectIdentifier, duration: TimeInterval, reducedMotion: Bool,
                         now: TimeInterval) -> TimeInterval?
    {
        visits = visits.filter { visit in visit.value.left.map { now - $0 < Self.redrawGap } ?? true }
        var visit = visits[name] ?? Visit(owner: owner, start: reducedMotion ? -.infinity : now, left: nil)
        visit.owner = owner
        visit.left = nil
        visits[name] = visit
        return !reducedMotion && now - visit.start < duration ? visit.start : nil
    }

    /// Ignored when another label shows the name by now.
    mutating func leave(_ name: String, owner: ObjectIdentifier, now: TimeInterval) {
        if owns(name, owner: owner), visits[name]?.left == nil {
            visits[name]?.left = now
        }
    }

    func owns(_ name: String, owner: ObjectIdentifier) -> Bool {
        visits[name]?.owner == owner
    }

    /// The next `appear` plays again.
    mutating func forget(_ name: String) {
        visits[name] = nil
    }
}

/// The name effects of one screen. A table binds the label in cellForRow and passes on
/// willDisplay / didEndDisplaying; leaving and reopening the screen is noticed by itself.
@objc final class NameEffects: NSObject {
    fileprivate var gate = NameEffectGate()

    /// The switch in the settings, shown while the device reduces motion: play the effects anyway.
    @objc static let playAnywayKey = "nameEffectsAnyway"

    static func reducedMotion(device: Bool = UIAccessibility.isReduceMotionEnabled, defaults: UserDefaults = .standard) -> Bool {
        device && !defaults.bool(forKey: playAnywayKey)
    }

    @objc static func id(in fields: [String], at index: Int) -> Int {
        NameEffect.id(in: fields, at: index)
    }

    /// The label's text must start with `name`. `row` tells rows with the same player apart.
    @objc func bind(_ label: UILabel?, name: String?, row: String?, effect: Int, hasColor: Bool) {
        guard let label else { return }
        let bound = overlay(of: label)
        bound?.hide()
        guard let effect = NameEffect.shown(id: effect, hasColor: hasColor), let name, !name.isEmpty,
              label.text?.hasPrefix(name) == true
        else {
            bound?.removeFromSuperview()
            return
        }
        let overlay = bound ?? NameEffectOverlay(effects: self)
        overlay.effect = effect
        overlay.name = name
        overlay.key = "\(name)/\(row ?? "")"
        if bound == nil {
            label.addSubview(overlay)
        }
    }

    @objc func willDisplay(_ label: UILabel?) {
        overlay(of: label)?.show()
    }

    @objc func didEndDisplaying(_ label: UILabel?) {
        overlay(of: label)?.hide()
    }

    func replay(_ label: UILabel?) {
        guard let overlay = overlay(of: label) else { return }
        overlay.hide()
        gate.forget(overlay.key)
        overlay.show()
    }

    private func overlay(of label: UILabel?) -> NameEffectOverlay? {
        label?.subviews.lazy.compactMap { $0 as? NameEffectOverlay }.first
    }
}

/// Lies on the label and draws the effect while the name under it is clear. Empty when nothing plays.
final class NameEffectOverlay: UIView {
    /// Room for what is drawn outside the name's own box.
    private static let margin: CGFloat = 22

    fileprivate var effect = NameEffect.gleam
    fileprivate var name = ""
    fileprivate var key = ""

    private let effects: NameEffects
    private var displayed = false
    private var start: TimeInterval = 0
    private var link: CADisplayLink?

    // Set while the name is hidden.
    private var plain: NSAttributedString?
    private var cleared: NSAttributedString?
    private var clipped = false
    private var labelBounds = CGRect.null
    private var box = CGRect.zero

    var isPlaying: Bool { link != nil }

    fileprivate init(effects: NameEffects) {
        self.effects = effects
        super.init(frame: .zero)
        isOpaque = false
        backgroundColor = .clear
        isUserInteractionEnabled = false
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError() }

    fileprivate func show() {
        displayed = true
        play()
    }

    fileprivate func hide() {
        displayed = false
        leave()
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        window == nil ? leave() : play()
    }

    private func leave() {
        effects.gate.leave(key, owner: ObjectIdentifier(self), now: CACurrentMediaTime())
        stop()
    }

    private func play() {
        guard displayed, window != nil, link == nil,
              let start = effects.gate.appear(key, owner: ObjectIdentifier(self), duration: effect.duration(letters: name.count),
                                              reducedMotion: NameEffects.reducedMotion(), now: CACurrentMediaTime())
        else { return }
        self.start = start
        link = CADisplayLink(target: self, selector: #selector(tick))
        link?.add(to: .main, forMode: .common)
        // The label gets its frame in the layout pass that follows; place() needs it.
        setNeedsLayout()
    }

    private func stop() {
        link?.invalidate()
        link = nil
        guard let label = superview as? UILabel, let plain else { return }
        // Not when the label has been given a new text meanwhile.
        if label.attributedText == cleared {
            label.attributedText = plain
        }
        label.clipsToBounds = clipped
        self.plain = nil
        cleared = nil
        labelBounds = .null
        frame = .zero
        setNeedsDisplay()
    }

    @objc private func tick() {
        guard CACurrentMediaTime() - start < effect.duration(letters: name.count),
              effects.gate.owns(key, owner: ObjectIdentifier(self)), !NameEffects.reducedMotion()
        else {
            stop()
            return
        }
        place()
        setNeedsDisplay()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        place()
    }

    private func place() {
        guard link != nil, let label = superview as? UILabel, !label.bounds.isEmpty, label.bounds != labelBounds,
              let text = plain ?? label.attributedText
        else { return }
        guard let box = Self.nameBox(in: label, text: text, name: name) else {
            stop()
            return
        }
        labelBounds = label.bounds
        if plain == nil {
            let clear = NSMutableAttributedString(attributedString: text)
            clear.addAttribute(.foregroundColor, value: UIColor.clear, range: NSRange(location: 0, length: name.utf16.count))
            plain = text
            label.attributedText = clear
            cleared = label.attributedText
            clipped = label.clipsToBounds
            label.clipsToBounds = false
        }
        // Whole points for the view, the fraction inside it: a view between pixels is blurred.
        let origin = CGPoint(x: floor(box.minX), y: floor(box.minY))
        frame = CGRect(origin: origin, size: CGSize(width: ceil(box.width) + 1, height: ceil(box.height) + 1))
            .insetBy(dx: -Self.margin, dy: -Self.margin)
        self.box = CGRect(x: Self.margin + box.minX - origin.x, y: Self.margin + box.minY - origin.y,
                          width: box.width, height: box.height)
        setNeedsDisplay()
    }

    override func draw(_: CGRect) {
        guard let g = UIGraphicsGetCurrentContext() else { return }
        draw(in: g, at: CGFloat((CACurrentMediaTime() - start) * 1000))
    }

    func draw(in g: CGContext, at ms: CGFloat) {
        guard let plain, plain.length > 0, let font = plain.attribute(.font, at: 0, effectiveRange: nil) as? UIFont else { return }
        let color = plain.attribute(.foregroundColor, at: 0, effectiveRange: nil) as? UIColor ?? .label
        effect.draw(in: g, at: ms, name: name, font: font, color: color.resolvedColor(with: traitCollection), box: box,
                    dark: traitCollection.userInterfaceStyle == .dark)
    }

    /// Where the label draws the name, in the label's coordinates; nil when the text is cut or the name is not on one line.
    static func nameBox(in label: UILabel, text: NSAttributedString, name: String) -> CGRect? {
        guard let font = text.attribute(.font, at: 0, effectiveRange: nil) as? UIFont else { return nil }
        let full = NSMutableAttributedString(attributedString: text)
        let all = NSRange(location: 0, length: full.length)
        // Laid out from the left with word wrap; the label's own alignment and line break mode are applied below.
        full.addAttribute(.paragraphStyle, value: NSParagraphStyle(), range: all)
        // A label draws what has no font, such as the crown, in its default one; a text storage would take another.
        full.enumerateAttribute(.font, in: all) { value, range, _ in
            if value == nil { full.addAttribute(.font, value: UIFont.systemFont(ofSize: 17), range: range) }
        }
        let storage = NSTextStorage(attributedString: full)
        let manager = NSLayoutManager()
        // Half a point of slack: a label sized to its text must not count as cut.
        let container = NSTextContainer(size: CGSize(width: label.bounds.width + 0.5, height: .greatestFiniteMagnitude))
        container.lineFragmentPadding = 0
        container.maximumNumberOfLines = label.numberOfLines
        container.lineBreakMode = label.lineBreakMode
        manager.addTextContainer(container)
        storage.addLayoutManager(manager)
        manager.ensureLayout(for: container)

        var line = NSRange()
        manager.lineFragmentRect(forGlyphAt: 0, effectiveRange: &line)
        guard manager.truncatedGlyphRange(inLineFragmentForGlyphAt: 0).location == NSNotFound,
              line.length >= manager.glyphRange(forCharacterRange: NSRange(location: 0, length: name.utf16.count),
                                                actualCharacterRange: nil).length
        else { return nil }

        // What UILabel does: each line aligned by its own width, the text centred vertically with its top rounded
        // up to a pixel, the ascent rounded to the nearest one.
        let first = full.attributedSubstring(from: manager.characterRange(forGlyphRange: line, actualGlyphRange: nil))
        var ascent: CGFloat = 0
        first.enumerateAttribute(.font, in: NSRange(location: 0, length: first.length)) { value, _, _ in
            ascent = max(ascent, (value as? UIFont)?.ascender ?? 0)
        }
        let textBox = label.textRect(forBounds: CGRect(x: 0, y: 0, width: label.bounds.width, height: 10000),
                                     limitedToNumberOfLines: label.numberOfLines)
        // Lines that do not fit are left out by the label.
        guard label.numberOfLines == 1 || textBox.height <= label.bounds.height + 1 else { return nil }
        let free = label.bounds.width - first.size().width
        let x = label.textAlignment == .center ? free / 2 : label.textAlignment == .right ? free : textBox.minX
        let scale = label.traitCollection.displayScale
        let top = ceil((label.bounds.height - textBox.height) / 2 * scale - 0.01)
        // A hair less than the whole pixel, or draw(at:) may round up once more.
        let baseline = (top + (ascent * scale).rounded() - 0.01) / scale
        return CGRect(x: x, y: baseline - font.ascender,
                      width: (name as NSString).size(withAttributes: [.font: font]).width, height: font.lineHeight)
    }
}
