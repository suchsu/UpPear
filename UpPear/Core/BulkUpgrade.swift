// Added for UpPear 1.3: bulk upgrade planning and progress model.
//
// Grouping is derived from the record's update source, never from a hard-coded
// app list. Only groups with a real bulk action are exposed in the UI.
import Foundation

public enum BulkUpgradeGroup: String, CaseIterable, Identifiable, Sendable {
    case appStore, homebrew, sparkle, other

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .appStore: "App Store"
        case .homebrew: "Homebrew"
        case .sparkle: "Sparkle"
        case .other: "其他来源"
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
        case .appStore: "全部升级"
        case .homebrew: "全部升级"
        case .sparkle: "全部升级"
        case .other: ""
        }
    }

    public var bulkHelp: String {
        switch self {
        case .appStore: "打开 App Store 的更新页面，并模拟触控板下拉刷新"
        case .homebrew: "在可见的终端窗口中执行 brew upgrade"
        case .sparkle: "依次使用各应用自己的 Sparkle 更新源安装，应用会被退出并重新打开"
        case .other: ""
        }
    }

    /// One-line explanation shown next to the section header.
    public var summary: String {
        switch self {
        case .appStore: "商店统一更新，UpPear 负责打开并刷新更新页"
        case .homebrew: "由 Homebrew 统一升级，过程在终端中可见"
        case .sparkle: "由各应用自带的 Sparkle 更新器逐个安装"
        case .other: "逐项处理：GitHub、Electron、PopClip、Microsoft、Steam 与自定义来源"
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
        case .waiting: "等待"
        case .running: "进行中"
        case .succeeded: "完成"
        case .failed: "失败"
        case .skipped: "跳过"
        }
    }
}

public struct BulkUpgradeItem: Identifiable, Sendable {
    public let id: String
    public let name: String
    public var state: BulkUpgradeItemState
    public var message: String
    /// Download/extraction progress of the running item, 0...1. Nil means the
    /// current stage has no measurable progress (e.g. waiting for the server).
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
}

public struct BulkUpgradeSession: Sendable {
    public let group: BulkUpgradeGroup
    public var items: [BulkUpgradeItem]
    public var isFinished: Bool
    public var stopRequested: Bool = false
    public var note: String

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
        records.filter { record in
            record.source == .sparkle && record.state == .updateAvailable
                && record.app != nil && record.app?.feedURL != nil
        }
    }

    public static func brewTargets(in records: [UpdateRecord]) -> [UpdateRecord] {
        records.filter { record in
            record.state == .updateAvailable && [.homebrewCask, .homebrewFormula].contains(record.source)
        }
    }

    public static func appStoreTargets(in records: [UpdateRecord]) -> [UpdateRecord] {
        records.filter { $0.source == .appStore && $0.state == .updateAvailable }
    }
}
