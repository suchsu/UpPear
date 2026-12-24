// Added for UpPear 1.3: user-defined update sources.
//
// Design rule: this file contains no knowledge of any concrete application.
// Everything an app needs is data the user supplies at runtime (identity
// predicates + one declarative version probe + an optional update entry point).
// Adding support for a new app is therefore a configuration change, never a
// code change.
import Foundation

/// How a user rule derives the latest published version.
public enum CustomProbeKind: String, Codable, CaseIterable, Sendable {
    case webpage, json, redirect, appcast, none

    public var title: String {
        switch self {
        case .webpage: L10n.text("CustomSource.2c5b1d6c", "网页版本号")
        case .json: L10n.text("CustomSource.b4d24e73", "JSON 字段")
        case .redirect: L10n.text("CustomSource.a3fed72e", "下载链接跳转")
        case .appcast: "Sparkle appcast"
        case .none: L10n.text("CustomSource.da1c381b", "不检查版本")
        }
    }

    public var guidance: String {
        switch self {
        case .webpage: L10n.text("CustomSource.5ba50b34", "读取页面 HTML，用正则取出官方最新版本号。适合官网下载页、更新日志页。")
        case .json: L10n.text("CustomSource.414270e7", "请求 JSON 接口并按点号路径取值，例如 latest.version、data.0.version。")
        case .redirect: L10n.text("CustomSource.0be92a3f", "对固定的最新版下载链接发起 HEAD 请求，从跳转后的最终地址里取版本号。适合 latest/download 类链接。")
        case .appcast: L10n.text("CustomSource.f4cdc33c", "直接解析 appcast.xml，取其中最高的可用版本。适合已知 Sparkle 源但应用未在 Info.plist 声明的情形。")
        case .none: L10n.text("CustomSource.13d15edb", "只登记更新入口，不判断是否有新版本。")
        }
    }

    public var needsURL: Bool { self != .none }
    public var needsPattern: Bool { self == .webpage || self == .redirect }
    public var needsKeyPath: Bool { self == .json }
}

public struct CustomVersionProbe: Codable, Sendable, Hashable {
    public var kind: CustomProbeKind
    /// Absolute http(s) URL that is read during a check.
    public var url: String
    /// Regular expression; the first capture group, else the whole match, is
    /// read as the version. Empty means a conservative default.
    public var pattern: String
    /// Dotted path into the decoded JSON document (numeric components index arrays).
    public var keyPath: String
    /// Optional User-Agent override for probes that reject the default one.
    public var userAgent: String

    public init(kind: CustomProbeKind = .webpage, url: String = "", pattern: String = "",
                keyPath: String = "", userAgent: String = "") {
        self.kind = kind
        self.url = url
        self.pattern = pattern
        self.keyPath = keyPath
        self.userAgent = userAgent
    }
}

/// One user-owned rule. Matching fields are ANDed; each one may be left empty.
/// Wildcards follow shell globbing (`*`, `?`); a pattern without wildcards is
/// treated as a case-insensitive substring so that short names still work.
public struct CustomSourceRule: Codable, Identifiable, Sendable, Hashable {
    public var id: String
    public var name: String
    public var isEnabled: Bool
    public var bundleIdentifierPattern: String
    public var appNamePattern: String
    public var teamIdentifier: String
    public var installationPath: String
    public var probe: CustomVersionProbe
    /// Opened by the record's action; also the "official page" fallback.
    public var entryURL: String
    public var notes: String
    public var updatedAt: Date

    public init(name: String = "", bundleIdentifierPattern: String = "", appNamePattern: String = "",
                teamIdentifier: String = "", installationPath: String = "",
                probe: CustomVersionProbe = .init(), entryURL: String = "", notes: String = "") {
        self.id = UUID().uuidString
        self.name = name
        self.isEnabled = true
        self.bundleIdentifierPattern = bundleIdentifierPattern
        self.appNamePattern = appNamePattern
        self.teamIdentifier = teamIdentifier
        self.installationPath = installationPath
        self.probe = probe
        self.entryURL = entryURL
        self.notes = notes
        self.updatedAt = Date()
    }

    public var displayName: String {
        name.isEmpty ? (bundleIdentifierPattern.isEmpty ? appNamePattern : bundleIdentifierPattern) : name
    }

    public var identitySummary: String {
        var parts: [String] = []
        if !installationPath.isEmpty { parts.append(L10n.text("CustomSource.77e1ea5c", "路径")) }
        if !bundleIdentifierPattern.isEmpty { parts.append(L10n.text("CustomSource.cefee83a", "标识符 %1$@", bundleIdentifierPattern)) }
        if !appNamePattern.isEmpty { parts.append(L10n.text("CustomSource.040098fa", "名称 %1$@", appNamePattern)) }
        if !teamIdentifier.isEmpty { parts.append(L10n.text("CustomSource.c4c319c0", "签名团队")) }
        return parts.isEmpty ? L10n.text("CustomSource.79456721", "未设置匹配条件") : parts.joined(separator: " · ")
    }

    public var isIdentityComplete: Bool {
        !bundleIdentifierPattern.isEmpty || !appNamePattern.isEmpty
            || !teamIdentifier.isEmpty || !installationPath.isEmpty
    }

