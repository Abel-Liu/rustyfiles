import AppKit
import UniformTypeIdentifiers

/// What a row shows besides its name. Icons are the system's own (as the Windows app shows the
/// shell's icons); types, sizes and dates are worded as in the Windows app, sizes and dates by
/// rf-core itself. Alias metadata and icons are loaded off the window's thread.
@MainActor
final class ItemDisplay {
    private var iconByExt: [String: NSImage] = [:]
    private var packageIcons: [String: NSImage] = [:]
    private final class AliasIcon: NSObject {
        let image: NSImage?
        init(_ image: NSImage?) { self.image = image }
    }
    private let aliasIcons: NSCache<NSString, AliasIcon> = {
        let cache = NSCache<NSString, AliasIcon>()
        cache.countLimit = 4096
        return cache
    }()
    private var pendingAliases: [String: [(NSImage) -> Void]] = [:]
    private lazy var folderIcon = NSWorkspace.shared.icon(for: .folder)

    /// Extension from the name (the core leaves it empty for folders, but a package's matters).
    private func ext(_ item: FileItem) -> String {
        item.isDir ? (item.name as NSString).pathExtension.lowercased() : item.ext
    }

    /// A folder that macOS treats as one file (an app, a bundle, a Photos library).
    /// The name as shown: without the extension when Files › Show file extensions is off
    /// (folders keep theirs).
    func name(_ item: FileItem) -> String {
        guard !AppSettings.showExtensions, !item.isDir || isPackage(item) else { return item.name }
        return name(original: item.name)
    }

    func name(original: String) -> String {
        guard !AppSettings.showExtensions else { return original }
        let stem = (original as NSString).deletingPathExtension
        return stem.isEmpty ? original : stem
    }

    private static var systemPackageByExtension: [String: Bool] = [:]

    static func isPackageDirectory(named name: String) -> Bool {
        isPackageDirectory(named: name, extraExtensions: AppSettings.packageExtensionSet)
    }

    static func isPackageDirectory(named name: String, extraExtensions: Set<String>) -> Bool {
        let ext = (name as NSString).pathExtension.lowercased()
        guard !ext.isEmpty else { return false }
        if extraExtensions.contains(ext) { return true }
        if let cached = systemPackageByExtension[ext] { return cached }
        let type = UTType(filenameExtension: ext)
        let isPackage = type.map { $0.conforms(to: .package) || $0.conforms(to: .application) || $0.conforms(to: .bundle) } ?? false
        systemPackageByExtension[ext] = isPackage
        return isPackage
    }

    func isPackage(_ item: FileItem) -> Bool {
        item.isDir && Self.isPackageDirectory(named: item.name)
    }

    func icon(_ item: FileItem, path: String, loaded: ((NSImage) -> Void)? = nil) -> NSImage {
        if !item.link && isPackage(item) {
            if let cached = packageIcons[path] { return cached }
            let image = NSWorkspace.shared.icon(forFile: path)
            packageIcons[path] = image
            return image
        }

        if let image = aliasIcon(item, path: path, loaded: loaded) { return image }
        if item.isDir { return folderIcon }
        if let cached = iconByExt[item.ext] { return cached }
        let type = item.ext.isEmpty ? UTType.data : (UTType(filenameExtension: item.ext) ?? .data)
        let image = NSWorkspace.shared.icon(for: type)
        iconByExt[item.ext] = image
        return image
    }

    private func aliasKey(_ item: FileItem, _ path: String) -> String {
        "\(item.link):\(item.modifiedMs):\(item.size):\(path)"
    }

    func isAlias(_ item: FileItem, path: String) -> Bool {
        item.link || aliasIcons.object(forKey: aliasKey(item, path) as NSString)?.image != nil
    }

    // Finder sometimes supplies a blank document for a bookmark file. Draw the
    // badge on the target itself so both kinds of link have the same appearance.
    nonisolated static func badgedIcon(for target: URL) -> NSImage {
        let base = NSWorkspace.shared.icon(forFile: target.path)
        return NSImage(size: NSSize(width: 64, height: 64), flipped: false) { rect in
            base.draw(in: rect)
            let badge = NSBezierPath(ovalIn: NSRect(x: 1, y: 1, width: 22, height: 22))
            NSColor.white.setFill()
            badge.fill()
            NSColor.black.withAlphaComponent(0.35).setStroke()
            badge.stroke()
            let arrow = NSBezierPath()
            arrow.move(to: NSPoint(x: 7, y: 6))
            arrow.curve(to: NSPoint(x: 16, y: 17), controlPoint1: NSPoint(x: 7, y: 11), controlPoint2: NSPoint(x: 11, y: 13))
            arrow.move(to: NSPoint(x: 9, y: 17))
            arrow.line(to: NSPoint(x: 16, y: 17))
            arrow.line(to: NSPoint(x: 16, y: 10))
            arrow.lineWidth = 3
            NSColor.black.setStroke()
            arrow.stroke()
            return true
        }
    }

