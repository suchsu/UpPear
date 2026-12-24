// Added for UpPear 1.3: bulk upgrade planning and progress model.
//
// Grouping is derived from the record's update source, never from a hard-coded
// app list. Only groups with a real bulk action are exposed in the UI.
import Foundation

public enum BulkUpgradeGroup: String, CaseIterable, Identifiable, Sendable {
    case sparkle, homebrew, appStore, other

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .appStore: "App Store"
        case .homebrew: "Homebrew"
        case .sparkle: "Sparkle"
        case .other: L10n.text("BulkUpgrade.cb355d5c", "其他来源")
        }
    }

    public var symbol: String {
        switch self {
        case .appStore: "bag"
        case .homebrew: "shippingbox"
        case .sparkle: "sparkles"
        case .other: "square.stack.3d.up"
        }
    }

    public var supportsBulkUpgrade: Bool { self != .other }

    public var bulkTitle: String {
        switch self {
        case .appStore: L10n.text("BulkUpgrade.e68574a8", "打开更新页")
        case .homebrew: L10n.text("BulkUpgrade.c8f3e446", "终端升级")
        case .sparkle: L10n.text("BulkUpgrade.035abbae", "批量升级")
        case .other: ""
        }
    }

    public var bulkHelp: String {
        switch self {
        case .appStore: L10n.text("BulkUpgrade.05db6497", "打开 App Store 的更新页面，并模拟触控板下拉刷新")
        case .homebrew: L10n.text("BulkUpgrade.abb6eefa", "在终端中仅指定本组可升级的 Homebrew 软件包")
        case .sparkle: L10n.text("BulkUpgrade.b6e46df7", "依次使用各应用自己的 Sparkle 更新源安装，应用会被退出并重新打开")
        case .other: ""
        }
    }

    /// One-line explanation shown next to the section header.
    public var summary: String {
        switch self {
        case .appStore: L10n.text("BulkUpgrade.4e64d58b", "商店统一更新，UpPear 负责打开并刷新更新页")
        case .homebrew: L10n.text("BulkUpgrade.2b8f9da7", "由 Homebrew 统一升级，过程在终端中可见")
        case .sparkle: L10n.text("BulkUpgrade.dc23750a", "由各应用自带的 Sparkle 更新器逐个安装")
        case .other: L10n.text("BulkUpgrade.b5cefef9", "逐项处理手动安装的应用和其他独立来源")
        }
    }
}

extension UpdateRecord {
    public var bulkGroup: BulkUpgradeGroup {
        switch source {
        case .appStore: .appStore
        case .homebrewCask, .homebrewFormula: .homebrew
        case .sparkle: .sparkle
        default: .other
        }
    }
}

public enum BulkUpgradeItemState: String, Sendable {
    case waiting, running, succeeded, failed, skipped

    public var title: String {
        switch self {
        case .waiting: L10n.text("BulkUpgrade.251bc40e", "等待")
        case .running: L10n.text("BulkUpgrade.dc9591e5", "进行中")
        case .succeeded: L10n.text("BulkUpgrade.c0b3fbff", "完成")
        case .failed: L10n.text("BulkUpgrade.28384d7a", "失败")
        case .skipped: L10n.text("BulkUpgrade.fc50a99c", "跳过")
        }
    }
}

public struct BulkUpgradeItem: Identifiable, Sendable {
    public let id: String
    public let name: String
    public var state: BulkUpgradeItemState
    public var message: String
    /// Cumulative installation progress. Nil until the first measurement.
    public var fraction: Double?
    public var phase: String

    public init(id: String, name: String, state: BulkUpgradeItemState = .waiting, message: String = "") {
        self.id = id
        self.name = name
        self.state = state
        self.message = message
        self.fraction = nil
        self.phase = ""
    }

    public var isActive: Bool { state == .running }

    mutating func apply(_ update: SparkleInstallProgress) {
        guard isActive else { return }
        phase = update.phase.title
        message = update.detail
        // A retry or a revised content length must not rewind the bar.
        if let next = update.installationFraction {
            fraction = max(fraction ?? 0, next)
        }
    }
}

