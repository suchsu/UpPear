// Added for UpPear 1.3: user-managed application locations.
//
// The scanner has always been limited to /Applications and ~/Applications.
// Vendors ship app managers, test builds and portable copies elsewhere, so the
// list of places UpPear reads is now data, not code. Both a whole directory and
// a single .app bundle can be registered; nothing here knows about any app.
import Foundation

public struct AppLocationEntry: Codable, Identifiable, Sendable, Hashable {
    public enum Kind: String, Codable, Sendable, CaseIterable {
        case directory, bundle

        public var title: String {
            switch self {
            case .directory: L10n.text("AppLocation.a5a8a403", "应用目录")
            case .bundle: L10n.text("AppLocation.0cd759e2", "单个应用")
            }
        }
    }

    public var id: String
    public var path: String
    public var kind: Kind
    public var isEnabled: Bool

    public init(path: String, kind: Kind, isEnabled: Bool = true) {
        self.id = UUID().uuidString
        self.path = path
        self.kind = kind
        self.isEnabled = isEnabled
    }

    public var url: URL {
        URL(fileURLWithPath: (path as NSString).expandingTildeInPath)
    }

    public var exists: Bool {
        FileManager.default.fileExists(atPath: url.path)
    }

    /// A bundle entry that no longer points at an .app is reported instead of
    /// being read as a directory of unrelated executables.
    public var isValid: Bool {
        switch kind {
        case .directory: exists
        case .bundle: exists && url.pathExtension.lowercased() == "app"
        }
    }

    public func resolvedURL() -> URL {
        url.resolvingSymlinksInPath().standardizedFileURL
    }
}

public enum AppLocationPolicy {
    /// Rejects duplicates after symlink/standardisation so the same bundle is
    /// never listed twice, without comparing user-visible paths.
    public static func sanitized(_ entries: [AppLocationEntry], defaults: [URL]) -> [AppLocationEntry] {
        var seen = Set(defaults.map { $0.resolvingSymlinksInPath().standardizedFileURL.path })
        var result: [AppLocationEntry] = []
        for entry in entries {
            let resolved = entry.resolvedURL().path
            guard !resolved.isEmpty, seen.insert(resolved).inserted else { continue }
            result.append(entry)
        }
        return result
    }

    public static func warnings(for entries: [AppLocationEntry]) -> [String] {
        entries.filter { $0.isEnabled }.compactMap { entry in
            if !entry.exists { return L10n.text("AppLocation.9ba7dc3b", "无法读取自定义位置：%1$@（路径不存在）", entry.path) }
            if !entry.isValid { return L10n.text("AppLocation.2ef2be01", "无法读取自定义位置：%1$@（不是 .app 应用包）", entry.path) }
            return nil
        }
    }
}
