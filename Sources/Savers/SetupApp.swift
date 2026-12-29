import AppKit

/// The options run as a small app inside the saver, not as the usual sheet. System Settings loses the sheet of any saver
/// whose helper process has already shown one preview, which is every time you switch savers or reopen its Screen Saver page.
public func runSetupApp() {
    let bundle = Bundle.main, args = CommandLine.arguments
    guard let module = bundle.object(forInfoDictionaryKey: "SaverModule") as? String,
          let sheet = SetupSheet.make(module, SettingsFile(module: module)) else {
        print("This app belongs inside a Windows 3.1 screen saver.")
        exit(2)
    }
    // <saver>/Contents/Resources/Setup.app
    BitmapFont.url = bundle.bundleURL.deletingLastPathComponent().appendingPathComponent("VGASYS.FNT")

    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    app.mainMenu = editMenu()
    let watcher = SetupWatcher()
    sheet.window.delegate = watcher
    sheet.finished = { saved in
        if saved {
            DistributedNotificationCenter.default().postNotificationName(SettingsFile.changed, object: module, userInfo: nil, deliverImmediately: true)
        }
        app.terminate(nil)
    }
    sheet.window.center()
    if let i = args.firstIndex(of: "--picture"), i + 1 < args.count {   // for "Preview check"
        sheet.window.appearance = NSAppearance(named: .aqua)
        sheet.window.orderBack(nil)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { exit(picture(sheet.window.contentView!, args[i + 1]) ? 0 : 1) }
    } else {
        sheet.window.makeKeyAndOrderFront(nil)
        app.activate(ignoringOtherApps: true)
    }
    withExtendedLifetime((sheet, watcher)) { app.run() }
}

private final class SetupWatcher: NSObject, NSWindowDelegate {
    func windowWillClose(_ n: Notification) { NSApp.terminate(nil) }
}

/// Without a menu, the Marquee's text box wouldn't know Cut, Copy and Paste.
private func editMenu() -> NSMenu {
    let main = NSMenu(), first = NSMenuItem(), edit = NSMenuItem()
    first.submenu = NSMenu()
    first.submenu!.addItem(withTitle: "Quit", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
    edit.submenu = NSMenu(title: "Edit")
    for (title, action, key) in [("Undo", Selector(("undo:")), "z"), ("Cut", #selector(NSText.cut(_:)), "x"), ("Copy", #selector(NSText.copy(_:)), "c"),
                                 ("Paste", #selector(NSText.paste(_:)), "v"), ("Select All", #selector(NSText.selectAll(_:)), "a")] {
        edit.submenu!.addItem(withTitle: title, action: action, keyEquivalent: key)
    }
    main.addItem(first); main.addItem(edit)
    return main
}

private func picture(_ v: NSView, _ path: String) -> Bool {
    v.wantsLayer = true
    v.layer?.backgroundColor = NSColor(white: 0.93, alpha: 1).cgColor
    guard let rep = v.bitmapImageRepForCachingDisplay(in: v.bounds) else { return false }
    v.cacheDisplay(in: v.bounds, to: rep)
    return (try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))) != nil
}
