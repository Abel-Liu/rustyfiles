import Foundation

/// Memberships use full paths, since search results can contain equal names from different folders.
enum TagGrouping {
    struct Group {
        let key: String
        let rows: [UInt32]
    }

    static func groups(paths: [String], tags: [String: [String]], preferred: [String]) -> [Group] {
        var members: [String: [UInt32]] = [:]
        for (row, path) in paths.enumerated() {
            let names = Set((tags[path] ?? []).filter { !$0.isEmpty })
            if names.isEmpty { members["untagged", default: []].append(UInt32(row)) }
            for name in names { members["tag:" + name, default: []].append(UInt32(row)) }
        }
        var ranks: [String: Int] = [:]
        for (rank, name) in preferred.enumerated() where ranks["tag:" + name] == nil { ranks["tag:" + name] = rank }
        let keys = members.keys.sorted { a, b in
            if a == "untagged" || b == "untagged" { return b == "untagged" && a != b }
            let ar = ranks[a] ?? Int.max, br = ranks[b] ?? Int.max
            if ar != br { return ar < br }
            let order = a.localizedStandardCompare(b)
            return order == .orderedSame ? a < b : order == .orderedAscending
        }
        return keys.map { Group(key: $0, rows: members[$0] ?? []) }
    }

    static func title(_ key: String) -> String {
        key == "untagged" ? String(localized: "No tags") : String(key.dropFirst("tag:".count))
    }

    /// Repeated display rows still represent one file for opening, copying and deleting.
    static func uniqueRows(_ rows: [Int], path: (Int) -> String?) -> [Int] {
        var seen: Set<String> = []
        return rows.filter { row in path(row).map { seen.insert($0).inserted } ?? false }
    }
}
