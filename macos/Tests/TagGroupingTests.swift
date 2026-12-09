// Run: swiftc macos/Sources/RustyFiles/TagGrouping.swift macos/Tests/TagGroupingTests.swift -o /tmp/rf-tag-tests && /tmp/rf-tag-tests
import Foundation

@main
struct TagGroupingTests {
    static func main() throws {
        let paths = ["/a/one", "/a/two", "/b/one", "/a/plain"]
        let tags = ["/a/one": ["Work", "Red", "Work"], "/a/two": ["Red"], "/b/one": ["No tags"], "/a/plain": [""]]
        let groups = TagGrouping.groups(paths: paths, tags: tags, preferred: ["Work", "Red"])
        precondition(groups.map(\.key) == ["tag:Work", "tag:Red", "tag:No tags", "untagged"])
        precondition(groups.map(\.rows) == [[0], [0, 1], [2], [3]])
        precondition(TagGrouping.title("tag:No tags") == "No tags")
        precondition(groups[2].key != groups[3].key, "a tag named No tags is separate from untagged files")
        precondition(TagGrouping.groups(paths: [], tags: tags, preferred: []).isEmpty)
        precondition(TagGrouping.groups(paths: ["/unknown"], tags: [:], preferred: []).map(\.key) == ["untagged"])
        let reversed = TagGrouping.groups(paths: ["/a/two", "/a/one"], tags: tags, preferred: ["Red", "Work"])
        precondition(reversed.map(\.key) == ["tag:Red", "tag:Work"])
        precondition(reversed.map(\.rows) == [[0, 1], [1]], "group members retain the current sort order")
        let unique = TagGrouping.uniqueRows([0, 1, 2, 3]) { ["/a/one", "/a/two", "/a/one", "/b/one"][$0] }
        precondition(unique == [0, 1, 3], "file operations act on each full path once")
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("rf-tag-tests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let file = root.appendingPathComponent("tagged.txt")
        try Data("tags".utf8).write(to: file)
        try (file as NSURL).setResourceValue(["Work", "Red"], forKey: .tagNamesKey)
        func memberships() throws -> [String] {
            let names = try URL(fileURLWithPath: file.path).resourceValues(forKeys: [.tagNamesKey]).tagNames ?? []
            return TagGrouping.groups(paths: [file.path], tags: [file.path: names], preferred: ["Work", "Red"]).map(\.key)
        }
        let both = try memberships()
        precondition(both == ["tag:Work", "tag:Red"])
        try (file as NSURL).setResourceValue(["Red"], forKey: .tagNamesKey)
        let redOnly = try memberships()
        precondition(redOnly == ["tag:Red"], "removing a Finder tag removes its group membership")
        try (file as NSURL).setResourceValue([], forKey: .tagNamesKey)
        let untagged = try memberships()
        precondition(untagged == ["untagged"])
        print("PASS tag memberships, ordering, duplicate tags, untagged files, equal names and unique operations")
        print("PASS real Finder tag metadata, multiple memberships and tag removal")
    }
}
