import Foundation

// Modified for UpPear 1.1: MAU owns its registered application channel;
// extension IDs stay independent from their host application's ignored ID.

public enum UpdateEngine {
    public static func scan(options: CheckOptions,
        progress: @escaping @Sendable (ScanProgress) async -> Void = { _ in }) async throws -> ScanSnapshot {
        await progress(ScanProgress(L10n.text("UpdateEngine.4870386b", "正在读取已安装应用…")))
        let roots = AppScanner.defaultRoots + options.appLocations.filter { $0.isEnabled && $0.kind == .directory }.map(\.url)
        let bundles = options.appLocations.filter { $0.isEnabled && $0.kind == .bundle }.map(\.url)
        let scan = await Task.detached(priority: .utility) {
            AppScanner.scan(roots: roots, extraBundles: bundles)
        }.value
        try Task.checkCancellation()
        let updater = MicrosoftAutoUpdateChecker.installedUpdater()
        var installedApps = scan.apps
        if let updater, !installedApps.contains(where: { $0.id == updater.id }) { installedApps.append(updater) }
        let allApps = installedApps
        let microsoftConfiguration = await MicrosoftAutoUpdateChecker.readConfiguration(updater: updater)
        try Task.checkCancellation()
        let steam = await Task.detached(priority: .utility) { SteamInventory.scan(apps: allApps) }.value
        let host = allApps.first { $0.bundleIdentifier == "com.pilotmoon.popclip" }
        let extensions = await Task.detached(priority: .utility) {
            host == nil ? PopClipInventory(extensions: [], warnings: []) : PopClipExtensionScanner.scan()
        }.value
        let inventory = await Task.detached(priority: .utility) {
            let status = await HomebrewInstallation.detect()
            guard case .installed(let brew) = status else {
                return BrewInventory(packages: [], warnings: [status.message])
            }
            return HomebrewUpdateChecker.loadInstalledPackages(apps: allApps, includeFormulae: options.includeFormulae,
                                                               brewExecutable: brew)
        }.value
        let activePackages = inventory.packages.filter { !HomebrewUpdateChecker.isRetiredCask($0.name, source: $0.source) }
        let microsoftIDs = Set(allApps.filter { MicrosoftAutoUpdateChecker.isCandidate($0, configuration: microsoftConfiguration) }.map(\.id))
        let packages = activePackages.filter { !options.ignoredIDs.contains($0.id) && !microsoftIDs.contains($0.id) && !steam.ownedApplicationIDs.contains($0.id) }
        let apps = allApps.filter { !options.ignoredIDs.contains($0.id) && !steam.ownedApplicationIDs.contains($0.id) }
        let masApps = apps.filter(\.isAppStore)
        let microsoftApps = apps.filter { microsoftIDs.contains($0.id) }
        let sparkleApps = apps.filter { !$0.isAppStore && !$0.isSetapp && $0.feedURL != nil && !microsoftIDs.contains($0.id) }
        let existingIDs = Set(packages.map(\.id) + masApps.map(\.id) + sparkleApps.map(\.id) + microsoftApps.map(\.id)).union(steam.ownedApplicationIDs)
        let bound = GitHubSourceBinding.resolve(options.githubBindings, apps: allApps)
        var githubTargets: [(AppInfo, GitHubSourceBinding)] = []
        var electronTargets: [(AppInfo, ElectronConfiguration)] = []
        var customTargets: [(AppInfo, CustomSourceRule)] = []
        var defaultRules: [String: String] = [:]
        var vendorTargets: [(AppInfo, VendorUpdateSource)] = []
        var discoveryErrors: [UpdateRecord] = []
        for app in apps where !app.isSetapp && !app.isAppStore && !microsoftIDs.contains(app.id) {
            // Managed apps only receive user-configured probes with a precise identity.
            // Never apply a broad name wildcard to a previously protected installation.
            let managed = existingIDs.contains(app.id)
            if !app.wrapped {
                let rules = CustomSourceCatalog.rules(for: app, in: options.customRules)
                if let preferred = CustomSourceCatalog.rule(for: app, in: rules) {
                    defaultRules[app.id] = preferred.id
                }
                for rule in rules where rule.isEnabled && (!managed || !rule.installationPath.isEmpty ||
                    rule.bundleIdentifierPattern == app.bundleIdentifier) {
                    customTargets.append((app, rule))
                }
                if let binding = bound[app.id] {
                    githubTargets.append((app, binding))
                } else if options.githubBindings.contains(where: { $0.installationPath == app.id }) ||
                            GitHubSourceBinding.requiresRelinking(options.githubBindings, app: app) {
                    discoveryErrors.append(UpdateRecord(app: app, source: .github, state: .unverified,
                        detail: L10n.text("UpdateEngine.1030adf0", "安装位置或身份已变化，请重新确认 GitHub 来源。")))
                    continue
                }
            }
            if let source = VendorUpdateSource(app: app) {
                vendorTargets.append((app, source))
                continue
            }
            do {
                if let config = try ElectronConfiguration.read(app: app) {
                    if let repository = config.repository {
                        guard bound[app.id] == nil else { continue }
                        var binding = GitHubSourceBinding(app: app, repository: repository,
                            evidence: L10n.text("UpdateEngine.3fec0fe5", "应用内标准 app-update 配置"), manuallySelected: false)
                        binding.tagPrefix = config.tagPrefix
                        if config.channel != "latest" {
                            binding.stream = .includingPrereleases
                            binding.requiredManifestAsset = config.channel + "-mac.yml"
                        }
                        githubTargets.append((app, binding))
                    } else { electronTargets.append((app, config)) }
                } else {
                    // Inspect explicit app metadata only for previously unmatched apps.
                    guard !managed, bound[app.id] == nil else { continue }
                    let explicit = SourceDiscovery.candidates(for: app).filter(\.isExplicitUpdateSource)
                    if explicit.count == 1, let candidate = explicit.first {
                        var binding = GitHubSourceBinding(app: app, repository: candidate.repository,
                            evidence: candidate.evidence, manuallySelected: false)
                        binding.assetPattern = candidate.assetPattern ?? ""
                        githubTargets.append((app, binding))
                    }
                }
            } catch {
                discoveryErrors.append(UpdateRecord(app: app, source: .electron, state: .unverified,
                    detail: L10n.text("UpdateEngine.02b4beac", "应用内更新配置暂不能解析：%1$@ 可手动指定 GitHub 来源。", error.localizedDescription)))
            }
        }
        let supportedIDs = existingIDs.union(githubTargets.map { $0.0.id }).union(electronTargets.map { $0.0.id })
            .union(customTargets.map { $0.0.id }).union(vendorTargets.map { $0.0.id }).union(discoveryErrors.map(\.id))
        var records = allApps.filter {
            !steam.ownedApplicationIDs.contains($0.id) && (options.ignoredIDs.contains($0.id) || !supportedIDs.contains($0.id))
        }.map { app in
            if options.ignoredIDs.contains(app.id) {
                return ignoredRecord(app: app, binding: bound[app.id],
                    package: activePackages.first { $0.id == app.id }, microsoft: microsoftIDs.contains(app.id))
            }
            return UpdateRecord(app: app, source: .unsupported, state: .unsupported,
                detail: app.isSetapp ? L10n.text("UpdateEngine.1feb93bc", "由 Setapp 管理。") : L10n.text("UpdateEngine.8f69f8ac", "尚未指定更新来源。"))
        }
        records += discoveryErrors
        let steamRecords = steam.records.map { original in
            var record = original
            if options.ignoredIDs.contains(record.id) || record.steam?.launchers.contains(where: { options.ignoredIDs.contains($0.standardizedFileURL.path) }) == true {
                record.state = .skipped; record.detail = L10n.text("UpdateEngine.6a3ed17e", "已从自动检查中忽略，可在详情中恢复。")
            }
            return record
        }
        records += activePackages.filter { options.ignoredIDs.contains($0.id) && $0.app == nil }.map { package in
            UpdateRecord(app: nil, source: package.source, state: .skipped, detail: L10n.text("UpdateEngine.a431f049", "已从自动检查中忽略。"),
                id: package.id, name: package.name, installedVersion: package.version,
                packageName: package.name, brewExecutable: package.brewExecutable, isPinned: package.isPinned)
        }
        let total = packages.count + masApps.count + sparkleApps.count + microsoftApps.count + extensions.extensions.count
            + githubTargets.count + electronTargets.count + customTargets.count + vendorTargets.count
            + steamRecords.filter(SteamUpdateChecker.isCheckable).count
        let counter = ProgressCounter(total: total, progress: progress)
        await progress(ScanProgress(L10n.text("UpdateEngine.92f078da", "正在查询更新源…"), total: total))
        async let storeResults = AppStoreUpdateChecker.checkAll(apps: masApps, primaryRegion: options.primaryRegion) { name in
            await counter.didCheck(name)
        }
        async let sparkleResults = checkInBatches(sparkleApps) { app in
            let result = await SparkleUpdateChecker.check(app: app, includePreReleases: options.includePreReleases)
            await counter.didCheck(app.appName)
            return result
        }
        async let brewResults = checkInBatches(packages, size: 8) { package in
            let result = await HomebrewUpdateChecker.check(package: package)
            await counter.didCheck(package.displayName ?? package.name)
            return result
        }
        async let microsoftResults: [UpdateRecord] = {
            let results = await MicrosoftAutoUpdateChecker.check(apps: microsoftApps, updater: updater, configuration: microsoftConfiguration)
            for record in results { await counter.didCheck(record.name) }
            return results
        }()
        async let popClipResults: [UpdateRecord] = {
            guard let host else { return [] }
            return await PopClipUpdateChecker.check(host: host, inventory: extensions, ignoredIDs: options.ignoredIDs) {
                await counter.didCheck("PopClip · \($0)")
            }
        }()
        let githubAPI = GitHubAPI.production()
        async let githubResults = checkInBatches(githubTargets) { app, binding in
            let result = await GitHubUpdateChecker.check(app: app, binding: binding, api: githubAPI)
            await counter.didCheck(app.appName); return result
        }
        async let electronResults = checkInBatches(electronTargets) { app, configuration in
            let result = await ElectronUpdateChecker.check(app: app, configuration: configuration)
            await counter.didCheck(app.appName); return result
        }
        async let steamResults = SteamUpdateChecker.check(records: steamRecords) { name in
            await counter.didCheck(name)
        }
        async let customResults = checkInBatches(customTargets) { app, rule in
            let result = await CustomSourceChecker.check(app: app, rule: rule)
            await counter.didCheck(app.appName); return result
        }
        async let vendorResults = checkInBatches(vendorTargets) { app, source in
            let result = await source.check(app: app)
            await counter.didCheck(app.appName)
            return result
        }
        let checked = await (storeResults, sparkleResults, brewResults, microsoftResults, popClipResults,
            githubResults, electronResults, steamResults, customResults, vendorResults)
        try Task.checkCancellation()
        records += checked.0 + checked.1 + checked.2 + checked.3 + checked.4 + checked.5 + checked.6 + checked.7 + checked.8
        records += checked.9
        await progress(ScanProgress(options.matchManualCasks ? L10n.text("UpdateEngine.fc804410", "正在核对应用归属和 Homebrew Cask 目录…") : L10n.text("UpdateEngine.543524ae", "正在核对应用归属…")))
        let fallback = await resolveFallback(records: merge(records: records, defaultRules: defaultRules), apps: allApps, cache: options.catalogCache,
                                             matchManualCasks: options.matchManualCasks)
        try Task.checkCancellation()
        let merged = fallback.records.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        let locationWarnings = AppLocationPolicy.warnings(for: options.appLocations)
        var snapshot = ScanSnapshot(records: merged,
            warnings: scan.warnings + inventory.warnings + extensions.warnings + steam.warnings + locationWarnings)
        snapshot.replaceCatalogWarnings(fallback.warnings)
        return snapshot
    }

