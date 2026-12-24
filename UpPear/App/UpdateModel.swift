// Modified for UpPear: fixture models are maintained only in local validation sources.
import AppKit
import Foundation
import Observation
import ServiceManagement
import UserNotifications

@MainActor @Observable
final class UpdateModel {
    var snapshot: ScanSnapshot?
    private(set) var matchManualCasks: Bool
    private(set) var catalogUpdatedAt: Date?
    @ObservationIgnored private let catalogCache: CaskCatalogCache
    private(set) var catalogMessage: String?
    var isChecking = false
    var progress = ScanProgress(L10n.text("UpdateModel.dc44e0b3", "准备检查"))
    var errorMessage: String?
    var isUpgrading = false
    var upgradingName: String?
    private(set) var retryingAppStoreIDs: Set<String> = []
    var primaryRegion: String { didSet { defaults.set(primaryRegion, forKey: "primaryRegion") } }
    var includePreReleases: Bool { didSet { defaults.set(includePreReleases, forKey: "includePreReleases") } }
    var includeFormulae: Bool { didSet { defaults.set(includeFormulae, forKey: "includeFormulae") } }
    var dailyCheck: Bool { didSet { defaults.set(dailyCheck, forKey: "dailyCheck") } }
    var notifyNewUpdates: Bool { didSet { defaults.set(notifyNewUpdates, forKey: "notifyNewUpdates") } }
    var ignoredIDs: Set<String>
    struct ReceiptRule: Codable, Equatable {
        let name: String
        let token: String
        let version: String? // nil mutes receipt reminders for this app across releases.
    }
    private(set) var receiptRules: [String: ReceiptRule]
    private(set) var skippedVersions: [String: SkippedUpdate]
    private(set) var preferredChannels: [String: String]
    private(set) var githubBindings: [GitHubSourceBinding]
    private(set) var customRules: [CustomSourceRule]
    private(set) var appLocations: [AppLocationEntry]
    var bulkSession: BulkUpgradeSession?
    var pendingSparkleBulk: [UpdateRecord] = []
    var noticeMessage: String?
    var loginEnabled = SMAppService.mainApp.status == .enabled

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let cacheURL: URL
    @ObservationIgnored private var checkTask: Task<Void, Never>?
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var started = false
    @ObservationIgnored private var lastAttempt: Date?
    @ObservationIgnored private var lastCatalogAttempt: Date?
    @ObservationIgnored private var icons: [String: NSImage] = [:]
    @ObservationIgnored private var bulkCancelled = false
    typealias SparkleInstaller = @MainActor (AppInfo, URL, Bool, SparkleTarget, @escaping @MainActor (SparkleInstallProgress) -> Void) async -> SparkleInstallOutcome
    @ObservationIgnored var installSparkle: SparkleInstaller = { app, feed, prereleases, target, progress in
        guard let current = AppScanner.getAppInfo(atPath: app.path),
              SourceDiscovery.identify(current) == app, current.feedURL == feed else {
            return SparkleInstallOutcome(name: app.appName, succeeded: false, message: L10n.text("UpdateModel.22820e77", "应用或更新源已变化，请重新检查。"))
        }
        return await SparkleInstallRunner.install(app: app, feedURL: feed,
                                                  includePreReleases: prereleases, target: target, progress: progress)
    }
    @ObservationIgnored var refreshAfterInstall: @MainActor (UpdateModel) -> Void = { $0.checkNow() }
    @ObservationIgnored private let appStoreChecker: @Sendable (AppInfo, String, Bool) async -> UpdateRecord
    @ObservationIgnored private var appStoreRetries: [String: (UUID, Task<Void, Never>)] = [:]

    var showLastCheck: Bool { didSet { defaults.set(showLastCheck, forKey: "showLastCheck") } }
    var suppressBrewPrompt: Bool { didSet { defaults.set(suppressBrewPrompt, forKey: "suppressBrewPrompt") } }
    var brewPrompt = false
    private(set) var brewStatus = HomebrewInstallation.checking
    private(set) var installingBrew = false
    private(set) var brewMessage: String?
    @ObservationIgnored private var prompted = false
    @ObservationIgnored private var detectionID = UUID()
    @ObservationIgnored var detectBrew: @Sendable () async -> HomebrewInstallation = { await HomebrewInstallation.detect() }
    @ObservationIgnored var launchTerminal: @MainActor (TerminalLauncher.Plan) async throws -> Int32 = {
        try await TerminalLauncher.perform($0)
    }
    @ObservationIgnored var openURL: @MainActor (URL) -> Bool = { NSWorkspace.shared.open($0) }
    @ObservationIgnored var openStoreUpdates: @MainActor () async -> AppStoreRefresher.Outcome = {
        await AppStoreRefresher.openUpdatesAndRefresh()
    }
    private(set) var refreshRequested = false
    private var terminalTasks: [UUID: [UpdateRecord]] = [:]
    private struct SparkleJob {
        let record: UpdateRecord
        let prereleases: Bool
    }
    private var sparkleQueue: [SparkleJob] = []
    private var reviewingReceipts = false
    private(set) var syncingReceiptID: String?
    @ObservationIgnored var syncReceipt: @Sendable (CaskRecord, AppInfo) async -> CaskReceiptSync.Result = {
        await CaskReceiptSync.sync($0, app: $1)
    }

    private func persistReceiptRules() {
        defaults.set(try? JSONEncoder().encode(receiptRules), forKey: "receiptRules")
    }

    func hideReceipt(_ record: UpdateRecord, allVersions: Bool) {
        guard canEdit(record), record.needsReceiptSync, let info = record.caskRecord,
              allVersions || info.available != nil,
              records.first(where: { $0.id == record.id })?.caskRecord == info else { return }
        receiptRules[record.id] = ReceiptRule(name: record.name, token: info.name,
                                             version: allVersions ? nil : info.available)
        persistReceiptRules()
    }

    func restoreReceipt(_ id: String) {
        receiptRules.removeValue(forKey: id)
        persistReceiptRules()
    }

    private func receiptHidden(_ record: UpdateRecord) -> Bool {
        guard let rule = receiptRules[record.id], let cask = record.caskRecord, rule.token == cask.name else { return false }
        return rule.version == nil || cask.available == nil || rule.version == cask.available
    }