    public func matches(_ app: AppInfo) -> Bool {
        guard isIdentityComplete else { return false }
        if !installationPath.isEmpty {
            let target = (installationPath as NSString).expandingTildeInPath
            guard app.path.standardizedFileURL.path == URL(fileURLWithPath: target).standardizedFileURL.path else { return false }
        }
        if !bundleIdentifierPattern.isEmpty,
           !CustomSourceCatalog.textMatches(bundleIdentifierPattern, app.bundleIdentifier) { return false }
        if !appNamePattern.isEmpty,
           !CustomSourceCatalog.textMatches(appNamePattern, app.appName) { return false }
        if !teamIdentifier.isEmpty {
            guard let team = app.teamIdentifier, team.caseInsensitiveCompare(teamIdentifier) == .orderedSame else { return false }
        }
        return true
    }

    /// How much identity evidence this rule carries. Used only to break ties
    /// when several rules match the same app; the most specific rule wins.
    public var specificity: Int {
        var score = 0
        if !installationPath.isEmpty { score += 100 }
        if !teamIdentifier.isEmpty { score += 40 }
        if !bundleIdentifierPattern.isEmpty { score += 30 }
        if !appNamePattern.isEmpty { score += 20 }
        return score
    }
}

public enum CustomSourceError: Error, LocalizedError, Equatable {
    case missingIdentity, invalidURL, invalidPattern, invalidKeyPath

    public var errorDescription: String? {
        switch self {
        case .missingIdentity: L10n.text("CustomSource.1fca2ad5", "至少需要填写应用标识符、应用名称、签名团队或安装路径之一。")
        case .invalidURL: L10n.text("CustomSource.27b99bfb", "请填写完整的 http(s) 地址。")
        case .invalidPattern: L10n.text("CustomSource.487ae0f2", "正则表达式无法编译，请检查括号与转义。")
        case .invalidKeyPath: L10n.text("CustomSource.a8f559da", "JSON 路径为空或包含非法字符。")
        }
    }
}

public enum CustomSourceCatalog {
    /// Deterministic resolution: highest specificity wins; on a tie the most
    /// recently edited rule wins, so re-saving a rule makes it effective.
    public static func rule(for app: AppInfo, in rules: [CustomSourceRule]) -> CustomSourceRule? {
        rules.filter { $0.isEnabled && $0.matches(app) }.max { lhs, rhs in
            lhs.specificity == rhs.specificity ? lhs.updatedAt < rhs.updatedAt : lhs.specificity < rhs.specificity
        }
    }

    public static func rules(for app: AppInfo, in rules: [CustomSourceRule]) -> [CustomSourceRule] {
        rules.filter { $0.matches(app) }.sorted { $0.specificity > $1.specificity }
    }

    static func textMatches(_ pattern: String, _ value: String) -> Bool {
        let trimmed = pattern.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !value.isEmpty else { return false }
        if trimmed.contains("*") || trimmed.contains("?") {
            return SourceURLPolicy.glob(trimmed, matches: value)
        }
        return value.localizedCaseInsensitiveContains(trimmed)
    }

    public static func validate(_ rule: CustomSourceRule) throws {
        guard rule.isIdentityComplete else { throw CustomSourceError.missingIdentity }
        if !rule.entryURL.isEmpty, !isWebURL(rule.entryURL) { throw CustomSourceError.invalidURL }
        guard rule.probe.kind.needsURL else { return }
        guard isWebURL(rule.probe.url) else { throw CustomSourceError.invalidURL }
        if rule.probe.kind.needsKeyPath,
           rule.probe.keyPath.range(of: #"^[A-Za-z0-9_$.-]+$"#, options: .regularExpression) == nil {
            throw CustomSourceError.invalidKeyPath
        }
        if !rule.probe.pattern.isEmpty, (try? NSRegularExpression(pattern: rule.probe.pattern)) == nil {
            throw CustomSourceError.invalidPattern
        }
    }

    static func isWebURL(_ string: String) -> Bool {
        guard let url = URL(string: string.trimmingCharacters(in: .whitespacesAndNewlines)),
              let scheme = url.scheme?.lowercased(), ["http", "https"].contains(scheme),
              let host = url.host, !host.isEmpty else { return false }
        return true
    }
}

/// Persisted alongside the scan record so the detail view can explain which
/// rule produced a verdict after the rule itself has been edited.
public struct CustomSourceInfo: Codable, Sendable, Hashable {
    public var ruleID: String
    public var ruleName: String
    public var probeKind: CustomProbeKind
    public var entryURL: URL?
    public var matchedText: String?
    public var checkedAt: Date

    public init(ruleID: String, ruleName: String, probeKind: CustomProbeKind,
                entryURL: URL?, matchedText: String? = nil, checkedAt: Date = Date()) {
        self.ruleID = ruleID
        self.ruleName = ruleName
        self.probeKind = probeKind
        self.entryURL = entryURL
        self.matchedText = matchedText
        self.checkedAt = checkedAt
    }

    public var probeSummary: String { probeKind.title }
}
