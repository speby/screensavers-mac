import AppKit
import CryptoKit
import XCTest
@testable import Savers

private let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

/// Runs the original C code with the same random seed and checks that every tenth screen is the same, pixel for pixel.
final class OriginalTests: XCTestCase {
    private func compare(_ name: String, seed: UInt32, mode: String = "0", _ engine: Engine) throws {
        let source = root.deletingLastPathComponent().appendingPathComponent("source/win31/win31/core/shell/scrnsave")
        try XCTSkipUnless(FileManager.default.fileExists(atPath: source.path), "the Windows 3.1 source isn't here")
        let work = FileManager.default.temporaryDirectory.appendingPathComponent("win31-oracle-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: work) }
        let frames = 2000
        let p = Process(), out = Pipe()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        p.arguments = ["python3", root.path + "/Tests/oracle.py", source.path, work.path, name, "\(seed)", "\(frames)", mode]
        p.standardOutput = out
        try p.run()
        let text = String(decoding: out.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        p.waitUntilExit()
        XCTAssertEqual(p.terminationStatus, 0)
        let expected = text.split(separator: "\n").map(String.init)
        XCTAssertEqual(expected.count, frames / 10)
        XCTAssertGreaterThan(Set(expected).count, 20, "the original should be moving")
        let screen = Raster(w: 640, h: 480)
        for i in 1...frames {
            engine.step(screen)
            guard i % 10 == 0, i / 10 <= expected.count else { continue }
            let hash = screen.px.withUnsafeBytes { SHA256.hash(data: $0) }.prefix(8).map { String(format: "%02x", $0) }.joined()
            if hash != expected[i / 10 - 1] { return XCTFail("\(name), seed \(seed): frame \(i) differs") }
        }
    }

    func testStarfield() throws {
        for seed: UInt32 in [1, 987654321] { try compare("stars", seed: seed, StarsEngine(SpaceSettings(), w: 640, h: 480, seed: seed)) }
    }
    func testFlyingWindows() throws {
        for seed: UInt32 in [1, 987654321] { try compare("flywin", seed: seed, FlyingWindowsEngine(SpaceSettings(), w: 640, h: 480, seed: seed, logo: nil)) }
    }
    func testMystify() throws {
        for seed: UInt32 in [1, 987654321] { try compare("mystify", seed: seed, MystifyEngine(MystifySettings(), w: 640, h: 480, seed: seed)) }
    }
    func testMarquee() throws {
        for random in [false, true] {
            var s = MarqueeSettings()
            s.random = random
            let block = Mask(w: 88, h: 16, bits: [Bool](repeating: true, count: 88 * 16))
            try compare("marquee", seed: 7, mode: random ? "1" : "0", MarqueeEngine(s, w: 640, h: 480, seed: 7, text: block))
        }
    }
}

final class SaverTests: XCTestCase {
    private func store() -> SettingsFile {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("win31-savers-test-\(UUID().uuidString)")
        addTeardownBlock { try? FileManager.default.removeItem(at: folder) }
        return SettingsFile(folder.appendingPathComponent("Test.plist"))
    }

    func testSystemFont() throws {
        let font = root.appendingPathComponent("Resources/VGASYS.FNT")
        try XCTSkipUnless(FileManager.default.fileExists(atPath: font.path), "VGASYS.FNT isn't here; build.sh copies it from the Windows 3.1 source")
        let system = try XCTUnwrap(BitmapFont(Data(contentsOf: font)), "the System font should load")
        XCTAssertEqual(system.height, 16)
        BitmapFont.url = font
        XCTAssertEqual(MarqueeFont().render("Windows 3.1").h, 16)
        XCTAssertEqual(MarqueeFont(points: 36).render("Windows 3.1").h, 48)
    }

    func testFonts() throws {
        BitmapFont.url = root.appendingPathComponent("Resources/VGASYS.FNT")
        XCTAssertNotNil(LogoFont.shared, "macOS should have Wingdings")
        for size in 0...300 { XCTAssertTrue(size < 8 || LogoFont.shared!.glyph(size).mask.bits.contains(true)) }
        for name in ["System", "Times New Roman", "No Such Font"] {
            var f = MarqueeFont(name: name, points: 24)
            f.bold = true; f.italic = true; f.underline = true; f.strikeout = true
            XCTAssertTrue(f.render("Ünïcode ✓ text").bits.contains(true))
            _ = f.render("")
        }
    }

    func testSettingsRoundTripAndLimits() {
        let d = store()
        XCTAssertEqual(SpaceSettings(d), SpaceSettings())
        XCTAssertEqual(MystifySettings(d), MystifySettings())
        XCTAssertEqual(MarqueeSettings(d), MarqueeSettings())
        var m = MystifySettings()
        m.shapes[1] = .init(active: false, randomColors: false, lines: 15, start: RGB(255, 0, 0), end: RGB(0, 0, 255))
        m.save(d)
        XCTAssertNoThrow(try d.write())
        XCTAssertEqual(MystifySettings(SettingsFile(d.url)), m)
        var q = MarqueeSettings()
        q.text = "Hello"; q.random = true; q.speed = 30; q.background = RGB(0, 0, 128)
        q.font = MarqueeFont(name: "Arial", points: 72, bold: true, italic: true, underline: true, strikeout: true)
        q.save(d)
        XCTAssertNoThrow(try d.write())
        XCTAssertEqual(MarqueeSettings(SettingsFile(d.url)), q)
        d.set(9999, forKey: "Density"); d.set(-5, forKey: "WarpSpeed")
        XCTAssertEqual(SpaceSettings(d).density, 200)
        XCTAssertEqual(SpaceSettings(d).warpSpeed, 0)
    }

    func testOKSavesAndCancelDoesNot() {
        let d = store()
        SpaceSettings().save(d)
        for ok in [false, true] {
            let sheet = SpaceSheet(title: "Test", label: "Number:", d)
            var result: Bool?
            sheet.finished = { result = $0 }
            find(NSSlider.self, in: sheet.window.contentView!)[0].integerValue = 9
            find(NumberField.self, in: sheet.window.contentView!)[0].value = 120
            find(NSButton.self, in: sheet.window.contentView!).first { $0.title == (ok ? "OK" : "Cancel") }!.performClick(nil)
            XCTAssertEqual(result, ok)
            // Read back from the file, as the saver does.
            XCTAssertEqual(SpaceSettings(SettingsFile(d.url)).warpSpeed, ok ? 9 : 5)
            XCTAssertEqual(SpaceSettings(SettingsFile(d.url)).density, ok ? 120 : 25)
        }
    }

    func testMystifySheetKeepsEachShape() {
        let d = store(), sheet = MystifySheet(d), all = sheet.window.contentView!
        find(NSButton.self, in: all).first { $0.title == "Two colors" }!.performClick(nil)
        let shape = find(NSPopUpButton.self, in: all).first { $0.itemTitles == ["Polygon 1", "Polygon 2"] }!
        shape.selectItem(at: 1)
        shape.sendAction(shape.action, to: shape.target)
        find(NSButton.self, in: all).first { $0.title == "Active" }!.performClick(nil)
        find(NSButton.self, in: all).first { $0.title == "OK" }!.performClick(nil)
        let s = MystifySettings(d)
        XCTAssertEqual(s.shapes.map(\.active), [true, false])
        XCTAssertEqual(s.shapes.map(\.randomColors), [false, true])
    }

    /// Extreme settings on odd screens: nothing should crash or draw out of bounds.
    func testExtremes() {
        for (w, h) in [(1, 1), (3, 200), (1147, 480), (480, 853)] {
            let screen = Raster(w: w, h: h)
            var space = SpaceSettings(), shapes = MystifySettings(), text = MarqueeSettings()
            space.warpSpeed = 10; space.density = 200
            shapes.shapes[0].lines = 1; shapes.shapes[1].lines = 15; shapes.shapes[1].randomColors = false
            text.speed = 30; text.random = true; text.font.points = 300
            for e: Engine in [StarsEngine(space, w: w, h: h, seed: 5), FlyingWindowsEngine(space, w: w, h: h, seed: 5),
                              MystifyEngine(shapes, w: w, h: h, seed: 5), MarqueeEngine(text, w: w, h: h, seed: 5)] {
                for _ in 0..<300 { e.step(screen) }
            }
        }
    }

    private func find<T: NSView>(_ t: T.Type, in v: NSView) -> [T] { v.subviews.flatMap { ($0 as? T).map { [$0] } ?? [] + find(t, in: $0) } }

    // macOS doesn't always start a new view or stop an old one.
    @MainActor func testStartsItselfAndStopsWhenRemoved() throws {
        let frame = NSRect(x: 0, y: 0, width: 640, height: 480)
        let window = NSWindow(contentRect: frame, styleMask: .borderless, backing: .buffered, defer: true)
        let view = try XCTUnwrap(FlyingWindowsView(frame: frame, isPreview: false))
        window.contentView?.addSubview(view)
        XCTAssertFalse(view.isAnimating)
        RunLoop.main.run(until: Date() + 1.3)
        XCTAssertTrue(view.isAnimating)
        view.removeFromSuperview()
        XCTAssertFalse(view.isAnimating)
    }

    @MainActor func testStaysStoppedWhenTold() throws {
        let frame = NSRect(x: 0, y: 0, width: 640, height: 480)
        let window = NSWindow(contentRect: frame, styleMask: .borderless, backing: .buffered, defer: true)
        let view = try XCTUnwrap(FlyingWindowsView(frame: frame, isPreview: false))
        window.contentView?.addSubview(view)
        view.startAnimation()
        view.stopAnimation()
        RunLoop.main.run(until: Date() + 1.3)
        XCTAssertFalse(view.isAnimating)
    }

    func testDamagedFileMeansDefaults() throws {
        let d = store()
        try d.write()
        try Data("not a plist".utf8).write(to: d.url)
        XCTAssertEqual(SpaceSettings(SettingsFile(d.url)), SpaceSettings())
    }

    func testEverySaverButBlankHasADialog() {
        for m in ["StarfieldSimulation", "FlyingWindows", "Mystify", "Marquee"] { XCTAssertNotNil(SetupSheet.make(m, store()), m) }
        XCTAssertNil(SetupSheet.make("BlankScreen", store()))
    }
}
