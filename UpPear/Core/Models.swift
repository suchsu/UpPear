// UpPear models, 2026. The app/version vocabulary follows Pearcleaner's updater.
import Foundation

public enum UpdateSource: String, Codable, CaseIterable, Sendable {
    case appStore, caskReference, homebrewCask, homebrewFormula, sparkle, microsoftAutoUpdate, popClip, github, electron, steam, vendor, custom, unsupported

    public var title: String {
        switch self {
        case .appStore: "App Store"
        case .caskReference: L10n.text("Models.b7b8d702", "手动安装")
        case .homebrewCask: "Homebrew Cask"
        case .homebrewFormula: "Homebrew Formula"
        case .sparkle: "Sparkle"
        case .microsoftAutoUpdate: "Microsoft AutoUpdate"
        case .popClip: L10n.text("Models.828c6ec4", "PopClip 扩展")
        case .github: "GitHub Releases"
        case .electron: L10n.text("Models.6faa391b", "Electron 更新源")
        case .steam: "Steam"
        case .vendor: L10n.text("Models.997f188a", "厂商官网")
        case .custom: L10n.text("Models.df0a8712", "自定义来源")
        case .unsupported: L10n.text("Models.097af6d5", "其他应用")
        }
    }
}

public enum CheckState: String, Codable, Sendable {
    case updateAvailable, current, failed, unsupported, skipped, versionSkipped, incompatible, unverified, managed
    public var title: String {
        switch self {
        case .updateAvailable: L10n.text("Models.8cb47e4a", "有更新")
        case .current: L10n.text("Models.2e324e42", "未发现更新")
        case .failed: L10n.text("Models.4f6f0625", "检查失败")
        case .unsupported: L10n.text("Models.f14278cc", "无法自动检查")
        case .skipped: L10n.text("Models.c9bb70bc", "已忽略")
        case .versionSkipped: L10n.text("Models.71e95b28", "已跳过")
        case .incompatible: L10n.text("Models.4ae9eb28", "不兼容")
        case .unverified: L10n.text("Models.c4384d9d", "版本待确认")
        case .managed: L10n.text("Models.7e6fbfb9", "由来源管理")
        }
    }
}

public enum UpdateTargetKind: String, Codable, Sendable {
    case application, extensionBundle, package
}

public struct AppInfo: Identifiable, Hashable, Codable, Sendable {
    public var id: String { path.standardizedFileURL.path }
    public let path: URL
    public let bundlePath: URL
    public let bundleIdentifier: String
    public let appName: String
    public let appVersion: String
    public let appBuildNumber: String?
    public let wrapped: Bool
    public let isAppStore: Bool
    public let adamID: UInt64?
    public let feedURL: URL?
    public let isSetapp: Bool
    public var installationFileID: String?
    public var teamIdentifier: String?

    public init(path: URL, bundlePath: URL? = nil, bundleIdentifier: String,
                appName: String, appVersion: String, appBuildNumber: String? = nil,
                wrapped: Bool = false, isAppStore: Bool = false, adamID: UInt64? = nil,
                feedURL: URL? = nil, isSetapp: Bool = false) {
        self.path = path
        self.bundlePath = bundlePath ?? path
        self.bundleIdentifier = bundleIdentifier
        self.appName = appName
        self.appVersion = appVersion
        self.appBuildNumber = appBuildNumber
        self.wrapped = wrapped
        self.isAppStore = isAppStore
        self.adamID = adamID
        self.feedURL = feedURL
        self.isSetapp = isSetapp
    }
}