    /// All explicit providers (including failed/ignored checks and Steam)
    /// have first refusal. Only untouched manual rows may become components
    /// or receive a reference. No part of this pass writes source bindings.
    static func resolveFallback(records: [UpdateRecord], apps: [AppInfo],
                                client: any HTTPClient = CaskCatalog.network, cache: CaskCatalogCache? = nil, matchManualCasks: Bool = true,
                                platform: CaskPlatform = .current) async -> (records: [UpdateRecord], warnings: [String]) {
        let manual = records.compactMap { record -> AppInfo? in
            guard record.source == .unsupported, record.state == .unsupported,
                  let app = record.app, !app.isSetapp, !app.isAppStore, app.feedURL == nil else { return nil }
            return app
        }
        let availableIDs = Set(records.map(\.id))
        let ownership = ComponentOwnership.resolve(apps: apps.filter { availableIDs.contains($0.id) }, manual: manual)
        let independent = manual.filter { !ownership.childIDs.contains($0.id) && ownership.children[$0.id] == nil }
        let result = matchManualCasks
            ? await CaskCatalog.lookup(independent, platform: platform, client: client, cache: cache)
            : CaskCatalog.Result()
        let resolved = records.compactMap { original -> UpdateRecord? in
            if ownership.childIDs.contains(original.id) { return nil }
            var record = result.references[original.id] ?? original
            record.managedComponents = ownership.children[record.id]
            return record
        }
        return (resolved, result.warnings)
    }

