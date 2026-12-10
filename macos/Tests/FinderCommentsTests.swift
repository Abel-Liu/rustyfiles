// Run: swiftc macos/Sources/RustyFiles/FinderComments.swift macos/Tests/FinderCommentsTests.swift -o /tmp/rf-comment-tests && /tmp/rf-comment-tests
import Foundation
import Darwin

@main
struct FinderCommentsTests {
    static func main() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("rf-comments-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let file = root.appendingPathComponent("file.txt")
        try Data().write(to: file)
        precondition(FinderComments.read(file.path) == nil)
        func write(_ data: Data, at url: URL) {
            let result = data.withUnsafeBytes { bytes in
                setxattr(url.path, "com.apple.metadata:kMDItemFinderComment", bytes.baseAddress, bytes.count, 0, 0)
            }
            precondition(result == 0)
        }
        let text = "文件注释 📝\nSecond line"
        for format in [PropertyListSerialization.PropertyListFormat.binary, .xml] {
            write(try PropertyListSerialization.data(fromPropertyList: text, format: format, options: 0), at: file)
            precondition(FinderComments.read(file.path) == text)
        }
        write(Data([0xff, 0x00, 0xfe]), at: file)
        precondition(FinderComments.read(file.path) == nil)
        write(try PropertyListSerialization.data(fromPropertyList: ["not a comment"], format: .binary, options: 0), at: file)
        precondition(FinderComments.read(file.path) == nil)
        write(try PropertyListSerialization.data(fromPropertyList: "Folder comment", format: .binary, options: 0), at: root)
        precondition(FinderComments.read(root.path) == "Folder comment")
        precondition(FinderComments.read(root.appendingPathComponent("missing").path) == nil)
        print("PASS Finder comments: binary/XML, Unicode, multiline, folders, absent and invalid metadata")
    }
}
