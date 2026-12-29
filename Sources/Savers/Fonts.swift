import AppKit

private extension Data {
    func u8(_ i: Int) -> Int { i < count ? Int(self[startIndex + i]) : 0 }
    func u16(_ i: Int) -> Int { u8(i) | u8(i + 1) << 8 }
}

/// Draws without smoothing, as Windows 3.1 did.
private func rasterize(w: Int, h: Int, _ body: (CGContext) -> Void) -> Mask {
    let w = max(1, w), h = max(1, h)
    var gray = [UInt8](repeating: 0, count: w * h)
    gray.withUnsafeMutableBytes { p in
        guard let c = CGContext(data: p.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w,
                                space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return }
        c.setShouldAntialias(false)
        c.setAllowsAntialiasing(false)
        c.setFillColor(gray: 1, alpha: 1)
        body(c)
    }
    return Mask(w: w, h: h, bits: gray.map { $0 > 127 })
}

/// The Windows logo in Wingdings, at the sizes CreateT2Font makes: even heights from 2 to 254.
final class LogoFont {
    struct Glyph { var mask: Mask, advance: Int, ascent: Int }
    static let shared = LogoFont()

    private let base: CTFont, id: CGGlyph
    private var cache: [Int: Glyph] = [:]

    private init?() {
        base = CTFontCreateWithName("Wingdings" as CFString, 1000, nil)
        var c: [UniChar] = [0xF0FF], g: [CGGlyph] = [0]
        guard CTFontCopyFamilyName(base) as String == "Wingdings", CTFontGetGlyphsForCharacters(base, &c, &g, 1) else { return nil }
        id = g[0]
    }

    func glyph(_ size: Int) -> Glyph {
        let height = max(1, min(255, max(1, size)) / 2) * 2
        if let g = cache[height] { return g }
        // A positive lfHeight is the whole line, ascent and descent, not the em size.
        let font = CTFontCreateCopyWithAttributes(base, CGFloat(height) * 1000 / (CTFontGetAscent(base) + CTFontGetDescent(base)), nil, nil)
        let advance = Int(CTFontGetAdvancesForGlyphs(font, .horizontal, [id], nil, 1).rounded())
        let ascent = Int(CTFontGetAscent(font).rounded(.up))
        let mask = rasterize(w: advance + 1, h: height + 1) { c in
            CTFontDrawGlyphs(font, [id], [CGPoint(x: 0, y: CGFloat(height + 1 - ascent))], 1, c)
        }
        let g = Glyph(mask: mask, advance: advance, ascent: ascent)
        cache[height] = g
        return g
    }
}

/// The font chosen for the marquee.
struct MarqueeFont: Equatable {
    static let system = "System"
    var name = MarqueeFont.system, points = 0
    var bold = false, italic = false, underline = false, strikeout = false

    /// GetHeightFromPointSize, on a 96 dpi screen.
    private var pixels: Int { points == 0 ? 16 : max(1, (points * 96 + 36) / 72) }

    func render(_ text: String) -> Mask {
        var m: Mask, baseline: Int
        if name == Self.system, let f = BitmapFont.system {
            (m, baseline) = f.render(text, scale: max(1, min(8, pixels / f.height)), bold: bold, italic: italic)
        } else {
            var traits: NSFontTraitMask = []
            if bold { traits.insert(.boldFontMask) }
            if italic { traits.insert(.italicFontMask) }
            let size = CGFloat(pixels)
            let font = NSFontManager.shared.font(withFamily: name, traits: traits, weight: bold ? 9 : 5, size: size)
                ?? NSFont(name: name, size: size) ?? NSFont.systemFont(ofSize: size)
            let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [
                .font: font, NSAttributedString.Key(kCTForegroundColorFromContextAttributeName as String): true]))
            var up: CGFloat = 0, down: CGFloat = 0
            let width = CTLineGetTypographicBounds(line, &up, &down, nil)
            baseline = Int(up.rounded(.up))
            let h = baseline + Int(down.rounded(.up))
            m = rasterize(w: Int(width.rounded(.up)) + (italic ? pixels / 3 : 0), h: h) { c in
                c.textPosition = CGPoint(x: 0, y: h - baseline)
                CTLineDraw(line, c)
            }
        }
        let thick = max(1, pixels / 16)
        func rule(_ y: Int) {
            for row in max(0, y)..<max(max(0, y), min(m.h, y + thick)) { for x in 0..<m.w { m.bits[row * m.w + x] = true } }
        }
        if underline { rule(min(baseline + thick, m.h - thick)) }
        if strikeout { rule(baseline - pixels / 4 - thick) }
        return m
    }
}

/// A Windows 2.0 .FNT file, which Windows 3.1 still used: the System font from the original source.
final class BitmapFont {
    static var url = Bundle(for: BitmapFont.self).url(forResource: "VGASYS", withExtension: "FNT")
    static let system = url.flatMap { try? Data(contentsOf: $0) }.flatMap(BitmapFont.init)

    let height: Int
    private let ascent: Int, first: Int, fallback: Int
    private let glyphs: [Mask]

    init?(_ d: Data) {
        guard d.count > 118, d.u16(0) == 0x200, d.u16(88) > 0, d.u8(96) >= d.u8(95) else { return nil }
        let h = d.u16(88)
        height = h; ascent = d.u16(74); first = d.u8(95); fallback = d.u8(97)
        glyphs = (0...d.u8(96) - d.u8(95)).map { i in
            let w = d.u16(118 + i * 4), at = d.u16(120 + i * 4)
            var m = Mask(w: w, h: h, bits: [Bool](repeating: false, count: w * h))
            for y in 0..<h { for x in 0..<w { m.bits[y * w + x] = d.u8(at + x / 8 * h + y) >> (7 - x % 8) & 1 == 1 } }
            return m
        }
    }

    /// GDI enlarges bitmap fonts by whole numbers, and makes bold and italic by smearing and slanting.
    func render(_ text: String, scale: Int, bold: Bool, italic: Bool) -> (Mask, baseline: Int) {
        let codes = (text.data(using: .windowsCP1252, allowLossyConversion: true) ?? Data()).map { Int($0) - first }
        let run = codes.map { glyphs[glyphs.indices.contains($0) ? $0 : min(fallback, glyphs.count - 1)] }
        let extra = bold ? 1 : 0, slant = italic ? (height - 1) / 2 : 0
        let w = max(1, run.reduce(0) { $0 + $1.w + extra } + slant)
        var m = Mask(w: w * scale, h: height * scale, bits: [Bool](repeating: false, count: w * height * scale * scale))
        var left = 0
        for g in run {
            for y in 0..<height { for x in 0..<g.w where g.bits[y * g.w + x] {
                let at = left + x + (italic ? (height - 1 - y) / 2 : 0)
                for sy in 0..<scale { for sx in 0..<(1 + extra) * scale { m.bits[(y * scale + sy) * m.w + at * scale + sx] = true } }
            } }
            left += g.w + extra
        }
        return (m, ascent * scale)
    }
}
