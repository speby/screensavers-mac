import AppKit

/// A setup dialog: the original's controls, with Mac ones in their place.
class SetupSheet: NSObject {
    let window: NSWindow
    let settings: SettingsFile
    var finished: (Bool) -> Void = { _ in }

    init(title: String, _ settings: SettingsFile) {
        self.settings = settings
        window = NSWindow(contentRect: .zero, styleMask: [.titled, .closable], backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        window.title = title
        super.init()
    }

    /// The dialog for a saver, by module name. Blank Screen has none.
    static func make(_ module: String, _ s: SettingsFile) -> SetupSheet? {
        switch module {
        case "StarfieldSimulation": return SpaceSheet(title: "Starfield Simulation Setup", label: "Number of stars (10–200):", s)
        case "FlyingWindows": return SpaceSheet(title: "Flying Windows Setup", label: "Number of windows (10–200):", s)
        case "Mystify": return MystifySheet(s)
        case "Marquee": return MarqueeSheet(s)
        default: return nil
        }
    }

    /// Call at the end of init with everything above the buttons.
    func fill(_ rows: [NSView]) {
        let ok = NSButton(title: "OK", target: self, action: #selector(okPressed))
        ok.keyEquivalent = "\r"
        let cancel = NSButton(title: "Cancel", target: self, action: #selector(cancelPressed))
        cancel.keyEquivalent = "\u{1b}"
        let spacer = NSView()
        spacer.setContentHuggingPriority(.init(1), for: .horizontal)
        let buttons = row(spacer, cancel, ok)
        let all = NSStackView(views: rows + [buttons])
        all.orientation = .vertical
        all.alignment = .leading
        all.spacing = 14
        all.translatesAutoresizingMaskIntoConstraints = false
        let content = NSView()
        content.addSubview(all)
        NSLayoutConstraint.activate([
            all.topAnchor.constraint(equalTo: content.topAnchor, constant: 20), all.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -20),
            all.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 20), all.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -20),
        ] + (rows + [buttons]).map { $0.widthAnchor.constraint(equalTo: all.widthAnchor) })
        window.contentView = content
        window.setContentSize(content.fittingSize)
    }

    /// Writes the settings. Runs when OK is pressed.
    func save() {}

    @objc func okPressed() {
        window.makeFirstResponder(nil)   // finishes any typing
        save()
        do {
            try settings.write()
            close(true)
        } catch { NSAlert(error: error).runModal() }
    }

    @objc func cancelPressed() { close(false) }

    func close(_ saved: Bool) {
        window.orderOut(nil)
        finished(saved)
    }

    // MARK: Pieces

    func grid(_ rows: [[NSView]]) -> NSGridView {
        let g = NSGridView(views: rows)
        g.rowSpacing = 10; g.columnSpacing = 8
        g.column(at: 0).xPlacement = .trailing
        g.rowAlignment = .firstBaseline
        return g
    }
    func label(_ s: String) -> NSTextField { NSTextField(labelWithString: s) }
    func row(_ v: NSView...) -> NSStackView { NSStackView(views: v) }
    func check(_ title: String, _ on: Bool, _ action: Selector) -> NSButton {
        let b = NSButton(checkboxWithTitle: title, target: self, action: action)
        b.state = on ? .on : .off
        return b
    }
    func radio(_ title: String, _ on: Bool, _ action: Selector) -> NSButton {
        let b = NSButton(radioButtonWithTitle: title, target: self, action: action)
        b.state = on ? .on : .off
        return b
    }
    func slider(_ value: Int, _ range: ClosedRange<Int>, name: String, _ action: Selector? = nil) -> NSSlider {
        let s = NSSlider(value: Double(value), minValue: Double(range.lowerBound), maxValue: Double(range.upperBound), target: self, action: action)
        s.widthAnchor.constraint(greaterThanOrEqualToConstant: 200).isActive = true
        s.setAccessibilityLabel(name)
        return s
    }
}

/// A number box with arrows that can't leave its range.
final class NumberField: NSStackView {
    private let field = NSTextField(), stepper = NSStepper()
    private let range: ClosedRange<Int>
    var changed: () -> Void = {}

    init(_ value: Int, _ range: ClosedRange<Int>, name: String) {
        self.range = range
        super.init(frame: .zero)
        field.alignment = .right
        field.widthAnchor.constraint(equalToConstant: 48).isActive = true
        field.setAccessibilityLabel(name)
        field.target = self; field.action = #selector(typed)
        field.cell?.sendsActionOnEndEditing = true
        stepper.minValue = Double(range.lowerBound); stepper.maxValue = Double(range.upperBound)
        stepper.valueWraps = false
        stepper.setAccessibilityLabel(name)
        stepper.target = self; stepper.action = #selector(stepped)
        spacing = 4
        addArrangedSubview(field); addArrangedSubview(stepper)
        self.value = value
    }
    required init?(coder: NSCoder) { fatalError("not used") }