    func retainReceiptRules(after records: [UpdateRecord]) {
        for record in records {
            guard let rule = receiptRules[record.id], let skipped = rule.version, let cask = record.caskRecord,
                  rule.token == cask.name, let target = cask.available, cask.status != .offline else { continue }
            if target != skipped || cask.installed == skipped { receiptRules.removeValue(forKey: record.id) }
        }
        persistReceiptRules()
    }

    func canSyncReceipt(_ record: UpdateRecord) -> Bool {
        record.caskRecord?.status == .ready && record.needsReceiptSync && !receiptHidden(record) && !ignoredIDs.contains(record.id) &&
            !isChecking && !isUpgrading && !reviewingReceipts && !installingBrew &&
            terminalTasks.isEmpty && pendingSparkleBulk.isEmpty
    }

    func confirmReceiptSync(_ record: UpdateRecord) {
        guard canSyncReceipt(record), let expected = record.caskRecord, let app = record.app,
              let current = records.first(where: { $0.id == record.id }),
              current.app == app, current.caskRecord == expected, canSyncReceipt(current) else {
            errorMessage = L10n.text("UpdateModel.4da17caa", "更新信息已变化，请重新检查。")
            return
        }
        syncingReceiptID = record.id
        isUpgrading = true
        reviewingReceipts = true
        upgradingName = app.appName
        errorMessage = nil
        noticeMessage = nil
        Task {
            let outcome = await syncReceipt(expected, app)
            reviewingReceipts = false
            syncingReceiptID = nil
            isUpgrading = false
            upgradingName = nil
            refreshRequested = false
            refreshAfterInstall(self)
            // A refresh clears old errors. Publish this result after it starts.
            switch outcome {
            case .complete: noticeMessage = L10n.text("CaskRecord.complete", "Homebrew 记录已同步。")
            case .untrusted:
                errorMessage = L10n.text("CaskRecord.untrusted", "Homebrew 尚未信任 %1$@，安装记录未更改。请先在 Homebrew 中核实来源。", expected.name)
            case .pending, .skipped: errorMessage = L10n.text("CaskRecord.retry", "未能确认同步条件，请重新检查后再试。")
            case .failed(let reason):
                errorMessage = L10n.text("CaskRecord.retry", "未能确认同步条件，请重新检查后再试。") + " " + reason
            }
        }
    }

    func detectHomebrew(foreground: Bool = false) async {
        guard !installingBrew, !foreground || !prompted else { return }
        let request = UUID()
        detectionID = request
        let status = await detectBrew()
        guard request == detectionID, !Task.isCancelled else { return }
        brewStatus = status
        if case .installed = status { brewMessage = nil }
        guard foreground, !prompted else { return }
        prompted = true
        if status == .missing { brewPrompt = !suppressBrewPrompt }
        if case .incomplete = status { noticeMessage = status.message }
        if status == .unsupported { noticeMessage = status.message + L10n.text("UpdateModel.f79e13ab", " 可在设置的 Homebrew 页面查看。") }
    }

    func installHomebrew() {
        guard !installingBrew, !reviewingReceipts, brewStatus == .missing else { return }
        prompted = true
        brewPrompt = false
        detectionID = UUID()
        installingBrew = true
        brewMessage = L10n.text("UpdateModel.80cf4464", "正在确认安装状态…")
        Task {
            defer { installingBrew = false }
            brewStatus = await detectBrew()
            if brewStatus != .missing {
                brewMessage = nil
                if case .installed = brewStatus { requestInventoryRefresh() }
                return
            }
            brewMessage = L10n.text("UpdateModel.9578a63d", "请在终端中确认安装，完成后会自动检测。")
            do {
                let result = try await launchTerminal(TerminalLauncher.installHomebrew)
                brewStatus = await detectBrew()
                if case .installed = brewStatus {
                    brewMessage = L10n.text("UpdateModel.e330d8e0", "已确认 Homebrew 可用，正在刷新列表。")
                    requestInventoryRefresh()
                } else {
                    brewMessage = result == 130 ? L10n.text("UpdateModel.7e4003dc", "安装已取消，可稍后重试。") : L10n.text("UpdateModel.9de13695", "尚未确认安装成功，请查看终端结果并重新检测。")
                }
            } catch {
                brewStatus = await detectBrew()
                brewMessage = L10n.text("UpdateModel.9ffb972e", "无法确认终端操作，请重新检测。%1$@", error.localizedDescription)
            }
            noticeMessage = brewMessage
        }
    }

    private func requestInventoryRefresh() {
        if isChecking || isUpgrading { refreshRequested = true }
        else { refreshAfterInstall(self) }
    }

    private func finishCheck() {
        isChecking = false
        checkTask = nil
        if refreshRequested {
            refreshRequested = false
            refreshAfterInstall(self)
        }
    }

    private func conflict(_ record: UpdateRecord, with other: UpdateRecord) -> Bool {
        if record.id == other.id { return true }
        if record.source == .homebrewFormula && other.source == .homebrewFormula &&
            record.packageName != nil && record.packageName == other.packageName { return true }
        if let app = record.app, let target = other.app {
            if app.id == target.id || (app.installationFileID != nil && app.installationFileID == target.installationFileID) { return true }
        }
        return !record.caskNames.isDisjoint(with: other.caskNames)
    }

    private var activeJobs: [SparkleJob] {
        guard let session = bulkSession, !session.isFinished else { return [] }
        let active = Set(session.items.filter { $0.state == .running || $0.state == .waiting }.map(\.id))
        return sparkleQueue.filter { active.contains($0.record.id) }
    }

    func canEdit(_ record: UpdateRecord) -> Bool {
        !isChecking && !isBusy(record)
    }

    private func isBusy(_ record: UpdateRecord) -> Bool {
        if syncingReceiptID != nil { return true }
        if let session = bulkSession, !session.isFinished {
            if session.items.contains(where: { $0.id == record.id && [.running, .waiting].contains($0.state) }) ||
                activeJobs.contains(where: { conflict(record, with: $0.record) }) { return true }
        }
        return terminalTasks.values.contains { $0.contains { conflict(record, with: $0) } }
    }

    func canSelectChannel(_ record: UpdateRecord) -> Bool {
        // A scan produces raw candidates. Resolve against the latest preference
        // on arrival so a choice made during the scan always wins.
        !isBusy(record) && pendingSparkleBulk.isEmpty && record.canConfigureChannel && !ignoredIDs.contains(record.id)
    }

