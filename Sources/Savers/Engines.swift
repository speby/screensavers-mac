import Foundation

/// One saver's animation. `step` is one WM_TIMER message.
public protocol Engine: AnyObject {
    func step(_ s: Raster)
}

/// SCRNSAVE.C: with no IdleWild module to load, it just blanks the screen.
final class BlankEngine: Engine {
    func step(_ s: Raster) {}
}

/// The flight through space that STARS.C and FLYWIN.C share.
struct StarField {
    static let scope = 2560     // SCOPE * WARPFACTOR
    var x: [Int], y: [Int], z: [Int], color: [Int]
    var random: WinRandom
    let w: Int, h: Int, rangeY: Int, warp: Int, colored: Bool
    var currentWarp = 0

    init(_ s: SpaceSettings, w: Int, h: Int, seed: UInt32, colored: Bool) {
        self.w = w; self.h = h; self.colored = colored
        // The original spreads stars over a square as wide as the screen, assuming a 4:3 screen. On wider
        // ones that would put many out of sight, so keep the same share visible.
        rangeY = h * 4 / 3
        warp = s.warpSpeed * 10 + 10
        random = WinRandom(seed: seed)
        x = Array(repeating: 0, count: s.density); y = x; z = x; color = x
        for i in 0..<s.density { create(i) }
    }

    mutating func create(_ i: Int) {
        x[i] = random.below(w) - w / 2
        y[i] = random.below(rangeY) - h / 2
        z[i] = Self.scope
        if colored { color[i] = random.below(14) + 1 }
    }

    /// Positions were cut to 16 bits, so stars very close to the eye can wrap around.
    func position(_ i: Int) -> (x: Int, y: Int) {
        (Int(Int16(truncatingIfNeeded: x[i] * Self.scope / z[i])) + w / 2,
         Int(Int16(truncatingIfNeeded: y[i] * Self.scope / z[i])) + h / 2)
    }

    /// Moves one star nearer and says where it is now. The warp speed builds up star by star.
    mutating func advance(_ i: Int) -> (x: Int, y: Int) {
        if currentWarp < warp { currentWarp += 1 } else if currentWarp > warp { currentWarp -= 1 }
        z[i] = max(0, z[i] - currentWarp)
        if z[i] == 0 { create(i) }
        let p = position(i)
        if p.x < 0 || p.y < 0 || p.x > w || p.y > h {
            create(i)
            return position(i)
        }
        return p
    }
}

/// STARS.C: Starfield Simulation.
final class StarsEngine: Engine {
    private var field: StarField

    init(_ s: SpaceSettings, w: Int, h: Int, seed: UInt32) {
        field = StarField(s, w: w, h: h, seed: seed, colored: false)
    }

    func step(_ s: Raster) {
        for i in field.x.indices {
            let old = field.position(i), oldSize = size(i)
            s.fill(old.x, old.y, oldSize, oldSize, .black)
            let new = field.advance(i), newSize = size(i)
            s.fill(new.x, new.y, newSize, newSize, .white)
        }
    }

    private func size(_ i: Int) -> Int { (StarField.scope - field.z[i]) / 640 + 1 }
}

/// FLYWIN.C: Flying Windows. The logo is character 255 of Wingdings; without that font it flies coloured squares.
final class FlyingWindowsEngine: Engine {
    private var field: StarField
    private var old: [(x: Int, y: Int, size: Int)]
    private let logo: LogoFont?

    init(_ s: SpaceSettings, w: Int, h: Int, seed: UInt32, logo: LogoFont? = LogoFont.shared) {
        field = StarField(s, w: w, h: h, seed: seed, colored: true)
        old = Array(repeating: (0, 0, 0), count: s.density)
        self.logo = logo
    }

    func step(_ s: Raster) {
        for i in field.x.indices {
            let p = field.advance(i)
            let size = (StarField.scope - field.z[i]) / (logo == nil ? 640 : 20) + 1
            draw(s, old[i].x, old[i].y, old[i].size, .black)
            draw(s, p.x, p.y, size, RGB.palette[field.color[i]])
            old[i] = (p.x, p.y, size)
        }
    }

    private func draw(_ s: Raster, _ x: Int, _ y: Int, _ size: Int, _ c: RGB) {
        if let logo {
            let g = logo.glyph(size)
            s.draw(g.mask, x - g.advance / 2, y - g.ascent, c)
        } else {
            s.fill(x, y, size, size, c)
        }
    }
}

