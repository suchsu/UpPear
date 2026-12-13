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
    var progress = ScanProgress("准备检查")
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
    typealias SparkleInstaller = @MainActor (AppInfo, URL, Bool, @escaping @MainActor (SparkleInstallProgress) -> Void) async -> SparkleInstallOutcome
    @ObservationIgnored var installSparkle: SparkleInstaller = { app, feed, prereleases, progress in
        guard let current = AppScanner.getAppInfo(atPath: app.path),
              SourceDiscovery.identify(current) == app, current.feedURL == feed else {
            return SparkleInstallOutcome(name: app.appName, succeeded: false, message: "应用或更新源已变化，请重新检查。")
        }
        return await SparkleInstallRunner.install(app: app, feedURL: feed,
                                                  includePreReleases: prereleases, progress: progress)
    }
    @ObservationIgnored var refreshAfterInstall: @MainActor (UpdateModel) -> Void = { $0.checkNow() }
    @ObservationIgnored private let appStoreChecker: @Sendable (AppInfo, String, Bool) async -> UpdateRecord
    @ObservationIgnored private var appStoreRetries: [String: (UUID, Task<Void, Never>)] = [:]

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
        guard !isChecking, !isUpgrading, pendingSparkleBulk.isEmpty, record.canConfigureChannel,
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
            if ignoredIDs.contains(record.id) {
                record.state = .skipped
                return record
            }
            if !includeExpired, let reference = record.caskReference, !CaskCatalogCache.isFresh(reference.fetchedAt),
               let app = record.app {
                return UpdateRecord(app: app, source: .unsupported, state: .unsupported,
                                    detail: "Cask 目录已过期，请刷新目录或重新检查更新。")
            }
            // Scans omit ignored targets. Restoring them is a local operation;
            // retain the row and wait for the next explicitly requested check.
            if record.state == .skipped {
                record.state = .unverified
                record.detail = "尚未检查。"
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
                detail: "当前检查结果中没有此项目，可在这里移除其跳过设置。", id: id, name: target.name,
                installedVersion: "", availableVersion: target.version, availableBuild: target.build)
        }
    }
    var needsCheck: Bool {
        snapshot.map { $0.schemaVersion != ScanSnapshot.currentSchemaVersion || Date().timeIntervalSince($0.completedAt) >= 86400 } ?? true
    }

    init(defaults: UserDefaults = .standard, cacheURL: URL? = nil,
         catalogCache: CaskCatalogCache = .standard,
         appStoreChecker: @escaping @Sendable (AppInfo, String, Bool) async -> UpdateRecord = {
             await AppStoreUpdateChecker.check(app: $0, primaryRegion: $1, refresh: $2)
         }) {
        self.defaults = defaults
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
        guard !isChecking, !isUpgrading else { return }
        cancelAppStoreRetries()
        isChecking = true
        errorMessage = nil
        lastAttempt = Date()
        progress = ScanProgress("正在准备检查…")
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
                let result = try await UpdateEngine.scan(options: scanOptions) { [weak self] progress in
                    await MainActor.run { self?.progress = progress }
                }
                try Task.checkCancellation()
                let previous = self.snapshot
                self.skippedVersions = UpdateSkipPolicy.retaining(self.skippedVersions, after: self.resolvedRecords(result.records))
                self.persistSkippedVersions()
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
                self.errorMessage = "检查已取消，上次完成的结果已保留。"
            } catch { self.errorMessage = error.localizedDescription }
            self.catalogUpdatedAt = self.catalogCache.updatedAt
            self.catalogMessage = self.snapshot?.warnings.first { $0.contains("Cask 目录") }
            if self.catalogMessage != nil { self.lastCatalogAttempt = Date() }
            self.isChecking = false
            self.checkTask = nil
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
        catch { errorMessage = "未能清除 Cask 目录缓存。\(error.localizedDescription)" }
        catalogUpdatedAt = nil
        catalogMessage = nil
        guard var updated = snapshot else { return }
        let before = updated.warnings.count
        updated.warnings.removeAll { $0.contains("Cask 目录") }
        guard before != updated.warnings.count || updated.records.contains(where: { $0.source == .caskReference }) else { return }
        updated.records = updated.records.map { record in
            guard record.source == .caskReference, let app = record.app else { return record }
            return UpdateRecord(app: app, source: .unsupported, state: .unsupported, detail: "尚未指定更新来源。")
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
        catalogMessage = "正在下载并核对目录…"
        progress = ScanProgress("正在刷新 Homebrew Cask 目录…")
        let candidates = (snapshot?.records ?? []).compactMap { record -> AppInfo? in
            guard record.managedComponents == nil, record.state != .skipped, !ignoredIDs.contains(record.id),
                  record.source == .caskReference || (record.source == .unsupported && record.state == .unsupported)
            else { return nil }
            return record.app
        }
        checkTask = Task { [weak self] in
            let result = await CaskCatalog.refresh(candidates, client: client, cache: cache)
            guard let self else { return }
            defer { self.isChecking = false; self.checkTask = nil }
            guard self.matchManualCasks else { return }
            self.catalogUpdatedAt = cache.updatedAt
            guard !Task.isCancelled else { self.catalogMessage = "已取消刷新。"; return }
            self.catalogMessage = result.warnings.first ?? "目录已刷新，已重新匹配手动安装的应用。"
            if !result.warnings.isEmpty, let date = cache.updatedAt, CaskCatalogCache.isFresh(date) {
                self.catalogMessage = "刷新失败，仍使用有效期内的目录。请稍后重试。"
                return
            }
            guard var updated = self.snapshot else { return }
            let previous = updated
            updated.warnings.removeAll { $0.contains("Cask 目录") }
            updated.warnings += result.warnings
            let ids = Set(candidates.map(\.id))
            for index in updated.records.indices {
                let record = updated.records[index]
                guard ids.contains(record.id), let app = record.app else { continue }
                if let replacement = result.references[record.id] { updated.records[index] = replacement }
                else if record.source == .caskReference {
                    updated.records[index] = UpdateRecord(app: app, source: .unsupported, state: .unsupported,
                        detail: "没有可核实的 Cask 版本参考。")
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
        guard !isChecking, !isUpgrading, record.source == .appStore, let app = record.app,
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
        guard !isChecking, !isUpgrading else { return }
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
        guard !isChecking, !isUpgrading, !ignoredIDs.contains(record.id),
              let target = SkippedUpdate(record: record) else { return }
        skippedVersions[record.id] = target
        persistSkippedVersions()
    }

    func restoreSkippedUpdate(_ record: UpdateRecord) {
        guard !isChecking, !isUpgrading else { return }
        skippedVersions.removeValue(forKey: record.id)
        persistSkippedVersions()
    }

    func performAction(_ record: UpdateRecord) {
        guard !isChecking, !isUpgrading else { return }
        switch ActionResolver.action(for: record, primaryRegion: primaryRegion) {
        case .appStore(let url):
            if !NSWorkspace.shared.open(url) { errorMessage = "无法打开 App Store。" }
        case .openApplication(let url), .microsoftAutoUpdate(let url):
            let configuration = NSWorkspace.OpenConfiguration()
            NSWorkspace.shared.openApplication(at: url, configuration: configuration) { [weak self] _, error in
                if let error { Task { @MainActor in self?.errorMessage = error.localizedDescription } }
            }
        case .sparkleInstall:
            guard pendingSparkleBulk.isEmpty, !isBulkRunning,
                  let target = bulkTargets(for: .sparkle).first(where: { $0.id == record.id }),
                  target.app == record.app, target.availableVersion == record.availableVersion,
                  target.availableBuild == record.availableBuild else {
                errorMessage = "更新信息已变化，请重新检查。"
                return
            }
            errorMessage = nil
            noticeMessage = nil
            runSparkleInstall([target])
        case .brewUpgrade(let command):
            openTerminal(for: record, command: command)
        case .extensionDownload(let url), .officialPage(let url), .customEntry(let url), .steam(let url):
            if !NSWorkspace.shared.open(url) { errorMessage = "无法打开官方更新入口。" }
        case .manual:
            errorMessage = record.isPinned ? "此 Formula 已固定版本。请在 Homebrew 中自行解除固定后再升级。"
                : "请使用软件或软件包的官方更新工具手动检查。"
        }
    }

    func adopt(_ record: UpdateRecord) {
        guard matchManualCasks, !isChecking, !isUpgrading, !ignoredIDs.contains(record.id) else { return }
        guard let command = CaskAdoption.command(record) else {
            let status = CaskAdoption.availability(record)
            errorMessage = (status == .ready ? CaskAdoption.Availability.stale : status).explanation
            return
        }
        openTerminal(for: record, command: command)
    }

    private func openTerminal(for record: UpdateRecord, command: BrewCommandPlan) {
        guard let plan = TerminalLauncher.single(command) else {
            errorMessage = "缺少有效的 Homebrew 软件包标识，请重新检查更新。"
            return
        }
        if let app = record.app,
           NSWorkspace.shared.runningApplications.contains(where: { $0.bundleURL?.resolvingSymlinksInPath().path == app.path.resolvingSymlinksInPath().path }) {
            errorMessage = "请先退出 \(record.name)，再通过 Homebrew 操作。"
            return
        }
        openTerminal(plan)
    }

    private func openTerminal(_ plan: TerminalLauncher.Plan) {
        noticeMessage = nil
        errorMessage = nil
        Task { [weak self] in
            do {
                _ = try await TerminalLauncher.open(plan)
                self?.noticeMessage = "已打开终端（\(plan.title)）。请查看终端结果，完成后重新检查更新以核实状态。"
            } catch { self?.errorMessage = "无法启动终端操作。\(error.localizedDescription)" }
        }
    }

    // MARK: - Bulk upgrade (UpPear 1.3)

    var isBulkRunning: Bool { bulkSession.map { !$0.isFinished } ?? false }

    func bulkTargets(for group: BulkUpgradeGroup) -> [UpdateRecord] {
        switch group {
        case .appStore: BulkUpgradePlanner.appStoreTargets(in: records)
        case .homebrew: BulkUpgradePlanner.brewTargets(in: records)
        case .sparkle: BulkUpgradePlanner.sparkleTargets(in: records)
        case .other: []
        }
    }

    /// Entry point for a section header's "全部升级" button.
    func upgradeAll(_ group: BulkUpgradeGroup) {
        guard !isChecking, !isUpgrading, !isBulkRunning else { return }
        noticeMessage = nil
        errorMessage = nil
        switch group {
        case .appStore:
            guard !bulkTargets(for: .appStore).isEmpty else {
                errorMessage = "当前没有 App Store 来源的可用更新。"; return
            }
            Task { [weak self] in
                let outcome = await AppStoreRefresher.openUpdatesAndRefresh()
                self?.noticeMessage = outcome.message
                if !outcome.didPostGesture { self?.errorMessage = outcome.message }
            }
        case .homebrew:
            guard let plan = TerminalLauncher.brewUpgradePlan(records: records) else {
                errorMessage = BulkUpgradeError.noTargets.localizedDescription; return
            }
            openTerminal(plan)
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
            errorMessage = "没有待升级的 Sparkle 应用，请重新检查更新。"
            return
        }
        // Establish the session before clearing the sheet binding. Otherwise a
        // dismissal can be interpreted as cancellation before targets are used.
        let current = bulkTargets(for: .sparkle)
        guard !isChecking, !isUpgrading, targets.count == current.count,
              zip(targets, current).allSatisfy({ old, new in
                  old.id == new.id && old.app == new.app && old.availableVersion == new.availableVersion
                      && old.availableBuild == new.availableBuild
              }) else {
            pendingSparkleBulk = []
            errorMessage = "升级列表已变化，请重新确认。"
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
        let prereleases = includePreReleases
        bulkCancelled = false
        isUpgrading = true
        upgradingName = targets.count == 1 ? targets[0].name : "Sparkle 批量升级"
        bulkSession = BulkUpgradeSession(group: .sparkle,
            items: targets.map { BulkUpgradeItem(id: $0.id, name: $0.name) })
        Task { [weak self] in
            guard let self else { return }
            for (index, record) in targets.enumerated() {
                guard !self.bulkCancelled else { break }
                guard let app = record.app, let feed = app.feedURL else {
                    self.bulkSession?.items[index].state = .skipped
                    self.bulkSession?.items[index].message = "缺少 Sparkle 更新源"
                    continue
                }
                self.bulkSession?.items[index].state = .running
                self.bulkSession?.items[index].phase = "准备中"
                let outcome = await self.installSparkle(app, feed, prereleases) { [weak self] update in
                    guard let self, self.bulkSession?.items.indices.contains(index) == true,
                          self.bulkSession?.items[index].id == record.id else { return }
                    self.bulkSession?.items[index].apply(update)
                }
                self.bulkSession?.items[index].state = outcome.succeeded ? .succeeded : .failed
                self.bulkSession?.items[index].message = outcome.message
                if outcome.succeeded { self.bulkSession?.items[index].fraction = 1 }
            }
            if var session = self.bulkSession {
                for index in session.items.indices where session.items[index].state == .waiting {
                    session.items[index].state = .skipped
                    session.items[index].message = "未执行"
                }
                session.isFinished = true
                self.bulkSession = session
            }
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

    func saveCustomRule(_ rule: CustomSourceRule) {
        var updated = rule
        updated.updatedAt = Date()
        var rules = customRules
        if let index = rules.firstIndex(where: { $0.id == updated.id }) { rules[index] = updated }
        else { rules.append(updated) }
        customRules = rules
        persistCustomRules()
        noticeMessage = "已保存自定义来源「\(updated.displayName)」，正在重新检查。"
        checkNow()
    }

    func removeCustomRule(_ rule: CustomSourceRule) {
        customRules.removeAll { $0.id == rule.id }
        persistCustomRules()
        noticeMessage = "已移除自定义来源「\(rule.displayName)」。"
        checkNow()
    }

    func setCustomRuleEnabled(_ rule: CustomSourceRule, enabled: Bool) {
        guard let index = customRules.firstIndex(where: { $0.id == rule.id }) else { return }
        customRules[index].isEnabled = enabled
        customRules[index].updatedAt = Date()
        persistCustomRules()
        checkNow()
    }

    func copyCustomRule(_ rule: CustomSourceRule) -> CustomSourceRule {
        var copy = rule
        copy.id = UUID().uuidString
        copy.name = rule.displayName + " 副本"
        copy.updatedAt = Date()
        return copy
    }

    private func persistCustomRules() {
        do { defaults.set(try JSONEncoder().encode(customRules), forKey: "customSourceRules") }
        catch { errorMessage = "自定义来源设置未能保存：\(error.localizedDescription)" }
    }

    // MARK: - Scan locations (UpPear 1.3)

    func addAppLocation(_ entry: AppLocationEntry) {
        var entries = appLocations
        guard !entries.contains(where: { $0.resolvedURL() == entry.resolvedURL() || $0.path == entry.path }) else {
            errorMessage = "这个位置已经添加过了。"; return
        }
        entries.append(entry)
        appLocations = entries
        persistAppLocations()
        noticeMessage = "已添加扫描位置：\(entry.path)，正在重新检查。"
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
        catch { errorMessage = "扫描位置设置未能保存：\(error.localizedDescription)" }
    }

    func githubBinding(for app: AppInfo) -> GitHubSourceBinding? {
        GitHubSourceBinding.resolve(githubBindings, apps: [app])[app.id]
    }

    func saveGitHubBinding(_ binding: GitHubSourceBinding) {
        guard !isChecking, !isUpgrading else { return }
        githubBindings.removeAll { $0.id == binding.id || $0.installationPath == binding.installationPath }
        githubBindings.append(binding)
        persistGitHubBindings()
        // Rebuild the full candidate set so a saved binding cannot erase the
        // original Homebrew ownership or a second available channel.
        checkNow()
    }

    func removeGitHubBinding(for app: AppInfo) {
        guard !isChecking, !isUpgrading else { return }
        let id = githubBinding(for: app)?.id
        githubBindings.removeAll { $0.installationPath == app.id || $0.id == id }
        persistGitHubBindings()
        checkNow()
    }

    private func persistGitHubBindings() {
        do { defaults.set(try JSONEncoder().encode(githubBindings), forKey: "githubSourceBindings") }
        catch { errorMessage = "GitHub 来源设置未能保存：\(error.localizedDescription)" }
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
                if !notifyNewUpdates { errorMessage = "通知尚未获准，可在系统设置中允许 UpPear 通知。" }
            } catch { notifyNewUpdates = false; errorMessage = error.localizedDescription }
        }
    }

    func setLoginEnabled(_ enabled: Bool) {
        do {
            if enabled { try SMAppService.mainApp.register() }
            else { try SMAppService.mainApp.unregister() }
            loginEnabled = SMAppService.mainApp.status == .enabled
            if SMAppService.mainApp.status == .requiresApproval {
                errorMessage = "请在系统设置的登录项中允许 UpPear。"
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
        } catch { errorMessage = "检查已完成，但结果未能保存：\(error.localizedDescription)" }
    }

    private func persistSkippedVersions() {
        do { defaults.set(try JSONEncoder().encode(skippedVersions), forKey: "skippedVersions") }
        catch { errorMessage = "跳过设置未能保存：\(error.localizedDescription)" }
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
        content.title = "UpPear 发现 \(newUpdates.count) 个新更新"
        content.body = newUpdates.prefix(3).map(\.name).joined(separator: "、") + (newUpdates.count > 3 ? "等" : "")
        content.sound = .default
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "new-updates", content: content, trigger: nil))
    }

}