    // Until the merged refresh, a successful row may still show the old
    // version. Let users edit it, but never install that version twice.
    private func canInstall(_ record: UpdateRecord) -> Bool {
        guard canEdit(record) else { return false }
        guard let session = bulkSession, !session.isFinished else { return true }
        let installed = Set(session.items.filter { $0.state == .succeeded }.map(\.id))
        return !sparkleQueue.contains { installed.contains($0.record.id) && conflict(record, with: $0.record) }
    }

    func actionExplanation(_ record: UpdateRecord) -> String? {
        if record.source == .sparkle, record.state == .updateAvailable {
            if record.sparkleInformationOnly == true || record.app?.feedURL == nil {
                return L10n.text("SparkleUpdateChecker.fc2009c6", "请在应用内手动更新。")
            }
            if canPerform(record) { return L10n.text("RecordDetail.2e00e351", "更新时应用可能会退出并重新打开，请先保存工作。") }
        }
        if record.isPinned { return L10n.text("HomebrewUpdateChecker.6dac47c0", "此软件包已固定版本，UpPear 不会替你解除固定。") }
        if isChecking { return L10n.text("MainWindow.d85ff08f", "正在检查") }
        if !canPerform(record) { return L10n.text("CaskRecord.conflict", "当前操作尚未完成，或此软件包已被其他渠道占用。") }
        return nil
    }

    func canPerform(_ record: UpdateRecord) -> Bool {
        if snapshot != nil, record.canConfigureChannel {
            guard let raw = snapshot?.records.first(where: { $0.id == record.id }),
                  raw.choosing(channel: preferredChannels[raw.channelIdentity]).rowID == record.rowID else { return false }
        }
        guard canEdit(record), !ignoredIDs.contains(record.id), record.state != .skipped else { return false }
        switch ActionResolver.action(for: record, primaryRegion: primaryRegion) {
        case .sparkleInstall: return canUpgrade(.sparkle) && canInstall(record) && !record.isPinned
        case .brewUpgrade:
            guard canUpgrade(.homebrew), canInstall(record) else { return false }
            guard snapshot != nil else { return true }
            return bulkTargets(for: .homebrew).contains { $0.source == record.source && $0.packageName == record.packageName &&
                $0.brewExecutable == record.brewExecutable }
        default: return true
        }
    }

    private func resolvedRecords(_ records: [UpdateRecord]) -> [UpdateRecord] {
        guard !preferredChannels.isEmpty else { return records }
        return records.map { $0.choosing(channel: preferredChannels[$0.channelIdentity]) }
    }

    func channelOptions(for record: UpdateRecord) -> [UpdateRecord] {
        guard record.canConfigureChannel else { return [] }
        return (record.channelCandidates ?? [record]).filter(\.isAvailableChannel)
            .sorted { $0.channelTitle.localizedStandardCompare($1.channelTitle) == .orderedAscending }
    }

    func selectChannel(_ channel: String?, for record: UpdateRecord) {
        guard canSelectChannel(record),
              let original = snapshot?.records.first(where: { $0.channelIdentity == record.channelIdentity }),
              original.canConfigureChannel, !ignoredIDs.contains(record.id) else { return }
        if let channel, !channelOptions(for: original).contains(where: { $0.channelID == channel }) { return }
        preferredChannels[record.channelIdentity] = channel
        defaults.set(preferredChannels, forKey: "preferredChannels")
        skippedVersions = UpdateSkipPolicy.retaining(skippedVersions, after: resolvedRecords(snapshot?.records ?? []))
        persistSkippedVersions()
    }

    private func displayRecords(_ records: [UpdateRecord], includeExpired: Bool = false) -> [UpdateRecord] {
        let safe = resolvedRecords(records).map { record in
            var record = AppStoreSnapshotPolicy.display(record, observedAt: snapshot?.completedAt ?? Date())
            record.receiptHidden = receiptHidden(record)
            if ignoredIDs.contains(record.id) {
                record.state = .skipped
                return record
            }
            if !includeExpired, let reference = record.caskReference, !CaskCatalogCache.isFresh(reference.fetchedAt),
               let app = record.app {
                return UpdateRecord(app: app, source: .unsupported, state: .unsupported,
                                    detail: L10n.text("UpdateModel.884e61d4", "Cask 目录已过期，请刷新目录或重新检查更新。"))
            }
            // Scans omit ignored targets. Restoring them is a local operation;
            // retain the row and wait for the next explicitly requested check.
            if record.state == .skipped {
                record.state = .unverified
                record.detail = L10n.text("UpdateModel.8c2fcb2b", "尚未检查。")
            }
            return record
        }
        return UpdateSkipPolicy.applying(skippedVersions, to: safe)
    }
    var records: [UpdateRecord] { displayRecords(snapshot?.records ?? []) }
    var updateCount: Int { records.filter { $0.state == .updateAvailable }.count }
    var failureCount: Int { records.filter { $0.state == .failed }.count }
    var ignoredCount: Int { ignoredIDs.count }
    var skippedRecords: [UpdateRecord] {
        let byID = Dictionary(grouping: records, by: \.id)
        return skippedVersions.map { id, target in
            byID[id]?.first ?? UpdateRecord(app: nil, source: target.source, state: .versionSkipped,
                detail: L10n.text("UpdateModel.689410a5", "当前检查结果中没有此项目，可在这里移除其跳过设置。"), id: id, name: target.name,
                installedVersion: "", availableVersion: target.version, availableBuild: target.build)
        }
    }
    var needsCheck: Bool {
        snapshot.map { $0.language != L10n.language || $0.schemaVersion != ScanSnapshot.currentSchemaVersion || Date().timeIntervalSince($0.completedAt) >= 86400 } ?? true
    }