public struct BulkUpgradeSession: Sendable {
    public let group: BulkUpgradeGroup
    public var items: [BulkUpgradeItem]
    public var isFinished: Bool
    public var stopRequested: Bool = false
    public var note: String

    public var singleItem: BulkUpgradeItem? { items.count == 1 ? items.first : nil }

    public var title: String {
        if let item = singleItem { return L10n.text("BulkUpgrade.d5f527cb", "更新 ") + item.name }
        return group.title + L10n.text("BulkUpgrade.221e88f8", " 批量升级")
    }

    public var completedCount: Int { items.filter { [.succeeded, .failed, .skipped].contains($0.state) }.count }
    public var failureCount: Int { items.filter { $0.state == .failed }.count }

    /// Completed items plus the measured part of the item in flight, so the
    /// header bar keeps moving during a long download instead of jumping.
    public var overallFraction: Double {
        guard !items.isEmpty else { return 0 }
        let partial = items.reduce(0.0) { sum, item in
            if [.succeeded, .failed, .skipped].contains(item.state) { return sum + 1 }
            if item.state == .running { return sum + (item.fraction ?? 0) }
            return sum
        }
        return min(1, partial / Double(items.count))
    }

    public var activeItem: BulkUpgradeItem? { items.first(where: { $0.state == .running }) }

    public init(group: BulkUpgradeGroup, items: [BulkUpgradeItem], note: String = "") {
        self.group = group
        self.items = items
        self.isFinished = false
        self.note = note
    }
}

public struct BulkUpgradeSection: Identifiable, Sendable {
    public let group: BulkUpgradeGroup
    public let records: [UpdateRecord]
    public var id: String { group.rawValue }

    public init(group: BulkUpgradeGroup, records: [UpdateRecord]) {
        self.group = group
        self.records = records
    }
}

public enum BulkUpgradePlanner {
    public static func sections(in records: [UpdateRecord]) -> [BulkUpgradeSection] {
        let available = records.filter { $0.state == .updateAvailable }
        return BulkUpgradeGroup.allCases.compactMap { group in
            let members = available.filter { $0.bulkGroup == group }
            return members.isEmpty ? nil : BulkUpgradeSection(group: group, records: members)
        }
    }

    /// Sparkle installations are sequential: two installers touching the same
    /// disk at once is a reliable way to corrupt an app bundle.
    public static func sparkleTargets(in records: [UpdateRecord]) -> [UpdateRecord] {
        var seen = Set<String>()
        return records.filter { record in
            guard record.source == .sparkle, !record.isPinned else { return false }
            if case .sparkleInstall = ActionResolver.action(for: record) {
                return seen.insert(record.app?.installationFileID ?? record.app?.id ?? record.id).inserted
            }
            return false
        }
    }

    public static func brewTargets(in records: [UpdateRecord]) -> [UpdateRecord] {
        // Always evaluate exclusions against the complete, resolved inventory.
        // A cask can own multiple apps. One excluded app blocks the whole cask.
        var excludedCasks = Set(records.flatMap { $0.excludedCasks ?? [] })
        var candidates: [UpdateRecord] = []
        for record in records {
            if case .brewUpgrade = ActionResolver.action(for: record) {
                candidates.append(record)
            } else if record.source == .homebrewCask, let token = record.packageName,
                      record.state != .current {
                excludedCasks.insert(token)
            }
        }
        var seen = Set<String>()
        return candidates.filter { record in
            guard let name = record.packageName,
                  record.source != .homebrewCask || !excludedCasks.contains(name) else { return false }
            return seen.insert(record.source.rawValue + ":" + name).inserted
        }
    }

    public static func appStoreTargets(in records: [UpdateRecord]) -> [UpdateRecord] {
        records.filter { $0.source == .appStore && $0.state == .updateAvailable }
    }
}

extension UpdateRecord {
    var caskNames: Set<String> {
        var names = Set(excludedCasks ?? [])
        if source == .homebrewCask, let packageName { names.insert(packageName) }
        if let token = caskReference?.token { names.insert(token) }
        for candidate in channelCandidates ?? [] where candidate.source == .homebrewCask {
            if let name = candidate.packageName { names.insert(name) }
        }
        return names
    }
}
