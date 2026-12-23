// swiftc macos/Sources/RustyFiles/FileAlias.swift macos/Tests/FileAliasTests.swift -o /tmp/file-alias-tests && /tmp/file-alias-tests
import Foundation

@main
struct FileAliasTests {
    static func main() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.resolvingSymlinksInPath().appendingPathComponent(UUID().uuidString)
        try fm.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: root) }
        let folder = root.appendingPathComponent("目标", isDirectory: true)
        try fm.createDirectory(at: folder, withIntermediateDirectories: false)
        let file = folder.appendingPathComponent("keep.txt")
        try Data([42]).write(to: file)
        let ordinary = try FileAlias.destination(file, symbolic: false)
        precondition(ordinary == nil)
        for target in [folder, file] {
            for symbolic in [false, true] {
                let link = root.appendingPathComponent("替身.pdf")
                if symbolic {
                    try fm.createSymbolicLink(at: link, withDestinationURL: target)
                } else {
                    let data = try target.bookmarkData(options: .suitableForBookmarkFile)
                    try URL.writeBookmarkData(data, to: link)
                }
                let resolved = try FileAlias.destination(link, symbolic: symbolic)
                precondition(resolved?.resolvingSymlinksInPath().path == target.resolvingSymlinksInPath().path && resolved?.hasDirectoryPath == target.hasDirectoryPath)
                try fm.removeItem(at: link)
                let contents = try Data(contentsOf: file)
                precondition(contents == Data([42]))
            }
        }
        let broken = root.appendingPathComponent("broken")
        try fm.createSymbolicLink(atPath: broken.path, withDestinationPath: "missing")
        do {
            _ = try FileAlias.destination(broken, symbolic: true)
            fatalError("Expected a missing target error")
        } catch CocoaError.fileNoSuchFile {}
        print("FileAlias tests passed")
    }
}