    init(defaults: UserDefaults = .standard, cacheURL: URL? = nil,
         catalogCache: CaskCatalogCache = .standard,
         appStoreChecker: @escaping @Sendable (AppInfo, String, Bool) async -> UpdateRecord = {
             await AppStoreUpdateChecker.check(app: $0, primaryRegion: $1, refresh: $2)
         }) {
        self.defaults = defaults
        showLastCheck = defaults.object(forKey: "showLastCheck") as? Bool ?? true
        suppressBrewPrompt = defaults.bool(forKey: "suppressBrewPrompt")
        self.catalogCache = catalogCache
        matchManualCasks = defaults.object(forKey: "matchManualCasks") as? Bool ?? true
        catalogUpdatedAt = catalogCache.updatedAt
        self.appStoreChecker = appStoreChecker
        preferredChannels = defaults.dictionary(forKey: "preferredChannels") as? [String: String] ?? [:]
        githubBindings = defaults.data(forKey: "githubSourceBindings").flatMap {
            try? JSONDecoder().decode([GitHubSourceBinding].self, from: $0)
        } ?? []
        customRules = defaults.data(forKey: "customSourceRules").flatMap {
            try? JSONDecoder().decode([CustomSourceRule].self, from: $0)
        } ?? []
        appLocations = defaults.data(forKey: "appLocations").flatMap {
            try? JSONDecoder().decode([AppLocationEntry].self, from: $0)
        } ?? []
        primaryRegion = defaults.string(forKey: "primaryRegion") ?? "CN"
        includePreReleases = defaults.bool(forKey: "includePreReleases")
        includeFormulae = defaults.object(forKey: "includeFormulae") as? Bool ?? true
        dailyCheck = defaults.object(forKey: "dailyCheck") as? Bool ?? true
        notifyNewUpdates = defaults.bool(forKey: "notifyNewUpdates")
        receiptRules = defaults.data(forKey: "receiptRules").flatMap {
            try? JSONDecoder().decode([String: ReceiptRule].self, from: $0)
        } ?? [:]
        ignoredIDs = Set(defaults.stringArray(forKey: "ignoredIDs") ?? [])
        skippedVersions = defaults.data(forKey: "skippedVersions").flatMap {
            try? JSONDecoder().decode([String: SkippedUpdate].self, from: $0)
        } ?? [:]
        self.cacheURL = cacheURL ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("UpPear/snapshot.json")
        if let data = try? Data(contentsOf: self.cacheURL) {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            if var cached = try? decoder.decode(ScanSnapshot.self, from: data) {
                cached.records = cached.records.compactMap { record in
                    if HomebrewUpdateChecker.isRetiredCask(record.packageName, source: record.source) {
                        return record.app.flatMap { app in VendorUpdateSource(app: app)?.pendingRecord(for: app) }
                    }
                    return record
                }
                snapshot = cached
            }
        }
        if !matchManualCasks { clearCatalog() }
        skippedVersions = skippedVersions.filter { !ignoredIDs.contains($0.key) }
        skippedVersions = UpdateSkipPolicy.retaining(skippedVersions, after: resolvedRecords(snapshot?.records ?? []))
    }

