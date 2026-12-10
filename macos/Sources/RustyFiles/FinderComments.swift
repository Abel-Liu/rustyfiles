import Foundation
import Darwin

enum FinderComments {
    /// Finder stores its comment as a property-list string, even before Spotlight indexes it.
    /// Extended attributes touch the disk: call this off the window's thread.
    static func read(_ path: String) -> String? {
        let attribute = "com.apple.metadata:kMDItemFinderComment"
        let size = getxattr(path, attribute, nil, 0, 0, 0)
        guard size > 0, size <= 1_048_576 else { return nil }
        var bytes = [UInt8](repeating: 0, count: size)
        let count = bytes.withUnsafeMutableBytes { buffer in
            getxattr(path, attribute, buffer.baseAddress, buffer.count, 0, 0)
        }
        guard count > 0, count <= size else { return nil }
        return (try? PropertyListSerialization.propertyList(from: Data(bytes.prefix(count)), options: [], format: nil)) as? String
    }
}