    static func ignoredRecord(app: AppInfo, binding: GitHubSourceBinding?, package: InstalledPackage?, microsoft: Bool) -> UpdateRecord {
        var record: UpdateRecord
        if app.isAppStore { record = UpdateRecord(app: app, source: .appStore, state: .skipped, detail: "") }
        else if microsoft { record = UpdateRecord(app: app, source: .microsoftAutoUpdate, state: .skipped, detail: "") }
        else if let package {
            record = UpdateRecord(app: app, source: package.source, state: .skipped, detail: "",
                packageName: package.name, brewExecutable: package.brewExecutable, isPinned: package.isPinned)
        } else if app.feedURL != nil { record = UpdateRecord(app: app, source: .sparkle, state: .skipped, detail: "") }
        else if let binding {
            record = UpdateRecord(app: app, source: .github, state: .skipped, detail: "")
            record.github = GitHubUpdateInfo(binding: binding, checkedAt: Date(), identityNote: L10n.text("UpdateEngine.7298ce77", "用户指定"))
        } else { record = SourceDiscovery.pendingRecord(for: app); record.state = .skipped }
        return record
    }

    static func merge(records: [UpdateRecord], defaultRules: [String: String] = [:]) -> [UpdateRecord] {
        let groups = Dictionary(grouping: records, by: \.id)
        return groups.values.compactMap { values in
            guard var chosen = preferredRecord(in: values, defaultRules: defaultRules) else { return nil }
            let casks = values.compactMap(\.caskRecord)
            if var inventory = casks.first(where: { $0.status != .current }) ?? casks.first {
                if casks.count > 1 && inventory.status != .current { inventory.status = .ownership }
                chosen.caskRecord = inventory
            }
            guard values.count > 1, chosen.canConfigureChannel else { return chosen }
            chosen.channelCandidates = values
            return chosen.choosing(channel: chosen.channelID)
        }
    }

