import Foundation

enum CaskAdoption {
    enum Availability: Equatable {
        case ready, missingBrew, wrongLocation, mismatch, existing, stale

        var explanation: String {
            switch self {
            case .ready: L10n.text("CaskAdoption.c41f28d6", "将在终端中执行 Adopt，由 Homebrew 校验内容是否一致。完成后请重新检查更新。")
            case .missingBrew: L10n.text("CaskAdoption.18dbb2d8", "未安装 Homebrew，仍可参考目录版本。")
            case .wrongLocation: L10n.text("CaskAdoption.b0adf6c2", "应用不在此 Cask 的预期安装位置，无法接管。")
            case .mismatch: L10n.text("CaskAdoption.cb656a7e", "版本或构建号不一致。请先通过原渠道更新，待版本一致后再接管。")
            case .existing: L10n.text("CaskAdoption.67805aa5", "已存在 Homebrew 安装记录，请重新检查更新以核实归属。")
            case .stale: L10n.text("CaskAdoption.2594f8d9", "应用或来源已变化，请重新检查更新。")
            }
        }
    }

    static func availability(_ record: UpdateRecord, brew: URL? = HomebrewUpdateChecker.executable,
                             applications: URL = URL(fileURLWithPath: "/Applications")) -> Availability {
        guard record.source == .caskReference, let app = record.app, let ref = record.caskReference,
              CaskCatalogCache.isFresh(ref.fetchedAt),
              [.current, .updateAvailable, .versionSkipped].contains(record.state),
              !app.isAppStore, !app.isSetapp, !app.wrapped, app.feedURL == nil,
              record.packageName == nil, ActionResolver.validCaskToken(ref.token),
              ref.destination == "/Applications/" + app.path.lastPathComponent else { return .stale }
        guard let brew, FileManager.default.isExecutableFile(atPath: brew.path) else { return .missingBrew }
        let room = brew.deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Caskroom")
        guard !FileManager.default.fileExists(atPath: room.appendingPathComponent(ref.token).path) else { return .existing }
        guard FileManager.default.fileExists(atPath: app.id),
              app.id == applications.appendingPathComponent(app.path.lastPathComponent).path,
              app.path.resolvingSymlinksInPath().path == app.id else { return .wrongLocation }
        guard record.state == .current, ref.version == app.appVersion, ref.build == nil || ref.build == app.appBuildNumber
        else { return .mismatch }
        return .ready
    }

    /// Re-read the bundle before dispatch, including its file identity. An
    /// earlier snapshot is never a receipt, even after a successful launch.
    static func command(_ record: UpdateRecord, brew: URL? = HomebrewUpdateChecker.executable,
                        applications: URL = URL(fileURLWithPath: "/Applications")) -> BrewCommandPlan? {
        guard let brew, availability(record, brew: brew, applications: applications) == .ready,
              let ref = record.caskReference, let app = record.app,
              let fresh = AppScanner.getAppInfo(atPath: app.path),
              SourceDiscovery.identify(fresh) == app,
              !HomebrewUpdateChecker.loadInstalledPackages(apps: [app], includeFormulae: false, brewExecutable: brew)
                  .packages.contains(where: { $0.app?.id == app.id }) else { return nil }
        return BrewCommandPlan(executable: brew, arguments: ["install", "--cask", "--adopt", ref.token], packageName: ref.token)
    }
}