    var value: Int {
        get { stepper.integerValue }
        set { stepper.integerValue = min(range.upperBound, max(range.lowerBound, newValue)); field.integerValue = stepper.integerValue }
    }
    var isEnabled = true { didSet { field.isEnabled = isEnabled; stepper.isEnabled = isEnabled } }
    @objc private func typed() { value = Int(field.stringValue) ?? value; changed() }
    @objc private func stepped() { value = stepper.integerValue; changed() }
}

/// The original's colour lists: the 20 colours of the default palette.
final class PalettePopUp: NSPopUpButton {
    private static let names = ["Black", "Dark Red", "Dark Green", "Olive", "Navy", "Purple", "Teal", "Light Gray", "Pale Green", "Sky Blue",
                                "Cream", "Medium Gray", "Gray", "Red", "Green", "Yellow", "Blue", "Magenta", "Cyan", "White"]
    init(_ c: RGB, name: String) {
        super.init(frame: .zero, pullsDown: false)
        for (n, p) in zip(Self.names, RGB.palette) {
            addItem(withTitle: n)
            lastItem?.image = NSImage(size: NSSize(width: 24, height: 12), flipped: false) { r in
                NSColor(srgbRed: CGFloat(p.r) / 255, green: CGFloat(p.g) / 255, blue: CGFloat(p.b) / 255, alpha: 1).setFill()
                r.fill()
                NSColor.gray.setStroke()
                NSBezierPath(rect: r.insetBy(dx: 0.5, dy: 0.5)).stroke()
                return true
            }
        }
        setAccessibilityLabel(name)
        color = c
    }
    required init?(coder: NSCoder) { fatalError("not used") }

    var color: RGB {
        get { RGB.palette[max(0, indexOfSelectedItem)] }
        set { selectItem(at: RGB.palette.firstIndex(of: newValue) ?? 0) }
    }
}

final class SpaceSheet: SetupSheet {
    private var speed = NSSlider()
    private let density: NumberField

    init(title: String, label text: String, _ d: SettingsFile) {
        let s = SpaceSettings(d)
        density = NumberField(s.density, SpaceSettings.densityRange, name: "Density")
        super.init(title: title, d)
        speed = slider(s.warpSpeed, SpaceSettings.warpRange, name: "Warp speed")
        speed.numberOfTickMarks = 11
        speed.allowsTickMarkValuesOnly = true
        fill([grid([[label("Warp speed:"), row(label("Slow"), speed, label("Fast"))], [label(text), density]])])
    }

    override func save() {
        var s = SpaceSettings()
        s.warpSpeed = Int(speed.doubleValue.rounded()); s.density = density.value
        s.save(settings)
    }
}

final class MystifySheet: SetupSheet {
    private var s: MystifySettings
    private var current = 0
    private let shape = NSPopUpButton(), lines = NumberField(5, 1...MystifySettings.maxLines, name: "Lines")
    private var active = NSButton(), two = NSButton(), many = NSButton()
    private let first = PalettePopUp(.black, name: "First color"), second = PalettePopUp(.white, name: "Second color")