    private static func preferredRecord(in values: [UpdateRecord], defaultRules: [String: String]) -> UpdateRecord? {
        if let mas = values.first(where: { $0.source == .appStore }) { return mas }
        if let microsoft = values.first(where: { $0.source == .microsoftAutoUpdate }) { return microsoft }
        // Preserve the existing automatic priority even when optional probes coexist.
        let managed = values.filter { $0.source == .homebrewCask || $0.source == .sparkle }
        if managed.isEmpty {
            if let manual = values.first(where: { $0.source == .github && $0.github?.binding.manuallySelected != false }) {
                return manual
            }
            if let custom = values.first(where: { $0.source == .custom && $0.custom?.ruleID == defaultRules[$0.id] })
                ?? values.first(where: { $0.source == .custom }) { return custom }
        }
        let values = managed.isEmpty ? values : managed
        let updates = values.filter { $0.state == .updateAvailable }
        if !updates.isEmpty {
            return updates.sorted {
                let first = CaskVersion($0.availableVersion ?? "")
                let second = CaskVersion($1.availableVersion ?? "")
                if first == second { return $0.source == .sparkle && $1.source != .sparkle }
                return first > second
            }.first
        }
        if let current = values.first(where: { $0.state == .current }) { return current }
        if let skipped = values.first(where: { $0.state == .skipped }) { return skipped }
        return values.first(where: { $0.state == .failed }) ?? values.first
    }
}

private actor ProgressCounter {
    private var completed = 0
    private let total: Int
    private let progress: @Sendable (ScanProgress) async -> Void
    init(total: Int, progress: @escaping @Sendable (ScanProgress) async -> Void) {
        self.total = total
        self.progress = progress
    }
    func didCheck(_ name: String) async {
        completed += 1
        await progress(ScanProgress(L10n.text("UpdateEngine.d5ed70ef", "已检查 %1$@", name), completed: completed, total: total))
    }
}
