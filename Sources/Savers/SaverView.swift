import ScreenSaver

/// The part every saver shares: runs an engine at Windows 3.1's speed and shows its picture with square pixels.
open class SaverView: ScreenSaverView {
    /// Windows 3.1 timers couldn't run faster than the PC's clock tick, so every saver moved 18.2 times a second.
    static let tick = 1 / 18.2065

    private var raster: Raster?, engine: Engine?
    private let picture = CALayer()

    private let module = Bundle(for: SaverView.self).bundleIdentifier?.components(separatedBy: ".").last ?? ""
    /// Read afresh each time the saver starts.
    var settings: SettingsFile { SettingsFile(module: module) }

    /// What each saver fills in.
    func makeEngine(w: Int, h: Int, seed: UInt32) -> Engine { BlankEngine() }

    public override init?(frame: NSRect, isPreview: Bool) {
        super.init(frame: frame, isPreview: isPreview)
        setUp()
    }

    public required init?(coder: NSCoder) {
        super.init(coder: coder)
        setUp()
    }

    private func setUp() {
        animationTimeInterval = Self.tick
        wantsLayer = true
        layer?.backgroundColor = .black
        layer?.masksToBounds = true
        picture.magnificationFilter = .nearest
        picture.minificationFilter = .linear
        picture.actions = ["contents": NSNull(), "bounds": NSNull(), "position": NSNull()]
        layer?.addSublayer(picture)
        DistributedNotificationCenter.default().addObserver(self, selector: #selector(restart), name: SettingsFile.changed, object: module,
                                                            suspensionBehavior: .deliverImmediately)
        // macOS can keep old savers running in the background without telling them to stop, except this way.
        DistributedNotificationCenter.default().addObserver(self, selector: #selector(screenSaverEnded),
                                                            name: Notification.Name("com.apple.screensaver.willstop"), object: nil)
    }

    deinit {
        DistributedNotificationCenter.default().removeObserver(self)
    }

    // MARK: Animation

    /// How many screen pixels one saver pixel covers, so that the screen is about 480 lines high.
    static func scale(pixelHeight: CGFloat) -> Int { max(1, Int((pixelHeight / 480).rounded())) }

    private func prepare() {
        let backing = window?.backingScaleFactor ?? NSScreen.main?.backingScaleFactor ?? 2
        let wide = bounds.width * backing, high = bounds.height * backing
        guard wide >= 1, high >= 1 else { return }
        // The little preview in System Settings shows the whole screen, shrunk.
        let size: CGFloat = high < 360 ? high / 360 : CGFloat(Self.scale(pixelHeight: high))
        let w = Int((wide / size).rounded(.up)), h = Int((high / size).rounded(.up))
        if raster?.w != w || raster?.h != h || engine == nil {
            raster = Raster(w: w, h: h)
            engine = makeEngine(w: w, h: h, seed: .random(in: 0 ... .max))
        }
        let shown = CGSize(width: CGFloat(w) * size / backing, height: CGFloat(h) * size / backing)
        picture.frame = CGRect(x: 0, y: bounds.height - shown.height, width: shown.width, height: shown.height)
    }

    /// When macOS swaps one saver for another, or reloads one after its settings change, it tells the old view to start
    /// and never the new one, which would stay black. It doesn't stop the old one either. So the view sees to both.
    public override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        NSObject.cancelPreviousPerformRequests(withTarget: self, selector: #selector(startIfForgotten), object: nil)
        if window == nil {
            if isAnimating { stopAnimation() }
        } else if !isPreview {
            perform(#selector(startIfForgotten), with: nil, afterDelay: 1, inModes: [.common])
        }
    }

    @objc private func startIfForgotten() {
        if window != nil, !isAnimating { startAnimation() }
    }

    public override func startAnimation() {
        guard !isAnimating else { return }
        super.startAnimation()
        restart()
    }

    public override func stopAnimation() {
        NSObject.cancelPreviousPerformRequests(withTarget: self, selector: #selector(startIfForgotten), object: nil)
        super.stopAnimation()
        engine = nil
        raster = nil
    }

    public override func animateOneFrame() {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        prepare()
        if let engine, let raster {
            engine.step(raster)
            picture.contents = raster.image()
        }
        CATransaction.commit()
    }

    @objc private func restart() { engine = nil }

    @objc private func screenSaverEnded() {
        if !isPreview, isAnimating { stopAnimation() }
    }

    // MARK: Settings

    public override var hasConfigureSheet: Bool { true }

    /// Opens the setup app (SetupApp.swift says why). macOS still wants a sheet, so it gets an empty one that closes at once.
    public override var configureSheet: NSWindow? {
        if let app = Bundle(for: SaverView.self).url(forResource: "Setup", withExtension: "app") {
            let how = NSWorkspace.OpenConfiguration()
            how.activates = true
            how.addsToRecentItems = false
            NSWorkspace.shared.openApplication(at: app, configuration: how) { _, error in
                if let error { NSLog("Couldn't open %@: %@", app.path, "\(error)") }
            }
        }
        let empty = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 1, height: 1), styleMask: [.titled], backing: .buffered, defer: true)
        empty.isReleasedWhenClosed = false
        DispatchQueue.main.async {
            empty.sheetParent?.endSheet(empty)
            empty.orderOut(nil)
        }
        return empty
    }
}

public final class BlankScreenView: SaverView {
    public override var hasConfigureSheet: Bool { false }
}

public final class StarfieldView: SaverView {
    override func makeEngine(w: Int, h: Int, seed: UInt32) -> Engine { StarsEngine(SpaceSettings(settings), w: w, h: h, seed: seed) }
}

public final class FlyingWindowsView: SaverView {
    override func makeEngine(w: Int, h: Int, seed: UInt32) -> Engine { FlyingWindowsEngine(SpaceSettings(settings), w: w, h: h, seed: seed) }
}

public final class MystifyView: SaverView {
    override func makeEngine(w: Int, h: Int, seed: UInt32) -> Engine { MystifyEngine(MystifySettings(settings), w: w, h: h, seed: seed) }
}

public final class MarqueeView: SaverView {
    override func makeEngine(w: Int, h: Int, seed: UInt32) -> Engine { MarqueeEngine(MarqueeSettings(settings), w: w, h: h, seed: seed) }
}
