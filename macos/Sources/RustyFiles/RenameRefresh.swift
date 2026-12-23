/// A watch event can restart a listing while the old row is still on screen.
struct RenameRefresh: Sendable {
    let oldName: String
    let newName: String

    func selection(afterSelecting names: [String]) -> [String] {
        names == [oldName] || names.isEmpty ? [newName] : names
    }

    func needsRetry(contains: (String) -> Bool) -> Bool {
        !contains(newName) && contains(oldName)
    }
}