public struct UpdateRecord: Identifiable, Codable, Sendable {
    public let id: String
    public let name: String
    public let installedVersion: String
    public let installedBuild: String?
    public var availableVersion: String?
    public var availableBuild: String?
    public let app: AppInfo?
    public let source: UpdateSource
    public var state: CheckState
    public var detail: String
    public var releaseNotes: String?
    public var releaseNotesURL: URL?
    public var releaseDate: String?
    public var foundInRegion: String?
    public var adamID: UInt64?
    var sparkleInformationOnly: Bool?
    public var isPreRelease: Bool
    public var packageName: String?
    public var brewExecutable: URL?
    public var isPinned: Bool
    public var homepage: URL?
    // Added for UpPear 1.1. Optional fields keep 1.0 snapshots readable.
    public var microsoft: MicrosoftUpdateInfo?
    public var popClip: PopClipUpdateInfo?
    public var github: GitHubUpdateInfo?
    public var electron: ElectronUpdateInfo?
    public var steam: SteamUpdateInfo?
    public var appStoreMac: AppStoreMacAvailability?
    public var appStoreQuery: AppStoreQueryInfo?
    // Added for UpPear 1.3. Optional so older snapshots stay readable.
    public var custom: CustomSourceInfo?
    public var managedComponents: [AppInfo]?
    var caskRecord: CaskRecord?
    var receiptHidden: Bool?
    var caskReference: CaskReference?
    // A shared cask may also install an app whose effective source is Sparkle.
    // Preserve that conflict across merging and snapshot reloads.
    var excludedCasks: [String]?
    // One level of original probe results, before automatic resolution or skips.
    var channelCandidates: [UpdateRecord]?
    public var statusTitle: String {
        if source == .appStore, [.failed, .unverified].contains(state), let issue = appStoreQuery?.issue { return issue.title }
        if state == .managed { return L10n.text("Models.88d4d5f9", "由 %1$@ 管理", source.title) }
        if state == .current, source == .steam { return L10n.text("Models.6b60dc7f", "Mac 未发现更新") }
        if state == .unverified, source == .steam, steam?.installationConfirmed == false { return L10n.text("Models.dd5b6aeb", "未确认安装") }
        if source == .appStore, app?.wrapped == true {
            if state == .incompatible, appStoreMac?.status == .unavailable { return L10n.text("Models.2a0b23b9", "Mac 不可安装") }
            if state == .unverified { return L10n.text("Models.1e7a474b", "版本信息不足") }
        }
        if source == .appStore, state == .failed { return L10n.text("Models.bf4cedf7", "查询失败") }
        if source == .custom, state == .unverified, custom?.probeKind == CustomProbeKind.none { return L10n.text("Models.cadd9278", "仅提供更新入口") }
        if source == .custom, state == .failed { return L10n.text("Models.fcb4bf8f", "规则检查失败") }
        return state.title
    }
    public var targetKind: UpdateTargetKind {
        source == .popClip ? .extensionBundle : (app == nil ? .package : .application)
    }

    public init(app: AppInfo?, source: UpdateSource, state: CheckState, detail: String,
                id: String? = nil, name: String? = nil, installedVersion: String? = nil,
                availableVersion: String? = nil, availableBuild: String? = nil,
                releaseNotes: String? = nil, releaseNotesURL: URL? = nil,
                releaseDate: String? = nil, foundInRegion: String? = nil,
                adamID: UInt64? = nil, isPreRelease: Bool = false,
                packageName: String? = nil, brewExecutable: URL? = nil,
                isPinned: Bool = false, homepage: URL? = nil) {
        self.app = app
        self.id = id ?? app?.id ?? "\(source.rawValue):\(packageName ?? name ?? "unknown")"
        self.name = name ?? app?.appName ?? packageName ?? L10n.text("Models.544fb68d", "未知应用")
        self.installedVersion = installedVersion ?? app?.appVersion ?? ""
        self.installedBuild = app?.appBuildNumber
        self.source = source
        self.state = state
        self.detail = detail
        self.availableVersion = availableVersion
        self.availableBuild = availableBuild
        self.releaseNotes = releaseNotes
        self.releaseNotesURL = releaseNotesURL
        self.releaseDate = releaseDate
        self.foundInRegion = foundInRegion
        self.adamID = adamID ?? app?.adamID
        self.isPreRelease = isPreRelease
        self.packageName = packageName
        self.brewExecutable = brewExecutable
        self.isPinned = isPinned
        self.homepage = homepage
    }
}

extension UpdateRecord {
    var canConfigureChannel: Bool {
        guard let app, !app.isAppStore, !app.isSetapp, !app.wrapped,
              !app.bundleIdentifier.isEmpty, state != .skipped else { return false }
        switch source {
        case .homebrewCask, .sparkle, .github, .electron, .vendor, .custom, .unsupported, .caskReference:
            return true
        default: return false
        }
    }

    var channelIdentity: String {
        [id, app?.bundleIdentifier ?? "", app?.teamIdentifier ?? ""].map { "\($0.utf8.count):\($0)" }.joined()
    }

    // SwiftUI can retain a moved lazy row (including its Menu and action)
    // when only the installation identity survives a change of section.
    // Keep the durable id for preferences, and use a presentation id for rows.
    struct RowID: Hashable {
        let installation: String
        let channel: String
        let version: String?
        let build: String?
        let state: CheckState
        let informationOnly: Bool
    }

    var rowID: RowID {
        RowID(installation: channelIdentity, channel: channelID, version: availableVersion,
              build: availableBuild, state: state, informationOnly: sparkleInformationOnly == true)
    }

