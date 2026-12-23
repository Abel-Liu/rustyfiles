// swiftc Sources/RustyFiles/RenameRefresh.swift Tests/RenameRefreshTests.swift -o /tmp/rename-refresh && /tmp/rename-refresh
@main
struct RenameRefreshTests {
    static func main() {
        let rename = RenameRefresh(oldName: "a.txt", newName: "A.txt")
        precondition(rename.selection(afterSelecting: ["a.txt"]) == ["A.txt"])
        precondition(rename.selection(afterSelecting: []) == ["A.txt"])
        precondition(rename.selection(afterSelecting: ["other"]) == ["other"])
        precondition(rename.needsRetry(contains: ["a.txt"].contains))
        precondition(!rename.needsRetry(contains: ["A.txt"].contains))
        precondition(!rename.needsRetry(contains: ["a.txt", "A.txt"].contains))
        precondition(!rename.needsRetry(contains: [].contains))
    }
}