    init(_ d: SettingsFile) {
        s = MystifySettings(d)
        super.init(title: "Mystify Setup", d)
        shape.addItems(withTitles: ["Polygon 1", "Polygon 2"])
        shape.target = self; shape.action = #selector(pickShape)
        shape.setAccessibilityLabel("Shape")
        active = check("Active", true, #selector(edited))
        two = radio("Two colors", false, #selector(pickTwo))
        many = radio("Multiple random colors", true, #selector(pickMany))
        for p in [first, second] { p.target = self; p.action = #selector(edited) }
        lines.changed = { [weak self] in self?.edited() }
        fill([grid([[label("Shape:"), row(shape, active)], [label("Lines:"), lines],
                    [label("Colors to use:"), row(two, first, second)], [NSGridCell.emptyContentView, many]])])
        show()
    }

    private func show() {
        let p = s.shapes[current]
        active.state = p.active ? .on : .off
        lines.value = p.lines
        two.state = p.randomColors ? .off : .on
        many.state = p.randomColors ? .on : .off
        first.color = p.start; second.color = p.end
        for c in [two, many] { c.isEnabled = p.active }
        lines.isEnabled = p.active
        for c in [first, second] { c.isEnabled = p.active && !p.randomColors }
    }

    private func keep() {
        s.shapes[current] = .init(active: active.state == .on, randomColors: many.state == .on, lines: lines.value,
                                  start: first.color, end: second.color)
    }

    @objc private func edited() { keep(); show() }
    // The two buttons sit in different rows, so AppKit doesn't pair them up.
    @objc private func pickTwo() { many.state = .off; edited() }
    @objc private func pickMany() { two.state = .off; edited() }
    @objc private func pickShape() { window.makeFirstResponder(nil); keep(); current = shape.indexOfSelectedItem; show() }
    override func save() { keep(); s.save(settings) }
}

final class MarqueeSheet: SetupSheet, NSTextFieldDelegate {
    private let text = NSTextField(), font = NSPopUpButton(), example = MarqueeExample()
    private let size: NumberField, textColor: PalettePopUp, background: PalettePopUp
    private var speed = NSSlider(), centered = NSButton(), random = NSButton()
    private var bold = NSButton(), italic = NSButton(), underline = NSButton(), strikeout = NSButton()

    init(_ d: SettingsFile) {
        let s = MarqueeSettings(d)
        size = NumberField(s.font.points == 0 ? 12 : s.font.points, 6...300, name: "Size")
        textColor = PalettePopUp(s.textColor, name: "Text color")
        background = PalettePopUp(s.background, name: "Background color")
        super.init(title: "Marquee Setup", d)
        text.stringValue = s.text
        text.delegate = self
        text.setAccessibilityLabel("Text")
        text.widthAnchor.constraint(greaterThanOrEqualToConstant: 340).isActive = true
        text.cell?.isScrollable = true
        centered = radio("Centered", !s.random, #selector(edited))
        random = radio("Random", s.random, #selector(edited))
        speed = slider(s.speed, MarqueeSettings.speedRange, name: "Speed", #selector(edited))
        font.addItem(withTitle: MarqueeFont.system)
        font.menu?.addItem(.separator())
        font.addItems(withTitles: NSFontManager.shared.availableFontFamilies.filter { !$0.hasPrefix(".") && $0 != MarqueeFont.system })
        font.selectItem(withTitle: s.font.name)
        if font.selectedItem == nil { font.selectItem(at: 0) }
        font.setAccessibilityLabel("Font")
        for p in [font, textColor, background] { p.target = self; p.action = #selector(edited) }
        size.changed = { [weak self] in self?.edited() }
        bold = check("Bold", s.font.bold, #selector(edited)); italic = check("Italic", s.font.italic, #selector(edited))
        underline = check("Underline", s.font.underline, #selector(edited)); strikeout = check("Strikeout", s.font.strikeout, #selector(edited))
        fill([grid([[label("Text:"), text], [label("Position:"), row(centered, random)],
                    [label("Speed:"), row(label("Slow"), speed, label("Fast"))],
                    [label("Font:"), row(font, size)], [NSGridCell.emptyContentView, row(bold, italic, underline, strikeout)],
                    [label("Text color:"), textColor], [label("Background color:"), background]]), example])
        example.shown = current
    }

    private var current: MarqueeSettings {
        var s = MarqueeSettings()
        s.text = String(text.stringValue.prefix(MarqueeSettings.maxText))
        s.random = random.state == .on
        s.speed = Int(speed.doubleValue.rounded())
        s.textColor = textColor.color; s.background = background.color
        s.font = MarqueeFont(name: font.titleOfSelectedItem ?? MarqueeFont.system, points: size.value, bold: bold.state == .on,
                             italic: italic.state == .on, underline: underline.state == .on, strikeout: strikeout.state == .on)
        return s
    }

    @objc private func edited() { example.shown = current }
    func controlTextDidChange(_ n: Notification) { edited() }
    override func save() { current.save(settings) }
    override func close(_ saved: Bool) { example.stop(); super.close(saved) }
}

/// The dialog's "Text Example": the marquee itself, running in a small box.
final class MarqueeExample: NSView {
    private var timer: Timer?, engine: Engine?
    private var raster = Raster(w: 1, h: 1)

    override var intrinsicContentSize: NSSize { NSSize(width: NSView.noIntrinsicMetric, height: 64) }

    var shown = MarqueeSettings() {
        didSet { if shown != oldValue { reset() } }
    }

    private func reset() {
        raster = Raster(w: Int(bounds.width), h: Int(bounds.height))
        engine = MarqueeEngine(shown, w: raster.w, h: raster.h, seed: .random(in: 0 ... .max))
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        stop()
        guard window != nil else { return }
        let t = Timer(timeInterval: SaverView.tick, repeats: true) { [weak self] _ in
            guard let self else { return }
            if self.engine == nil || self.raster.w != max(1, Int(self.bounds.width)) { self.reset() }
            self.engine?.step(self.raster)
            self.needsDisplay = true
        }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    func stop() { timer?.invalidate(); timer = nil }

    override func draw(_ dirty: NSRect) {
        guard let c = NSGraphicsContext.current?.cgContext, let i = raster.image() else { return }
        c.interpolationQuality = .none
        c.draw(i, in: bounds)
    }
}