    func aliasIcon(_ item: FileItem, path: String, loaded: ((NSImage) -> Void)?) -> NSImage? {
        guard !item.isDir || item.link else { return nil }
        // Finder aliases can have any extension; only the file's metadata identifies them.
        // Include its version so replacing an alias at the same path refreshes its icon.
        let key = aliasKey(item, path)
        if let cached = aliasIcons.object(forKey: key as NSString) {
            return cached.image
        } else if !path.isEmpty {
            if pendingAliases[key] != nil {
                if let loaded { pendingAliases[key]?.append(loaded) }
            } else {
                pendingAliases[key] = loaded.map { [$0] } ?? []
                Task.detached(priority: .userInitiated) { [weak self] in
                    let url = URL(fileURLWithPath: path, isDirectory: item.isDir)
                    let isAlias = item.link || FileAlias.isAlias(url)
                    let image: NSImage?
                    if !isAlias {
                        image = nil
                    } else if let target = try? FileAlias.destination(url, symbolic: item.link) {
                        image = Self.badgedIcon(for: target)
                    } else {
                        image = NSWorkspace.shared.icon(forFile: path)
                    }
                    await MainActor.run { [weak self] in
                        guard let self else { return }
                        self.aliasIcons.setObject(AliasIcon(image), forKey: key as NSString)
                        let waiting = self.pendingAliases.removeValue(forKey: key) ?? []
                        if let image { waiting.forEach { $0(image) } }
                    }
                }
            }
        }
        return nil
    }

    /// The Type column, worded as on Windows (icons.rs `type_label_of`): "File folder",
    /// "PDF Document", "XLSX File". An app is "Application".
    func kind(_ item: FileItem) -> String {
        if item.link { return String(localized: "Alias") }
        if isPackage(item) {
            return ext(item) == "app" ? String(localized: "Application") : String(localized: "\(ext(item).uppercased()) File")
        }
        if item.isDir { return String(localized: "File folder") }
        switch item.ext {
        case "": return String(localized: "File")
        case "txt": return String(localized: "Text Document")
        case "pdf": return String(localized: "PDF Document")
        case "zip": return String(localized: "Compressed (zipped) Folder")
        default: return String(localized: "\(item.ext.uppercased()) File")
        }
    }

    /// Files show their size; folders leave the cell empty (Windows offers "Calculate size" there).
    func size(_ item: FileItem) -> String {
        item.isDir ? "" : formatSize(bytes: item.size)
    }

    /// Recent times as rf-core words them ("5 min ago", "3 d ago"); older ones in the system's
    /// own short date and time, as the Windows app uses Windows' regional format.
    func date(_ ms: Int64) -> String { Self.date(ms, style: AppSettings.dateStyle) }

    /// `ms` as `style` writes it.
    static func date(_ ms: Int64, style: AppSettings.DateStyle) -> String {
        guard ms > 0 else { return "" }
        let date = Date(timeIntervalSince1970: Double(ms) / 1000)
        switch style {
        case .universal: return Self.universal.string(from: date)
        case .system: return Self.shortDate.string(from: date)
        case .app:
            let age = Date().timeIntervalSince(date)
            if age >= 0 && age < 7 * 86_400 { return formatDate(ms: ms) }
            return Self.shortDate.string(from: date)
        }
    }

    /// What `style` makes of a time five minutes ago and one a month ago, for Settings.
    static func example(_ style: AppSettings.DateStyle) -> String {
        let now = Date().timeIntervalSince1970
        let recent = Int64((now - 5 * 60) * 1000), old = Int64((now - 30 * 86_400) * 1000)
        let a = date(recent, style: style), b = date(old, style: style)
        return "\(a) · \(b)"
    }

    private static let universal: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd HH:mm"
        return f
    }()

    private static let shortDate: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .short
        f.timeStyle = .short
        return f
    }()
}
