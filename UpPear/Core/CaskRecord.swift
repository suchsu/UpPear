import Foundation

/// Inventory belongs to the installation, even when a different provider
/// supplies the effective update. Only the scan result is persisted, never
/// permission to write a receipt.
struct CaskRecord: Codable, Equatable, Sendable {
    enum Status: String, Codable, Sendable {
        case current, ready, offline, customTap, pinned, ownership, layout, identity
        var explanation: String {
            switch self {
            case .current: ""
            case .ready: L10n.text("CaskRecord.description", "只同步 Homebrew 安装记录，不会重装或降级应用。")
            case .offline: L10n.text("CaskRecord.offline", "暂时查不到 Homebrew 为这台 Mac 提供的应用版本，请稍后重试。")
            case .customTap: L10n.text("CaskRecord.customTap", "无法确认第三方软件源提供的版本或安装方式，暂时无法同步记录。")
            case .pinned: L10n.text("HomebrewUpdateChecker.6dac47c0", "此软件包已固定版本，UpPear 不会替你解除固定。")
            case .ownership: L10n.text("CaskRecord.ownership", "无法确认此应用仅归属于一个 Cask。")
            case .layout: L10n.text("CaskRecord.layout", "无法安全同步此安装布局，请使用 Homebrew 核对记录。")
            case .identity: L10n.text("CaskRecord.identity", "无法核实应用签名或安装位置。")
            }
        }
    }

    let name: String
    let installed: String
    let available: String?
    let build: String?
    var status: Status
    var packageFile: String?
    var tapRevision: String?

    // Only the complete Cask version may become a record. Comparing the app
    // release with the Cask is the user's decision, independent of ordering
    // between the previous Homebrew receipt and the new Cask definition.
    static func advances(_ target: String, from previous: String) -> Bool {
        guard target != previous, target.utf8.count <= 128,
              target.wholeMatch(of: /[0-9][0-9A-Za-z._,+-]*/) != nil,
              !target.contains("..") else { return false }
        let old = CaskVersion(previous), new = CaskVersion(target)
        if old != new { return old < new }
        // CaskVersion intentionally ignores comma-delimited builds.
        func components(_ text: String) -> [String]? {
            guard let m = text.wholeMatch(of: /([0-9]+(?:\.[0-9]+)*)[,+_]([0-9]+)/) else { return nil }
            return [String(m.1), String(m.2)]
        }
        guard let a = components(previous), let b = components(target), a[0] == b[0] else { return false }
        return CaskCatalog.compare(a[1], b[1]) == .orderedAscending
    }

    // Accept numeric releases and known build delimiters only. A trailing
    // commit hash identifies a build, but never determines ordering.
    static func isBehind(_ receipt: String, app: AppInfo) -> Bool {
        let version = app.appVersion
        guard CaskCatalog.numeric(version), receipt.utf8.count <= 128,
              receipt != app.appBuildNumber, receipt != version,
              let match = receipt.wholeMatch(of: /([0-9]+(?:\.[0-9]+)*)(?:[,+_]([0-9]+))?(?:-[0-9a-fA-F]{7,40})?/),
              CaskCatalog.numeric(String(match.1)) else { return false }
        let recorded = String(match.1)
        if let build = app.appBuildNumber {
            if recorded == version + "." + build || version == recorded + "." + build { return false }
            if let suffix = match.2, version == recorded + "." + suffix { return false }
        }
        // Don't infer ordering between a standalone build and a marketing release.
        let calendarLike = { (v: String) in (v.split(separator: ".").first?.count ?? 0) >= 4 }
        guard recorded.contains(".") == version.contains("."),
              calendarLike(recorded) == calendarLike(version) else { return false }
        let order = CaskCatalog.compare(recorded, version)
        if order == .orderedSame, let old = match.2, let build = app.appBuildNumber,
           CaskCatalog.numeric(build), !build.contains(".") {
            return CaskCatalog.compare(String(old), build) == .orderedAscending
        }
        return order == .orderedAscending
    }

    // Some Casks publish release.build-hash while the bundle repeats
    // the marketing release as its build. The download identifier alone
    // is neither proof of a new app release nor authority to sync.
    static func hashedRelease(_ raw: String) -> String? {
        guard raw.utf8.count <= 128,
              let match = raw.wholeMatch(of: /([0-9]+\.[0-9]+\.[0-9]+)\.[0-9]{4,}-[0-9a-fA-F]{7,40}/)
        else { return nil }
        return String(match.1)
    }

