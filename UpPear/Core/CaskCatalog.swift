import Foundation

/// A catalogue reference never grants package ownership or a brew executable.
struct CaskReference: Codable, Sendable {
    let fetchedAt: Date
    let token: String
    let destination: String
    let version: String
    let build: String?
}

struct CaskPlatform: Sendable {
    let major: Int
    let arm: Bool

    static var current: Self {
        #if arch(arm64)
        let arm = true
        #else
        let arm = false
        #endif
        return Self(major: ProcessInfo.processInfo.operatingSystemVersion.majorVersion, arm: arm)
    }

    var tag: String? {
        let releases = [14: "sonoma", 15: "sequoia", 26: "tahoe", 27: "golden_gate"]
        return releases[major].map { (arm ? "arm64_" : "") + $0 }
    }

    func supports(_ row: [String: Any]) -> Bool {
        guard let tag, let platforms = row["supported_platforms"] as? [String], platforms.contains(tag) else { return false }
        if let dependencies = row["depends_on"] as? [String: Any] {
            if let arch = dependencies["arch"] as? [[String: Any]],
               !arch.contains(where: { $0["type"] as? String == (arm ? "arm" : "intel") && $0["bits"] as? Int == 64 }) {
                return false
            }
            if let os = dependencies["macos"] as? [String: [String]] {
                for (op, values) in os {
                    let versions = values.compactMap(Int.init)
                    guard versions.count == values.count else { return false }
                    switch op {
                    case ">=": guard let minimum = versions.first, major >= minimum else { return false }
                    case "==": guard versions.contains(major) else { return false }
                    default: return false
                    }
                }
            }
        }
        return true
    }
}

/// Keep the full public directory local. No list of installed apps leaves
/// the Mac. Ignore stale, corrupt or future-dated files and replace atomically.
struct CaskCatalogCache: Sendable {
    static let standard = Self(file: URL.cachesDirectory.appendingPathComponent("UpPear/cask.json"))
    static let lifetime: TimeInterval = 24 * 60 * 60
    let file: URL

    var updatedAt: Date? {
        (try? FileManager.default.attributesOfItem(atPath: file.path))?[.modificationDate] as? Date
    }

    static func isFresh(_ date: Date, now: Date = Date()) -> Bool {
        (0..<lifetime).contains(now.timeIntervalSince(date))
    }

    // A concurrent opt-out must win even during an atomic replacement.
    private static let lock = NSLock()

    func clear() throws {
        Self.lock.lock()
        defer { Self.lock.unlock() }
        if FileManager.default.fileExists(atPath: file.path) { try FileManager.default.removeItem(at: file) }
    }

    func save(_ data: Data) throws {
        Self.lock.lock()
        defer { Self.lock.unlock() }
        try Task.checkCancellation()
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: file, options: .atomic)
    }
}

