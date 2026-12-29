import CoreGraphics
import Foundation

/// A colour, stored the way the bitmap wants it (0x00RRGGBB).
public struct RGB: Equatable {
    public var value: UInt32
    public init(_ r: Int, _ g: Int, _ b: Int) { value = UInt32(r & 255) << 16 | UInt32(g & 255) << 8 | UInt32(b & 255) }
    public var r: Int { Int(value >> 16 & 255) }
    public var g: Int { Int(value >> 8 & 255) }
    public var b: Int { Int(value & 255) }

    static let black = RGB(0, 0, 0), white = RGB(255, 255, 255)

    /// "r g b", as in CONTROL.INI.
    var ini: String { "\(r) \(g) \(b)" }
    init?(ini: String?) {
        let p = (ini ?? "").split(separator: " ").compactMap { Int($0) }
        guard p.count == 3 else { return nil }
        self.init(p[0], p[1], p[2])
    }

    /// GDI's default palette (logDefaultPal in GDIINIT.ASM).
    static let palette: [RGB] = [
        RGB(0, 0, 0), RGB(128, 0, 0), RGB(0, 128, 0), RGB(128, 128, 0), RGB(0, 0, 128), RGB(128, 0, 128), RGB(0, 128, 128),
        RGB(192, 192, 192), RGB(192, 220, 192), RGB(166, 202, 240), RGB(255, 251, 240), RGB(160, 160, 164), RGB(128, 128, 128),
        RGB(255, 0, 0), RGB(0, 255, 0), RGB(255, 255, 0), RGB(0, 0, 255), RGB(255, 0, 255), RGB(0, 255, 255), RGB(255, 255, 255),
    ]
}

/// The random numbers every saver uses. (The original keeps its own copy in each source file.)
struct WinRandom {
    var seed: UInt32
    mutating func next() -> Int {
        seed = seed &* 214013 &+ 2531011
        return Int(seed >> 16 & 0xffff)
    }
    /// ZRAND: 0 to n-1.
    mutating func below(_ n: Int) -> Int { next() % max(1, n) }
    /// RAND: 1 to n.
    mutating func upTo(_ n: Int) -> Int { below(n) + 1 }
}

/// A one-colour shape: a glyph or a line of text.
struct Mask {
    var w: Int, h: Int, bits: [Bool]
}

/// The screen a saver draws on. Like a window in Windows, it keeps what was drawn until something covers it.
public final class Raster {
    public let w: Int, h: Int
    public private(set) var px: [UInt32]

    public init(w: Int, h: Int) {
        self.w = max(1, w); self.h = max(1, h)
        px = [UInt32](repeating: 0, count: self.w * self.h)
    }

    func set(_ x: Int, _ y: Int, _ c: RGB) {
        if x >= 0, y >= 0, x < w, y < h { px[y * w + x] = c.value }
    }

    func fill(_ x: Int, _ y: Int, _ dx: Int, _ dy: Int, _ c: RGB) {
        let x0 = max(0, x), x1 = min(w, x + dx), y0 = max(0, y), y1 = min(h, y + dy)
        guard x0 < x1, y0 < y1 else { return }
        for row in y0..<y1 { for i in row * w + x0..<row * w + x1 { px[i] = c.value } }
    }

    func clear(_ c: RGB) { fill(0, 0, w, h, c) }

    /// A one-pixel line that, like LineTo, leaves out its last point.
    func line(_ x0: Int, _ y0: Int, _ x1: Int, _ y1: Int, _ c: RGB) {
        let dx = abs(x1 - x0), dy = abs(y1 - y0), sx = x0 < x1 ? 1 : -1, sy = y0 < y1 ? 1 : -1
        var x = x0, y = y0, err = dx - dy
        while x != x1 || y != y1 {
            set(x, y, c)
            let e = 2 * err
            if e > -dy { err -= dy; x += sx }
            if e < dx { err += dx; y += sy }
        }
    }

    func draw(_ m: Mask, _ x: Int, _ y: Int, _ c: RGB) {
        for row in max(0, -y)..<max(max(0, -y), min(m.h, h - y)) {
            for col in max(0, -x)..<max(max(0, -x), min(m.w, w - x)) where m.bits[row * m.w + col] {
                px[(y + row) * w + x + col] = c.value
            }
        }
    }

    public func image() -> CGImage? {
        let data = px.withUnsafeBytes { Data($0) }
        guard let p = CGDataProvider(data: data as CFData), let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        let info = CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)
        return CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4, space: space,
                       bitmapInfo: info, provider: p, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
    }
}
