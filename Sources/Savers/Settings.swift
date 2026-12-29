import Foundation

// Settings use the names, limits and defaults the original kept in CONTROL.INI.

/// Starfield Simulation and Flying Windows.
public struct SpaceSettings: Equatable {
    static let warpRange = 0...10, densityRange = 10...200
    var warpSpeed = 5, density = 25

    public init() {}
    init(_ d: SettingsFile) {
        warpSpeed = d.int("WarpSpeed", 5, Self.warpRange)
        density = d.int("Density", 25, Self.densityRange)
    }
    func save(_ d: SettingsFile) {
        d.set(warpSpeed, forKey: "WarpSpeed"); d.set(density, forKey: "Density")
    }
}

public struct MystifySettings: Equatable {
    static let maxLines = 15
    struct Shape: Equatable {
        var active = true, randomColors = true, lines = 5
        var start = RGB.black, end = RGB.white
    }
    var shapes = [Shape(), Shape()]

    public init() {}
    init(_ d: SettingsFile) {
        for i in shapes.indices {
            let n = i + 1
            shapes[i] = Shape(active: d.flag("Active\(n)", true), randomColors: d.flag("WalkRandom\(n)", true),
                              lines: d.int("Lines\(n)", 5, 1...Self.maxLines),
                              start: RGB(ini: d.string(forKey: "StartColor\(n)")) ?? .black,
                              end: RGB(ini: d.string(forKey: "EndColor\(n)")) ?? .white)
        }
    }
    func save(_ d: SettingsFile) {
        for (i, s) in shapes.enumerated() {
            let n = i + 1
            d.set(s.active, forKey: "Active\(n)"); d.set(s.randomColors, forKey: "WalkRandom\(n)")
            d.set(s.lines, forKey: "Lines\(n)")
            d.set(s.start.ini, forKey: "StartColor\(n)"); d.set(s.end.ini, forKey: "EndColor\(n)")
        }
    }
}

public struct MarqueeSettings: Equatable {
    static let speedRange = 1...30, maxText = 254
    var text = "Windows 3.1", font = MarqueeFont(), speed = 10, random = false
    var textColor = RGB(255, 0, 255), background = RGB.black

    public init() {}
    init(_ d: SettingsFile) {
        text = String((d.string(forKey: "Text") ?? text).prefix(Self.maxText))
        speed = d.int("Speed", 10, Self.speedRange)
        random = d.flag("Random", false)
        textColor = RGB(ini: d.string(forKey: "TextColor")) ?? textColor
        background = RGB(ini: d.string(forKey: "BackgroundColor")) ?? background
        font = MarqueeFont(name: d.string(forKey: "Font") ?? MarqueeFont.system, points: d.int("Size", 0, 0...300),
                           bold: d.flag("Bold", false), italic: d.flag("Italic", false),
                           underline: d.flag("Underline", false), strikeout: d.flag("StrikeOut", false))
    }
    func save(_ d: SettingsFile) {
        d.set(text, forKey: "Text"); d.set(speed, forKey: "Speed"); d.set(random, forKey: "Random")
        d.set(textColor.ini, forKey: "TextColor"); d.set(background.ini, forKey: "BackgroundColor")
        d.set(font.name, forKey: "Font"); d.set(font.points, forKey: "Size")
        d.set(font.bold, forKey: "Bold"); d.set(font.italic, forKey: "Italic")
        d.set(font.underline, forKey: "Underline"); d.set(font.strikeout, forKey: "StrikeOut")
    }
}