    static func matches(_ definition: String, version: String, build: String, apiBuild: String?) -> Bool {
        guard CaskCatalog.numeric(version), CaskCatalog.numeric(build),
              apiBuild == nil || apiBuild == build else { return false }
        if hashedRelease(definition) == version {
            let components = definition.split(separator: "-")[0]
            return build == version || components == version + "." + build
        }
        if definition == version { return apiBuild == build }
        return [",", ".", "+", "_"].contains { definition == version + $0 + build }
    }

    // PKG casks have no app symlink. Require one simple installer plus a matching
    // uninstall ID, bundle ID, application path and independent macOS receipt.
    static func packageMatches(_ filename: String, artifacts: [[String: Any]], app: AppInfo) -> Bool {
        let id = app.bundleIdentifier + "-pkg"
        guard id.wholeMatch(of: /[A-Za-z0-9][A-Za-z0-9.-]+/) != nil,
              filename.hasSuffix(".pkg"), !filename.contains("/"),
              app.path.deletingLastPathComponent().path == "/Applications",
              app.path.deletingPathExtension().lastPathComponent.caseInsensitiveCompare(String(filename.dropLast(4))) == .orderedSame,
              artifacts.filter({ $0["uninstall"] != nil }).count == 1,
              let rules = artifacts.compactMap({ $0["uninstall"] as? [[String: Any]] }).first,
              rules.count == 1, rules[0]["quit"] as? String == app.bundleIdentifier,
              rules[0]["pkgutil"] as? String == id, let build = app.appBuildNumber, build != app.appVersion,
              let data = try? Data(contentsOf: URL(fileURLWithPath: "/private/var/db/receipts/" + id + ".plist")),
              let receipt = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
              receipt["PackageIdentifier"] as? String == id, receipt["PackageVersion"] as? String == build,
              receipt["InstallPrefixPath"] as? String == "Applications" else { return false }
        return true
    }

    static func inspect(_ package: InstalledPackage, available: String?, api: [String: Any]?) -> Self? {
        guard package.isCask, let app = package.app else { return nil }
        let build = api?["bundle_version"] as? String
        var packageFile: String?
        var tapRevision: String?
        func result(_ status: Status) -> Self {
            Self(name: package.name, installed: package.version, available: available, build: build, status: status, packageFile: packageFile, tapRevision: tapRevision)
        }
        guard isBehind(package.version, app: app) else { return result(.current) }
        if let available, !advances(available, from: package.version) { return result(.current) }
        guard let available else { return result(package.isCustomTap ? .customTap : .offline) }
        guard !package.isPinned else { return result(.pinned) }
        if package.isCustomTap {
            guard let revision = package.localCaskRevision(target: available) else { return result(.customTap) }
            tapRevision = revision
        } else {
            guard let api else { return result(.offline) }
            guard package.tap == "homebrew/cask", api["token"] as? String == package.name,
                  api["tap"] as? String == package.tap,
                  ActionResolver.validCaskToken(package.name) else { return result(.ownership) }
            guard let artifacts = api["artifacts"] as? [[String: Any]] else { return result(.layout) }
            if artifacts.contains(where: { $0["pkg"] != nil }) {
                guard api["auto_updates"] as? Bool == true, artifacts.filter({ $0["pkg"] != nil }).count == 1,
                      artifacts.allSatisfy({ $0.count == 1 && Set($0.keys).isSubset(of: ["pkg", "uninstall", "zap"]) }),
                      let files = artifacts.compactMap({ $0["pkg"] as? [String] }).first, files.count == 1,
                      packageMatches(files[0], artifacts: artifacts, app: app) else { return result(.layout) }
                packageFile = files[0]
            } else {
                guard artifacts.filter({ $0["app"] != nil }).count == 1,
                      artifacts.compactMap({ $0["app"] as? [String] }) == [[app.path.lastPathComponent]],
                      artifacts.allSatisfy({ Set($0.keys).isSubset(of: ["app","target","binary","uninstall","zap"]) }),
                      let artifact = artifacts.first(where: { $0["app"] != nil }),
                      (artifact["target"] as? String ?? "/Applications/" + app.path.lastPathComponent) == app.path.path
                else { return result(.layout) }
            }
        }
        let owners = CaskReceiptTicket.owners(of: app, brew: package.brewExecutable)
        guard owners.count == 1, owners[0].brewExecutable == package.brewExecutable,
              owners[0].name == package.name, owners[0].version == package.version else { return result(.ownership) }
        guard let ticket = CaskReceiptSync.manualTicket(package, target: available, packageFile: packageFile, tapRevision: tapRevision)
        else { return result(.layout) }
        guard ticket.confirmed() == ticket else { return result(.identity) }
        return result(.ready)
    }
}

extension UpdateRecord {
    var needsReceiptSync: Bool {
        receiptHidden != true && state != .skipped && caskRecord.map { $0.status != .current } == true
    }
}