    func start() {
        guard !started else { return }
        started = true
        if needsCheck { checkNow() }
        timer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.dailyCheck, !self.isChecking, !self.isUpgrading,
                      self.retryingAppStoreIDs.isEmpty else { return }
                if self.needsCheck {
                    guard self.lastAttempt.map({ Date().timeIntervalSince($0) >= 3600 }) ?? true else { return }
                    self.checkNow()
                } else if self.catalogRefreshDue {
                    self.refreshCatalog()
                }
            }
        }
    }

    // A manual scan can reset the inventory clock shortly before the
    // directory expires. Keep its own 24-hour schedule and limit retries.
    var catalogRefreshDue: Bool {
        guard dailyCheck, matchManualCasks, let date = catalogUpdatedAt, !CaskCatalogCache.isFresh(date),
              lastCatalogAttempt.map({ Date().timeIntervalSince($0) >= 3600 }) ?? true else { return false }
        return true
    }

    func checkNow() {
        guard !isChecking else { return }
        guard !isUpgrading else {
            refreshRequested = true
            return
        }
        cancelAppStoreRetries()
        isChecking = true
        errorMessage = nil
        lastAttempt = Date()
        progress = ScanProgress(L10n.text("UpdateModel.3d8cb45f", "正在准备检查…"))
        var options = CheckOptions(primaryRegion: primaryRegion, includePreReleases: includePreReleases,
                                   includeFormulae: includeFormulae, ignoredIDs: ignoredIDs)
        options.matchManualCasks = matchManualCasks
        options.catalogCache = catalogCache
        options.githubBindings = githubBindings
        options.customRules = customRules
        options.appLocations = appLocations
        let scanOptions = options
        checkTask = Task { [weak self] in
            guard let self else { return }
            do {
                try Task.checkCancellation()
                let result = try await UpdateEngine.scan(options: scanOptions) { [weak self] progress in
                    await MainActor.run { self?.progress = progress }
                }
                try Task.checkCancellation()
                let previous = self.snapshot
                self.skippedVersions = UpdateSkipPolicy.retaining(self.skippedVersions, after: self.resolvedRecords(result.records))
                self.persistSkippedVersions()
                self.retainReceiptRules(after: result.records)
                self.snapshot = result
                for info in result.records.flatMap({ $0.channelCandidates ?? [$0] }).compactMap(\.github) where info.binding.manuallySelected {
                    if let index = self.githubBindings.firstIndex(where: { $0.id == info.binding.id }) {
                        self.githubBindings[index] = info.binding
                    }
                }
                self.persistGitHubBindings()
                self.persist(result)
                self.notifyIfNeeded(result, previous: previous)
            } catch is CancellationError {
                self.errorMessage = L10n.text("UpdateModel.dcd5b2f1", "检查已取消，上次完成的结果已保留。")
            } catch { self.errorMessage = error.localizedDescription }
            self.catalogUpdatedAt = self.catalogCache.updatedAt
            self.catalogMessage = self.snapshot?.catalogWarnings?.first
            if self.catalogMessage != nil { self.lastCatalogAttempt = Date() }
            self.finishCheck()
        }
    }

    func setMatchManualCasks(_ enabled: Bool) {
        guard enabled != matchManualCasks else { return }
        matchManualCasks = enabled
        defaults.set(enabled, forKey: "matchManualCasks")
        if !enabled {
            checkTask?.cancel()
            clearCatalog()
        }
    }

    private func clearCatalog() {
        do { try catalogCache.clear() }
        catch { errorMessage = L10n.text("UpdateModel.7cccfa2b", "未能清除 Cask 目录缓存。%1$@", error.localizedDescription) }
        catalogUpdatedAt = nil
        catalogMessage = nil
        guard var updated = snapshot else { return }
        let before = updated.warnings.count
        updated.replaceCatalogWarnings([])
        guard before != updated.warnings.count || updated.records.contains(where: { $0.source == .caskReference }) else { return }
        updated.records = updated.records.map { record in
            guard record.source == .caskReference, let app = record.app else { return record }
            return UpdateRecord(app: app, source: .unsupported, state: .unsupported, detail: L10n.text("UpdateModel.8f69f8ac", "尚未指定更新来源。"))
        }
        snapshot = updated
        persist(updated)
    }

    // A user-requested directory refresh must not query unrelated providers
    // or move the timestamp of the last complete inventory check.
    func refreshCatalog(client: any HTTPClient = CaskCatalog.network) {
        let cache = catalogCache
        guard matchManualCasks, !isChecking, !isUpgrading, retryingAppStoreIDs.isEmpty else { return }
        isChecking = true
        lastCatalogAttempt = Date()
        catalogMessage = L10n.text("UpdateModel.20a23bf9", "正在下载并核对目录…")
        progress = ScanProgress(L10n.text("UpdateModel.11279dcb", "正在刷新 Homebrew Cask 目录…"))
        let candidates = (snapshot?.records ?? []).compactMap { record -> AppInfo? in
            guard record.managedComponents == nil, record.state != .skipped, !ignoredIDs.contains(record.id),
                  record.source == .caskReference || (record.source == .unsupported && record.state == .unsupported)
            else { return nil }
            return record.app
        }
        checkTask = Task { [weak self] in
            let result = await CaskCatalog.refresh(candidates, client: client, cache: cache)
            guard let self else { return }
            defer { self.finishCheck() }
            guard self.matchManualCasks else { return }
            self.catalogUpdatedAt = cache.updatedAt
            guard !Task.isCancelled else { self.catalogMessage = L10n.text("UpdateModel.b6ec96d3", "已取消刷新。"); return }
            self.catalogMessage = result.warnings.first ?? L10n.text("UpdateModel.f970a43b", "目录已刷新，已重新匹配手动安装的应用。")
            if !result.warnings.isEmpty, let date = cache.updatedAt, CaskCatalogCache.isFresh(date) {
                self.catalogMessage = L10n.text("UpdateModel.ac52e4c2", "刷新失败，仍使用有效期内的目录。请稍后重试。")
                return
            }
            guard var updated = self.snapshot else { return }
            let previous = updated
            updated.replaceCatalogWarnings(result.warnings)
            let ids = Set(candidates.map(\.id))
            for index in updated.records.indices {
                let record = updated.records[index]
                guard ids.contains(record.id), let app = record.app else { continue }
                if let replacement = result.references[record.id] { updated.records[index] = replacement }
                else if record.source == .caskReference {
                    updated.records[index] = UpdateRecord(app: app, source: .unsupported, state: .unsupported,
                        detail: L10n.text("UpdateModel.60915d93", "没有可核实的 Cask 版本参考。"))
                }
            }
            self.skippedVersions = UpdateSkipPolicy.retaining(self.skippedVersions, after: self.resolvedRecords(updated.records))
            self.persistSkippedVersions()
            self.snapshot = updated
            self.persist(updated)
            self.notifyIfNeeded(updated, previous: previous)
        }
    }

    func cancelCheck() { checkTask?.cancel(); cancelAppStoreRetries() }

    func cancelAppStoreRetry(_ id: String) {
        appStoreRetries.removeValue(forKey: id)?.1.cancel()
        retryingAppStoreIDs.remove(id)
    }

    var failedAppStoreRecords: [UpdateRecord] {
        records.filter { $0.source == .appStore && $0.state == .failed && $0.app != nil }
    }

    func retryFailedAppStore() {
        for record in failedAppStoreRecords { retryAppStore(record) }
    }

    func retryAppStore(_ record: UpdateRecord) {
        guard canEdit(record), record.source == .appStore, let app = record.app,
              !ignoredIDs.contains(record.id), !retryingAppStoreIDs.contains(record.id) else { return }
        let id = record.id, token = UUID(), region = primaryRegion
        retryingAppStoreIDs.insert(id)
        let checker = appStoreChecker
        let task = Task { [weak self] in
            defer {
                if let self, self.appStoreRetries[id]?.0 == token {
                    self.appStoreRetries.removeValue(forKey: id); self.retryingAppStoreIDs.remove(id)
                }
            }
            let result = await checker(app, region, true)
            guard !Task.isCancelled, let self, self.appStoreRetries[id]?.0 == token,
                  !self.isChecking, var updated = self.snapshot,
                  let index = updated.records.firstIndex(where: { $0.id == id }),
                  updated.records[index].app?.bundleIdentifier == app.bundleIdentifier else { return }
            let previous = updated
            var replacement = result
            if replacement.state == .failed, replacement.availableVersion == nil,
               let prior = updated.records[index].availableVersion {
                let old = updated.records[index]
                replacement.availableVersion = prior; replacement.releaseNotes = old.releaseNotes
                replacement.releaseDate = old.releaseDate; replacement.foundInRegion = old.foundInRegion
                replacement.appStoreQuery?.versionCheckedAt = old.appStoreQuery?.versionCheckedAt ?? old.appStoreQuery?.checkedAt ?? updated.completedAt
                replacement.appStoreQuery?.source = old.appStoreQuery?.source
                replacement.appStoreQuery?.sourceURL = old.appStoreQuery?.sourceURL
                replacement.appStoreQuery?.isCached = true
            }
            updated.records[index] = replacement
            self.skippedVersions = UpdateSkipPolicy.retaining(self.skippedVersions, after: self.resolvedRecords(updated.records))
            self.persistSkippedVersions(); self.snapshot = updated; self.persist(updated)
            self.notifyIfNeeded(updated, previous: previous)
        }
        appStoreRetries[id] = (token, task)
    }

    private func cancelAppStoreRetries() {
        for (_, task) in appStoreRetries.values { task.cancel() }
        appStoreRetries.removeAll(); retryingAppStoreIDs.removeAll()
    }

    func toggleIgnored(_ record: UpdateRecord) {
        guard canEdit(record) else { return }
        if ignoredIDs.contains(record.id) { ignoredIDs.remove(record.id) }
        else {
            ignoredIDs.insert(record.id)
            cancelAppStoreRetry(record.id)
        }
        skippedVersions.removeValue(forKey: record.id)
        persistSkippedVersions()
        defaults.set(Array(ignoredIDs).sorted(), forKey: "ignoredIDs")
    }

    func skipUpdate(_ record: UpdateRecord) {
        guard canEdit(record), !ignoredIDs.contains(record.id),
              let target = SkippedUpdate(record: record) else { return }
        skippedVersions[record.id] = target
        persistSkippedVersions()
    }

    func restoreSkippedUpdate(_ record: UpdateRecord) {
        guard canEdit(record) else { return }
        skippedVersions.removeValue(forKey: record.id)
        persistSkippedVersions()
    }

    func performAction(_ record: UpdateRecord) {
        guard canPerform(record) else { return }
        switch ActionResolver.action(for: record, primaryRegion: primaryRegion) {
        case .appStore(let url):
            if !openURL(url) { errorMessage = L10n.text("UpdateModel.683cf46a", "无法打开 App Store。") }
        case .openApplication(let url), .microsoftAutoUpdate(let url):
            let configuration = NSWorkspace.OpenConfiguration()
            NSWorkspace.shared.openApplication(at: url, configuration: configuration) { [weak self] _, error in
                if let error { Task { @MainActor in self?.errorMessage = error.localizedDescription } }
            }
        case .sparkleInstall:
            guard pendingSparkleBulk.isEmpty,
                  let target = bulkTargets(for: .sparkle).first(where: { $0.id == record.id }),
                  target.app == record.app, target.availableVersion == record.availableVersion,
                  target.availableBuild == record.availableBuild else {
                errorMessage = L10n.text("UpdateModel.4da17caa", "更新信息已变化，请重新检查。")
                return
            }
            errorMessage = nil
            noticeMessage = nil
            runSparkleInstall([target])
        case .brewUpgrade(let command):
            if snapshot != nil {
                guard let current = records.first(where: { $0.id == record.id }),
                      current.channelID == record.channelID, current.app == record.app,
                      current.availableVersion == record.availableVersion, current.state == .updateAvailable,
                      !current.isPinned else { errorMessage = L10n.text("UpdateModel.3862c77a", "升级信息已变化，请重新检查。"); return }
            }
            openTerminal(for: record, command: command)
        case .extensionDownload(let url), .officialPage(let url), .customEntry(let url), .steam(let url):
            if !openURL(url) { errorMessage = L10n.text("UpdateModel.3f4a3f39", "无法打开官方更新入口。") }
        case .manual:
            errorMessage = record.isPinned ? L10n.text("UpdateModel.334833fa", "此软件包已固定版本。请在 Homebrew 中自行解除固定后再升级。")
                : L10n.text("UpdateModel.68f2fc12", "请使用软件或软件包的官方更新工具手动检查。")
        }
    }

    func adopt(_ record: UpdateRecord) {
        guard matchManualCasks, canEdit(record), !reviewingReceipts, !installingBrew, !ignoredIDs.contains(record.id) else { return }
        guard let command = CaskAdoption.command(record) else {
            let status = CaskAdoption.availability(record)
            errorMessage = (status == .ready ? CaskAdoption.Availability.stale : status).explanation
            return
        }
        openTerminal(for: record, command: command)
    }

    private func openTerminal(for record: UpdateRecord, command: BrewCommandPlan) {
        guard let plan = TerminalLauncher.single(command) else {
            errorMessage = L10n.text("UpdateModel.271958f6", "缺少有效的 Homebrew 软件包标识，请重新检查更新。")
            return
        }
        if let app = record.app,
           NSWorkspace.shared.runningApplications.contains(where: { $0.bundleURL?.resolvingSymlinksInPath().path == app.path.resolvingSymlinksInPath().path }) {
            errorMessage = L10n.text("UpdateModel.3d9fada0", "请先退出 %1$@，再通过 Homebrew 操作。", record.name)
            return
        }
        openTerminal(plan, targets: [record])
    }

    private func openTerminal(_ plan: TerminalLauncher.Plan, targets: [UpdateRecord]) {
        noticeMessage = L10n.text("UpdateModel.037c5821", "正在打开终端（%1$@）…", plan.title)
        errorMessage = nil
        let id = UUID()
        terminalTasks[id] = targets
        Task {
            do {
                let result = try await launchTerminal(plan)
                noticeMessage = result == 0 ? L10n.text("UpdateModel.956adf0e", "终端操作已完成，请重新检查更新以核实状态。") : L10n.text("UpdateModel.929a63cb", "终端操作中止或失败，请查看终端输出。")
            } catch {
                noticeMessage = nil
                errorMessage = L10n.text("UpdateModel.ecf6b5e5", "无法启动终端操作。%1$@", error.localizedDescription)
            }
            terminalTasks[id] = nil
        }
    }

    // MARK: - Bulk upgrade (UpPear 1.3)

    var isBulkRunning: Bool { bulkSession.map { !$0.isFinished } ?? false }

    func bulkTargets(for group: BulkUpgradeGroup) -> [UpdateRecord] {
        switch group {
        case .appStore: BulkUpgradePlanner.appStoreTargets(in: records)
        case .homebrew: BulkUpgradePlanner.brewTargets(in: records).filter(canInstall)
        case .sparkle: BulkUpgradePlanner.sparkleTargets(in: records).filter(canInstall)
        case .other: []
        }
    }

    func canUpgrade(_ group: BulkUpgradeGroup) -> Bool {
        guard !isChecking, syncingReceiptID == nil else { return false }
        switch group {
        case .homebrew: return !installingBrew && !reviewingReceipts
        case .sparkle: return pendingSparkleBulk.isEmpty && !bulkCancelled
        case .appStore: return true
        case .other: return false
        }
    }

    /// Entry point for a section header's "全部升级" button.
    func upgradeAll(_ group: BulkUpgradeGroup) {
        guard canUpgrade(group) else { return }
        noticeMessage = nil
        errorMessage = nil
        switch group {
        case .appStore:
            guard !bulkTargets(for: .appStore).isEmpty else {
                errorMessage = L10n.text("UpdateModel.413f3808", "当前没有 App Store 来源的可用更新。"); return
            }
            Task { [weak self] in
                guard let outcome = await self?.openStoreUpdates() else { return }
                self?.noticeMessage = outcome.message
                if !outcome.didPostGesture { self?.errorMessage = outcome.message }
            }
        case .homebrew:
            let targets = bulkTargets(for: .homebrew)
            guard let plan = TerminalLauncher.brewUpgradePlan(records: targets) else {
                errorMessage = BulkUpgradeError.noTargets.localizedDescription; return
            }
            openTerminal(plan, targets: targets)
        case .sparkle:
            let targets = bulkTargets(for: .sparkle)
            guard !targets.isEmpty else { errorMessage = BulkUpgradeError.noTargets.localizedDescription; return }
            pendingSparkleBulk = targets
        case .other:
            break
        }
    }

    func confirmSparkleBulk() {
        let targets = pendingSparkleBulk
        guard !targets.isEmpty else {
            errorMessage = L10n.text("UpdateModel.099317e7", "没有待升级的 Sparkle 应用，请重新检查更新。")
            return
        }
        // Establish the session before clearing the sheet binding. Otherwise a
        // dismissal can be interpreted as cancellation before targets are used.
        let current = bulkTargets(for: .sparkle)
        guard !isChecking, !bulkCancelled, targets.count == current.count,
              zip(targets, current).allSatisfy({ old, new in
                  old.id == new.id && old.app == new.app && old.availableVersion == new.availableVersion
                      && old.availableBuild == new.availableBuild
              }) else {
            pendingSparkleBulk = []
            errorMessage = L10n.text("UpdateModel.56c088a1", "升级列表已变化，请重新确认。")
            return
        }
        runSparkleInstall(current)
        pendingSparkleBulk = []
    }

    func cancelSparkleBulkConfirmation() { pendingSparkleBulk = [] }

    func cancelBulkUpgrade() {
        guard isBulkRunning, !bulkCancelled else { return }
        // Sparkle cannot guarantee that extraction or installation can be
        // interrupted safely. Finish the active item and stop the queue.
        bulkCancelled = true
        bulkSession?.stopRequested = true
    }

    private func runSparkleInstall(_ targets: [UpdateRecord]) {
        let jobs = targets.map { SparkleJob(record: $0, prereleases: includePreReleases) }
        let newItems = targets.map { BulkUpgradeItem(id: $0.id, name: $0.name) }
        if isBulkRunning {
            sparkleQueue.append(contentsOf: jobs)
            for item in newItems {
                if let retry = bulkSession?.items.firstIndex(where: { $0.id == item.id }) {
                    bulkSession?.items[retry] = item
                } else { bulkSession?.items.append(item) }
            }
            upgradingName = L10n.text("UpdateModel.063041e2", "Sparkle 批量升级")
            return
        }
        sparkleQueue = jobs
        bulkCancelled = false
        isUpgrading = true
        upgradingName = targets.count == 1 ? targets[0].name : L10n.text("UpdateModel.063041e2", "Sparkle 批量升级")
        bulkSession = BulkUpgradeSession(group: .sparkle, items: newItems)
        Task { [weak self] in
            guard let self else { return }
            var next = 0
            while self.sparkleQueue.indices.contains(next), !self.bulkCancelled {
                let job = self.sparkleQueue[next]
                let record = job.record
                next += 1
                guard let index = self.bulkSession?.items.firstIndex(where: { $0.id == record.id }) else { continue }
                guard let app = record.app, let feed = app.feedURL else {
                    self.bulkSession?.items[index].state = .skipped
                    self.bulkSession?.items[index].message = L10n.text("UpdateModel.e81b4203", "缺少 Sparkle 更新源")
                    continue
                }
                self.bulkSession?.items[index].state = .running
                self.bulkSession?.items[index].phase = L10n.text("UpdateModel.b53be099", "准备中")
                let target = SparkleTarget(version: record.availableVersion, build: record.availableBuild)
                let outcome = await self.installSparkle(app, feed, job.prereleases, target) { [weak self] update in
                    guard let self, self.bulkSession?.items.indices.contains(index) == true,
                          self.bulkSession?.items[index].id == record.id else { return }
                    self.bulkSession?.items[index].apply(update)
                }
                self.bulkSession?.items[index].state = outcome.succeeded ? .succeeded : .failed
                self.bulkSession?.items[index].message = outcome.message
                if outcome.succeeded {
                    self.bulkSession?.items[index].fraction = 1
                }
            }
            if var session = self.bulkSession {
                for index in session.items.indices where session.items[index].state == .waiting {
                    session.items[index].state = .skipped
                    session.items[index].message = L10n.text("UpdateModel.231fe220", "未执行")
                }
                session.isFinished = true
                self.bulkSession = session
            }
            self.sparkleQueue = []
            self.bulkCancelled = false
            self.refreshRequested = false
            self.isUpgrading = false
            self.upgradingName = nil
            self.refreshAfterInstall(self)
        }
    }

    // MARK: - Custom sources (UpPear 1.3)

    func customRule(for app: AppInfo) -> CustomSourceRule? {
        CustomSourceCatalog.rule(for: app, in: customRules)
    }

    func customRules(for app: AppInfo) -> [CustomSourceRule] {
        CustomSourceCatalog.rules(for: app, in: customRules)
    }

    func canEditRule(_ rule: CustomSourceRule) -> Bool {
        !activeJobs.contains { job in
            guard let app = job.record.app else { return false }
            return rule.installationPath == app.id || rule.matches(app)
        }
    }

    func saveCustomRule(_ rule: CustomSourceRule) {
        guard canEditRule(rule) else { return }
        var updated = rule
        updated.updatedAt = Date()
        var rules = customRules
        if let index = rules.firstIndex(where: { $0.id == updated.id }) { rules[index] = updated }
        else { rules.append(updated) }
        customRules = rules
        persistCustomRules()
        noticeMessage = L10n.text("UpdateModel.22d32790", "已保存自定义来源「%1$@」，正在重新检查。", updated.displayName)
        checkNow()
    }

    func removeCustomRule(_ rule: CustomSourceRule) {
        guard canEditRule(rule) else { return }
        customRules.removeAll { $0.id == rule.id }
        persistCustomRules()
        noticeMessage = L10n.text("UpdateModel.5c9642bf", "已移除自定义来源「%1$@」。", rule.displayName)
        checkNow()
    }

    func setCustomRuleEnabled(_ rule: CustomSourceRule, enabled: Bool) {
        guard canEditRule(rule) else { return }
        guard let index = customRules.firstIndex(where: { $0.id == rule.id }) else { return }
        customRules[index].isEnabled = enabled
        customRules[index].updatedAt = Date()
        persistCustomRules()
        checkNow()
    }

    func copyCustomRule(_ rule: CustomSourceRule) -> CustomSourceRule {
        var copy = rule
        copy.id = UUID().uuidString
        copy.name = rule.displayName + L10n.text("UpdateModel.6ded4e17", " 副本")
        copy.updatedAt = Date()
        return copy
    }

    private func persistCustomRules() {
        do { defaults.set(try JSONEncoder().encode(customRules), forKey: "customSourceRules") }
        catch { errorMessage = L10n.text("UpdateModel.21624663", "自定义来源设置未能保存：%1$@", error.localizedDescription) }
    }

    // MARK: - Scan locations (UpPear 1.3)

    func addAppLocation(_ entry: AppLocationEntry) {
        var entries = appLocations
        guard !entries.contains(where: { $0.resolvedURL() == entry.resolvedURL() || $0.path == entry.path }) else {
            errorMessage = L10n.text("UpdateModel.d2861a1f", "这个位置已经添加过了。"); return
        }
        entries.append(entry)
        appLocations = entries
        persistAppLocations()
        noticeMessage = L10n.text("UpdateModel.2218a765", "已添加扫描位置：%1$@，正在重新检查。", entry.path)
        checkNow()
    }

    func removeAppLocation(_ entry: AppLocationEntry) {
        appLocations.removeAll { $0.id == entry.id }
        persistAppLocations()
        checkNow()
    }

    func setAppLocationEnabled(_ entry: AppLocationEntry, enabled: Bool) {
        guard let index = appLocations.firstIndex(where: { $0.id == entry.id }) else { return }
        appLocations[index].isEnabled = enabled
        persistAppLocations()
        checkNow()
    }

    private func persistAppLocations() {
        do { defaults.set(try JSONEncoder().encode(appLocations), forKey: "appLocations") }
        catch { errorMessage = L10n.text("UpdateModel.53fbfc82", "扫描位置设置未能保存：%1$@", error.localizedDescription) }
    }

    func githubBinding(for app: AppInfo) -> GitHubSourceBinding? {
        GitHubSourceBinding.resolve(githubBindings, apps: [app])[app.id]
    }

    func saveGitHubBinding(_ binding: GitHubSourceBinding) {
        guard !isChecking, !activeJobs.contains(where: { $0.record.id == binding.installationPath }) else { return }
        githubBindings.removeAll { $0.id == binding.id || $0.installationPath == binding.installationPath }
        githubBindings.append(binding)
        persistGitHubBindings()
        // Rebuild the full candidate set so a saved binding cannot erase the
        // original Homebrew ownership or a second available channel.
        checkNow()
    }

    func removeGitHubBinding(for app: AppInfo) {
        guard !isChecking, !activeJobs.contains(where: { $0.record.id == app.id }) else { return }
        let id = githubBinding(for: app)?.id
        githubBindings.removeAll { $0.installationPath == app.id || $0.id == id }
        persistGitHubBindings()
        checkNow()
    }

    private func persistGitHubBindings() {
        do { defaults.set(try JSONEncoder().encode(githubBindings), forKey: "githubSourceBindings") }
        catch { errorMessage = L10n.text("UpdateModel.f7d97e57", "GitHub 来源设置未能保存：%1$@", error.localizedDescription) }
    }

    func icon(for record: UpdateRecord) -> NSImage {
        if let image = icons[record.id] { return image }
        let image = (record.app ?? record.popClip?.host).map { NSWorkspace.shared.icon(forFile: $0.path.path) }
            ?? NSImage(systemSymbolName: "shippingbox", accessibilityDescription: record.source.title)!
        icons[record.id] = image
        return image
    }

    func setNotifications(_ enabled: Bool) {
        if !enabled { notifyNewUpdates = false; return }
        Task {
            do {
                notifyNewUpdates = try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
                if !notifyNewUpdates { errorMessage = L10n.text("UpdateModel.8001bcaf", "通知尚未获准，可在系统设置中允许 UpPear 通知。") }
            } catch { notifyNewUpdates = false; errorMessage = error.localizedDescription }
        }
    }

    func setLoginEnabled(_ enabled: Bool) {
        do {
            if enabled { try SMAppService.mainApp.register() }
            else { try SMAppService.mainApp.unregister() }
            loginEnabled = SMAppService.mainApp.status == .enabled
            if SMAppService.mainApp.status == .requiresApproval {
                errorMessage = L10n.text("UpdateModel.4d7fba39", "请在系统设置的登录项中允许 UpPear。")
                SMAppService.openSystemSettingsLoginItems()
            }
        } catch { loginEnabled = SMAppService.mainApp.status == .enabled; errorMessage = error.localizedDescription }
    }

    private func persist(_ snapshot: ScanSnapshot) {
        do {
            try FileManager.default.createDirectory(at: cacheURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            try encoder.encode(snapshot).write(to: cacheURL, options: .atomic)
        } catch { errorMessage = L10n.text("UpdateModel.5637c88b", "检查已完成，但结果未能保存：%1$@", error.localizedDescription) }
    }

    private func persistSkippedVersions() {
        do { defaults.set(try JSONEncoder().encode(skippedVersions), forKey: "skippedVersions") }
        catch { errorMessage = L10n.text("UpdateModel.9b862f85", "跳过设置未能保存：%1$@", error.localizedDescription) }
    }

    private func notifyIfNeeded(_ result: ScanSnapshot, previous: ScanSnapshot?) {
        guard notifyNewUpdates else { return }
        func fingerprint(_ record: UpdateRecord) -> String { record.id + "@" + (record.availableVersion ?? "") + "+" + (record.availableBuild ?? "") }
        let seen = Set(displayRecords(previous?.records ?? [], includeExpired: true)
            .filter { $0.state == .updateAvailable }.map(fingerprint))
        let newUpdates = displayRecords(result.records)
            .filter { $0.state == .updateAvailable && !seen.contains(fingerprint($0)) }
        guard !newUpdates.isEmpty else { return }
        let content = UNMutableNotificationContent()
        content.title = L10n.count("UpdateModel.30a65ada", "UpPear 发现 %lld 个新更新", newUpdates.count)
        content.body = ListFormatter.localizedString(byJoining: newUpdates.prefix(3).map(\.name)) + (newUpdates.count > 3 ? " …" : "")
        content.sound = .default
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "new-updates", content: content, trigger: nil))
    }

}