    var channelID: String {
        switch source {
        case .custom: return "custom:" + (custom?.ruleID ?? "")
        case .github: return "github:" + (github?.binding.repository.slug.lowercased() ?? "")
        case .homebrewCask: return "cask:" + (packageName ?? "")
        default: return source.rawValue
        }
    }

    var channelTitle: String {
        if let custom { return custom.ruleName }
        if let github { return "GitHub · " + github.binding.repository.slug }
        return source.title
    }

    var isAvailableChannel: Bool {
        guard canConfigureChannel, state == .current || state == .updateAvailable else { return false }
        switch source {
        case .homebrewCask:
            return !isPinned && brewExecutable != nil && packageName.map(ActionResolver.validPackageName) == true
        case .sparkle: return app?.feedURL != nil
        case .github: return github?.assetName != nil
        case .custom: return custom != nil
        case .vendor, .electron: return true
        default: return false
        }
    }

    func choosing(channel: String?) -> Self {
        guard let channel, canConfigureChannel, let app else { return self }
        let candidates = channelCandidates ?? [self]
        var result: Self
        if let candidate = candidates.first(where: { $0.channelID == channel }) {
            // A failed explicit choice stays failed. Never install from a different source.
            result = candidate
        } else {
            result = UpdateRecord(app: app, source: .unsupported, state: .unverified,
                                  detail: L10n.text("Models.9ee75ea6", "所选渠道已不可用，请重新选择或恢复自动选择。"))
        }
        result.channelCandidates = candidates
        result.caskRecord = caskRecord ?? candidates.compactMap(\.caskRecord).first
        result.managedComponents = managedComponents
        let excluded = candidates.compactMap { candidate -> String? in
            guard candidate.source == .homebrewCask, candidate.channelID != result.channelID else { return nil }
            return candidate.packageName
        }
        result.excludedCasks = excluded.isEmpty ? nil : excluded
        return result
    }
}

public struct CheckOptions: Sendable {
    public var primaryRegion: String
    public var includePreReleases: Bool
    public var matchManualCasks = true
    var catalogCache = CaskCatalogCache.standard
    public var includeFormulae: Bool
    public var ignoredIDs: Set<String>
    public var githubBindings: [GitHubSourceBinding] = []
    // Added for UpPear 1.3. Both are user configuration, never app knowledge.
    public var customRules: [CustomSourceRule] = []
    public var appLocations: [AppLocationEntry] = []
    public init(primaryRegion: String = "CN", includePreReleases: Bool = false,
                includeFormulae: Bool = true, ignoredIDs: Set<String> = []) {
        self.primaryRegion = primaryRegion
        self.includePreReleases = includePreReleases
        self.includeFormulae = includeFormulae
        self.ignoredIDs = ignoredIDs
    }
}

public struct ScanSnapshot: Codable, Sendable {
    // Refresh inventories made before PKG casks were associated with bundles.
    // 6: added custom-source records and user-managed scan locations.
    // 7: refresh QQ and QwenWorkCN using their official update sources.
    // 8: recognize the international QwenWork desktop app.
    // 9: resolve embedded components and reference-only Cask matches.
    // 10: retain update candidates for channel selection and Cask exclusions.
    // 12: independent Cask inventory and localized diagnostics.
    // 15: re-scan standalone WeChat using the complete release and build.
    public static let currentSchemaVersion = 15
    public let schemaVersion: Int?
    public let completedAt: Date
    public var records: [UpdateRecord]
    public var warnings: [String]
    var catalogWarnings: [String]?
    var language: String?

    mutating func replaceCatalogWarnings(_ values: [String]) {
        // Catalog diagnostics are appended as the final group by the engine.
        if let previous = catalogWarnings, warnings.suffix(previous.count).elementsEqual(previous) {
            warnings.removeLast(previous.count)
        }
        catalogWarnings = values
        warnings += values
    }
    public var updateCount: Int { records.filter { $0.state == .updateAvailable }.count }
    public var failureCount: Int { records.filter { $0.state == .failed }.count }
    public init(completedAt: Date = Date(), records: [UpdateRecord], warnings: [String] = []) {
        self.schemaVersion = Self.currentSchemaVersion
        self.language = L10n.language
        self.completedAt = completedAt
        self.records = records
        self.warnings = warnings
    }
}

public struct ScanProgress: Sendable {
    public let message: String
    public let completed: Int
    public let total: Int
    public init(_ message: String, completed: Int = 0, total: Int = 0) {
        self.message = message
        self.completed = completed
        self.total = total
    }
}
