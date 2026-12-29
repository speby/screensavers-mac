import Foundation

/// One saver's settings, in a file. macOS runs savers in a sandbox where they can read this but not write it, so only the
/// setup app writes. (ScreenSaverDefaults would be no use: it lives inside the sandbox, where the setup app can't write.)
final class SettingsFile {
    static let changed = Notification.Name("local.win31.saver.settings")
    let url: URL
    private var values: [String: Any]

    init(_ url: URL) {
        self.url = url
        values = (try? Data(contentsOf: url)).flatMap { try? PropertyListSerialization.propertyList(from: $0, format: nil) } as? [String: Any] ?? [:]
    }

    /// The real home folder: in the sandbox, the usual ways of asking give the sandbox's own.
    convenience init(module: String) {
        let home = getpwuid(getuid()).map { String(cString: $0.pointee.pw_dir) } ?? NSHomeDirectory()
        self.init(URL(fileURLWithPath: home).appendingPathComponent("Library/Application Support/Windows 3.1 Screen Savers/\(module).plist"))
    }

    func object(forKey k: String) -> Any? { values[k] }
    func string(forKey k: String) -> String? { values[k] as? String }
    func set(_ v: Any, forKey k: String) { values[k] = v }

    func int(_ key: String, _ fallback: Int, _ range: ClosedRange<Int>) -> Int {
        (values[key] as? Int).map { min(range.upperBound, max(range.lowerBound, $0)) } ?? fallback
    }
    func flag(_ key: String, _ fallback: Bool) -> Bool { values[key] as? Bool ?? fallback }

    func write() throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try PropertyListSerialization.data(fromPropertyList: values, format: .xml, options: 0).write(to: url, options: .atomic)
    }
}
