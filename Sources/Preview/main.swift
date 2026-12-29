import AppKit
import ScreenSaver
import Savers

// Preview thumbnails <resources> <folder>     the pictures System Settings shows
// Preview frames <resources> <folder>         one full picture of each saver, 640 by 480
// Preview check <folder with .saver bundles>  loads each bundle as macOS does, runs it and opens its settings
let args = CommandLine.arguments

func write(_ image: NSBitmapImageRep, _ path: String) {
    try! image.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
}

func check(_ folder: String) -> Bool {
    NSApplication.shared.setActivationPolicy(.accessory)
    let bundles = try! FileManager.default.contentsOfDirectory(atPath: folder).filter { $0.hasSuffix(".saver") }.sorted()
    var good = !bundles.isEmpty
    for name in bundles {
        guard let b = Bundle(path: folder + "/" + name), let type = b.principalClass as? ScreenSaverView.Type,
              let v = type.init(frame: NSRect(x: 0, y: 0, width: 800, height: 500), isPreview: false) else {
            print("FAIL \(name): did not load"); good = false; continue
        }
        let w = NSWindow(contentRect: v.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        w.isReleasedWhenClosed = false
        w.contentView = v
        w.appearance = NSAppearance(named: .aqua)
        v.startAnimation()
        let t = Date()
        for _ in 0..<200 { v.animateOneFrame() }
        let ms = Date().timeIntervalSince(t) * 5
        let picture = v.layer?.sublayers?.compactMap(\.contents).first
        if let picture { write(NSBitmapImageRep(cgImage: picture as! CGImage), "\(folder)/obj/\(name).view.png") } else { good = false }
        var note = ""
        if v.hasConfigureSheet {
            let p = Process()
            p.executableURL = b.url(forResource: "Setup", withExtension: "app")?.appendingPathComponent("Contents/MacOS/Setup")
            p.arguments = ["--picture", "\(folder)/obj/\(name).sheet.png"]
            if p.executableURL != nil, (try? p.run()) != nil { p.waitUntilExit() }
            if p.executableURL != nil, p.terminationStatus == 0 { note = ", settings ok" } else { note = ", NO SETTINGS"; good = false }
        }
        v.stopAnimation()
        print("\(picture == nil ? "FAIL" : "ok") \(name): \(NSStringFromClass(type)), \(String(format: "%.2f", ms)) ms a frame\(note)")
    }
    return good
}

switch args.count > 2 ? args[1] : "" {
case "thumbnails" where args.count > 3:
    for (name, frames) in Samples.all {
        for (suffix, scale) in [("", 1), ("@2x", 2)] {
            let i = Samples.picture(name, resources: args[2], w: 90 * scale, h: 58 * scale, frames: frames, thumbnail: true)
            write(NSBitmapImageRep(cgImage: i), "\(args[3])/\(name)\(suffix).png")
        }
    }
case "frames" where args.count > 3:
    for (name, frames) in Samples.all {
        write(NSBitmapImageRep(cgImage: Samples.picture(name, resources: args[2], w: 640, h: 480, frames: frames, thumbnail: false)), "\(args[3])/\(name).full.png")
    }
case "check": exit(check(args[2]) ? 0 : 1)
default:
    print("usage: Preview thumbnails|frames <resources> <folder>, or Preview check <folder>")
    exit(2)
}
