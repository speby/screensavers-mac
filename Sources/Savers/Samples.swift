import CoreGraphics
import Foundation

/// Pictures for the thumbnails and for checking by eye.
public enum Samples {
    public static let all = [("StarfieldSimulation", 60), ("FlyingWindows", 60), ("Mystify", 120), ("Marquee", 90), ("BlankScreen", 1)]

    public static func picture(_ name: String, resources: String, w: Int, h: Int, frames: Int, thumbnail: Bool) -> CGImage {
        BitmapFont.url = URL(fileURLWithPath: resources + "/VGASYS.FNT")
        // Thumbnails use a small, busier screen, so there is something to see.
        let rw = thumbnail ? 320 : w, rh = thumbnail ? 206 : h
        let r = Raster(w: rw, h: rh), engine: Engine
        var space = SpaceSettings(), marquee = MarqueeSettings(), frames = frames
        if thumbnail {
            space.density = name == "FlyingWindows" ? 25 : 80
            marquee.font.points = 36
            if name == "Marquee" { frames = 78 }
        }
        switch name {
        case "StarfieldSimulation": engine = StarsEngine(space, w: rw, h: rh, seed: 31)
        case "FlyingWindows": engine = FlyingWindowsEngine(space, w: rw, h: rh, seed: 31)
        case "Mystify": engine = MystifyEngine(MystifySettings(), w: rw, h: rh, seed: 31)
        case "Marquee": engine = MarqueeEngine(marquee, w: rw, h: rh, seed: 31)
        default: engine = BlankEngine()
        }
        for _ in 0..<frames { engine.step(r) }
        let full = r.image()!
        guard thumbnail else { return full }
        let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                          bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
        c.interpolationQuality = .high
        c.draw(full, in: CGRect(x: 0, y: 0, width: w, height: h))
        return c.makeImage()!
    }
}
