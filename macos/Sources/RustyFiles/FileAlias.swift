import Foundation

enum FileAlias {
    static func isAlias(_ url: URL) -> Bool {
        (try? url.resourceValues(forKeys: [.isAliasFileKey]).isAliasFile) == true
    }

    // Resolve only for navigation. File operations must keep the selected entry's URL.
    static func destination(_ url: URL, symbolic: Bool) throws -> URL? {
        let target: URL
        if symbolic {
            target = url.resolvingSymlinksInPath()
        } else {
            guard isAlias(url) else { return nil }
            target = try URL(resolvingAliasFileAt: url, options: [.withoutUI, .withoutMounting])
        }
        var directory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: target.path, isDirectory: &directory) else {
            throw CocoaError(.fileNoSuchFile, userInfo: [NSFilePathErrorKey: target.path])
        }
        return URL(fileURLWithPath: target.path, isDirectory: directory.boolValue)
    }
}