enum CaskCatalog {
    private static let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.urlCache = nil
        return URLSession(configuration: config)
    }()
    static let network = NetworkClient(maxBytes: 48_000_000, session: session)
    static let url = URL(string: "https://formulae.brew.sh/api/cask.json")!

    struct Result: Sendable {
        var references: [String: UpdateRecord] = [:]
        var warnings: [String] = []
    }

    /// A directory-only refresh may follow a manual installation or update.
    /// Re-read the apps without sending identity data to any provider.
    static func refresh(_ candidates: [AppInfo], client: any HTTPClient, cache: CaskCatalogCache) async -> Result {
        let current = candidates.compactMap { original -> AppInfo? in
            guard let info = AppScanner.getAppInfo(atPath: original.path),
                  info.bundleIdentifier == original.bundleIdentifier else { return nil }
            let fresh = SourceDiscovery.identify(info)
            guard fresh.teamIdentifier == original.teamIdentifier else { return nil }
            return fresh
        }
        return await lookup(current, client: client, cache: cache, forceRefresh: true)
    }

    static func lookup(_ apps: [AppInfo], platform: CaskPlatform = .current,
                       client: any HTTPClient = network, cache: CaskCatalogCache? = nil,
                       forceRefresh: Bool = false) async -> Result {
        let eligible = apps.filter {
            !$0.bundleIdentifier.isEmpty && !$0.wrapped && !$0.isAppStore && !$0.isSetapp &&
            $0.feedURL == nil && VendorUpdateSource(app: $0) == nil && numeric($0.appVersion)
        }
        guard !eligible.isEmpty || forceRefresh else { return Result() }
        guard let tag = platform.tag else { return Result(warnings: [L10n.text("CaskCatalog.ccb13b1a", "当前系统没有已核实的 Cask 平台标识，保留手动检查。")]) }
        do {
            try Task.checkCancellation()
            let rows: [[String: Any]]
            let fetchedAt: Date
            var download: Data?
            if !forceRefresh, let cache, let date = cache.updatedAt, CaskCatalogCache.isFresh(date),
               let data = try? Data(contentsOf: cache.file, options: .mappedIfSafe), let parsed = try? parse(data) {
                rows = parsed
                fetchedAt = date
            } else {
                let request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 30)
                let data = try await client.fetch(request)
                try Task.checkCancellation()
                rows = try parse(data)
                fetchedAt = Date()
                download = data
            }
            let byName = Dictionary(grouping: eligible, by: { $0.path.lastPathComponent })
            var matches: [String: [UpdateRecord]] = [:]
            var ambiguous: Set<String> = []
            for raw in rows {
                try Task.checkCancellation()
                let row = try HomebrewUpdateChecker.mergePlatformVariation(raw, tag: tag)
                guard row["disabled"] as? Bool == false, row["tap"] as? String == "homebrew/cask",
                      let artifacts = row["artifacts"] as? [[String: Any]] else { continue }
                let bundles = artifacts.filter { $0["app"] != nil }
                guard bundles.count == 1, let artifact = bundles.first,
                      let appSource = (artifact["app"] as? [Any])?.first as? String,
                      appSource.hasSuffix(".app"), !appSource.components(separatedBy: "/").contains(".."),
                      let path = artifact["target"] as? String, path.hasPrefix("/Applications/"),
                      let candidates = byName[URL(fileURLWithPath: path).lastPathComponent],
                      platform.supports(row) else { continue }
                let ids = quitIDs(artifacts)
                for app in candidates {
                    // A second channel with the same target but no identity
                    // evidence cannot be distinguished from this installation.
                    if ids.isEmpty { ambiguous.insert(app.id); continue }
                    guard ids.contains(app.bundleIdentifier) else { continue }
                    guard ids.count == 1, let record = reference(app, row: row, path: path, fetchedAt: fetchedAt) else {
                        ambiguous.insert(app.id); continue
                    }
                    matches[app.id, default: []].append(record)
                }
            }
            try Task.checkCancellation()
            if let download { try cache?.save(download) }
            var result = Result()
            for (id, records) in matches where records.count == 1 && !ambiguous.contains(id) {
                result.references[id] = records.first
            }
            return result
        } catch {
            return Result(warnings: [L10n.text("CaskCatalog.63442661", "无法读取 Homebrew Cask 目录，已保留手动检查。%1$@", error.localizedDescription)])
        }
    }

    private static func parse(_ data: Data) throws -> [[String: Any]] {
        guard data.count <= 48_000_000,
              let rows = try JSONSerialization.jsonObject(with: data) as? [[String: Any]],
              !rows.isEmpty, rows.allSatisfy({ $0["token"] is String && $0["version"] is String &&
                  $0["artifacts"] is [Any] && $0["supported_platforms"] is [String] && $0["tap"] is String })
        else { throw CheckError.invalidResponse }
        return rows
    }

    private static func quitIDs(_ artifacts: [[String: Any]]) -> Set<String> {
        var ids: Set<String> = []
        for artifact in artifacts {
            for step in artifact["uninstall"] as? [[String: Any]] ?? [] {
                if let id = step["quit"] as? String { ids.insert(id) }
                if let list = step["quit"] as? [String] { ids.formUnion(list) }
            }
        }
        return ids
    }

    static func numeric(_ value: String) -> Bool {
        value.utf8.count <= 64 && value.wholeMatch(of: /[0-9]+(?:\.[0-9]+){0,5}/) != nil
    }

    static func compare(_ lhs: String, _ rhs: String) -> ComparisonResult {
        let left = lhs.components(separatedBy: ".")
        let right = rhs.components(separatedBy: ".")
        for i in 0..<max(left.count, right.count) {
            let a = i < left.count ? left[i] : "0"
            let b = i < right.count ? right[i] : "0"
            let order = a.compare(b, options: .numeric)
            if order != .orderedSame { return order }
        }
        return .orderedSame
    }

    private static func reference(_ app: AppInfo, row: [String: Any], path: String, fetchedAt: Date) -> UpdateRecord? {
        guard let token = row["token"] as? String, ActionResolver.validCaskToken(token),
              !token.contains("@"), row["deprecated"] as? Bool != true,
              !HomebrewUpdateChecker.isRetiredCask(token, source: .homebrewCask),
              let version = row["version"] as? String, numeric(version),
              let site = row["homepage"] as? String, let homepage = URL(string: site),
              homepage.scheme == "https", homepage.host != nil, homepage.user == nil,
              path == "/Applications/" + app.path.lastPathComponent else { return nil }

        let bundleSuffix = app.bundleIdentifier.split(separator: ".").dropFirst().joined(separator: ".")
        let identity = [app.appName, bundleSuffix, app.path.lastPathComponent, token].joined(separator: " ").lowercased()
        guard !identity.contains(/(?:^|[. @_-])(?:alpha|beta|dev|nightly|canary|preview|insiders|rc|test|experimental)(?:[. @_-]|$)|测试版|预览版/) else { return nil }
        let regional = /(?:^|[. @_-])(?:cn|china|global|intl|international)(?:[. @_-]|$)|国内版|国际版/
        let localRegion = [app.appName, app.path.lastPathComponent].joined(separator: " ").lowercased()
        if token.contains(regional) || localRegion.contains(regional) { return nil }
        let short = row["bundle_short_version"] as? String
        guard short == nil || short == version else { return nil }
        let build = row["bundle_version"] as? String
        guard build.map(numeric) ?? true else { return nil }
        // Only compare dotted release versions. Comma suffixes can be build
        // numbers, dates or opaque URL fragments. Never order them blindly.
        // A calendar release or monotonically increasing build number
        // cannot safely be compared to a short marketing version.
        let calendarLike = { (value: String) in (value.split(separator: ".").first?.count ?? 0) >= 4 }
        guard calendarLike(version) == calendarLike(app.appVersion) else { return nil }
        let order = compare(version, app.appVersion)
        var newer = order == .orderedDescending
        if order == .orderedSame, let build {
            guard let installed = app.appBuildNumber, numeric(installed) else { return nil }
            newer = compare(build, installed) == .orderedDescending
        }
        var record = UpdateRecord(app: app, source: .caskReference, state: newer ? .updateAvailable : .current,
            detail: L10n.text("CaskCatalog.e5a2a471", "版本参考：Homebrew Cask"), availableVersion: version, availableBuild: build, homepage: homepage)
        record.caskReference = CaskReference(fetchedAt: fetchedAt, token: token, destination: path, version: version, build: build)
        return record
    }
}