/// MYSTIFY.C: two four-cornered shapes that bounce around, each trailing copies of itself.
final class MystifyEngine: Engine {
    struct Corner { var x = 0, y = 0, dx = 0, dy = 0 }
    private struct Shape {
        var settings: MystifySettings.Shape
        var trail = [[Corner]](repeating: [Corner](repeating: Corner(), count: 4), count: MystifySettings.maxLines)
        var shown = 1, count = 0, steps = 0
        var from = RGB.black, to: RGB
    }
    private static let maxSpeed = 12
    private var shapes: [Shape] = []
    private var random: WinRandom

    init(_ s: MystifySettings, w: Int, h: Int, seed: UInt32) {
        random = WinRandom(seed: seed)
        for one in s.shapes where one.active {
            var shape = Shape(settings: one, to: one.start)
            for i in 0..<4 {
                var c = Corner()
                c.x = random.below(w); c.y = random.below(h)
                c.dx = velocity(); c.dy = velocity()
                shape.trail[0][i] = c
            }
            if one.randomColors { shape.to = randomColor() }
            shapes.append(shape)
        }
    }

    private func velocity() -> Int {
        let v = random.upTo(Self.maxSpeed * 2)
        return v > Self.maxSpeed ? Self.maxSpeed - v : v
    }

    private func randomColor() -> RGB {
        let r = random.below(256), g = random.below(256), b = random.below(256)
        return RGB(r, g, b)
    }

    func step(_ s: Raster) {
        var colors: [RGB] = []
        for i in shapes.indices {
            if shapes[i].count == shapes[i].steps {
                shapes[i].count = 0
                shapes[i].steps = 255
                shapes[i].from = shapes[i].to
                let one = shapes[i].settings
                shapes[i].to = one.randomColors ? randomColor() : shapes[i].from == one.end ? one.start : one.end
            } else {
                shapes[i].count += 1
            }
            colors.append(Self.blend(shapes[i].from, shapes[i].to, shapes[i].steps, shapes[i].count))
        }
        for i in shapes.indices {
            // Erasing the oldest copy in black also cuts through whatever it crosses, as it did.
            if shapes[i].shown == shapes[i].settings.lines { draw(s, shapes[i].trail[shapes[i].shown - 1], .black) }
            for k in stride(from: shapes[i].shown - 1, to: 0, by: -1) { shapes[i].trail[k] = shapes[i].trail[k - 1] }
            for k in 0..<4 {
                var c = shapes[i].trail[0][k]
                c.x += c.dx; c.y += c.dy
                if c.x >= s.w { c.x -= 2 * (c.x - s.w + 1); c.dx = -random.upTo(Self.maxSpeed) }
                if c.x < 0 { c.x = -c.x; c.dx = random.upTo(Self.maxSpeed) }
                if c.y >= s.h { c.y -= 2 * (c.y - s.h + 1); c.dy = -random.upTo(Self.maxSpeed) }
                if c.y < 0 { c.y = -c.y; c.dy = random.upTo(Self.maxSpeed) }
                shapes[i].trail[0][k] = c
            }
            draw(s, shapes[i].trail[0], colors[i])
            if shapes[i].shown < shapes[i].settings.lines { shapes[i].shown += 1 }
        }
    }

    private func draw(_ s: Raster, _ p: [Corner], _ c: RGB) {
        for i in 0..<4 { s.line(p[i].x, p[i].y, p[(i + 1) % 4].x, p[(i + 1) % 4].y, c) }
    }

    /// AdjustColor, with its integer rounding.
    static func blend(_ a: RGB, _ b: RGB, _ steps: Int, _ n: Int) -> RGB {
        func mix(_ x: Int, _ y: Int) -> Int { x + (y - x) * 10 / steps * n / 10 }
        return RGB(mix(a.r, b.r), mix(a.g, b.g), mix(a.b, b.b))
    }
}

/// MARQUEE.C: a line of text that crosses the screen from right to left.
final class MarqueeEngine: Engine {
    private let s: MarqueeSettings, text: Mask
    private var x: Int, y = 0, velocity = 0, started = false
    private var random: WinRandom

    init(_ settings: MarqueeSettings, w: Int, h: Int, seed: UInt32, text mask: Mask? = nil) {
        s = settings
        text = mask ?? settings.font.render(settings.text)
        random = WinRandom(seed: seed)
        x = w
        place(h)
    }

    private func place(_ h: Int) { y = s.random ? random.below(h - text.h) : (h - text.h) / 2 }

    func step(_ r: Raster) {
        if !started { r.clear(s.background); started = true }
        velocity += s.speed
        guard velocity >= 3 else { return }
        r.fill(x, y, r.w - x, text.h, s.background)
        r.draw(text, x, y, s.textColor)
        if x >= -text.w {
            x -= velocity / 3 + 1
        } else {
            x = r.w
            if s.random { place(r.h) }
        }
        velocity %= 3
    }
}
