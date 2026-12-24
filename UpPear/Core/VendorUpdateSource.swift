import Foundation

enum VendorUpdateSource: String, Sendable {
    case qq = "com.tencent.qq"
    case qwenWorkCN = "cn.qwenwork.desktop.mac"
    case qwenWork = "com.qwenwork.desktop.mac"

    init?(app: AppInfo) {
        guard !app.isAppStore, !app.isSetapp, app.feedURL == nil else { return nil }
        self.init(rawValue: app.bundleIdentifier)
    }

    var updatePage: URL {
        switch self {
        case .qq: URL(string: "https://im.qq.com/index/#/macos")!
        case .qwenWorkCN: URL(string: "https://qwenwork.cn/download")!
        case .qwenWork: URL(string: "https://qwenwork.ai/download")!
        }
    }

    private var releaseNotesPage: URL? {
        switch self {
        case .qq: nil
        case .qwenWorkCN: URL(string: "https://docs.qwenwork.cn/release-notes/desktop")!
        case .qwenWork: URL(string: "https://docs.qwenwork.ai/release-notes/desktop")!
        }
    }

    private var probe: CustomVersionProbe {
        switch self {
        case .qq:
            CustomVersionProbe(kind: .json,
                url: "https://qq-web.cdn-go.cn/im.qq.com_new/latest/rainbow/pcConfig.json", keyPath: "macOS.version")
        case .qwenWorkCN:
            CustomVersionProbe(kind: .webpage, url: "https://docs.qwenwork.cn/release-notes/desktop.md",
                pattern: #"<Update\b[^>]*\sdescription="千问办公\s+([0-9]+(?:\.[0-9]+){2,3})""#)
        case .qwenWork:
            CustomVersionProbe(kind: .webpage, url: "https://docs.qwenwork.ai/release-notes/desktop.md",
                pattern: #"<Update\b[^>]*\sdescription="QwenWork\s+v?([0-9]+(?:\.[0-9]+){1,3})""#)
        }
    }

    func pendingRecord(for app: AppInfo) -> UpdateRecord {
        UpdateRecord(app: app, source: .vendor, state: .unverified, detail: L10n.text("VendorUpdateSource.8c2fcb2b", "尚未检查。"),
            releaseNotesURL: releaseNotesPage)
    }

    func check(app: AppInfo, client: any HTTPClient = NetworkClient()) async -> UpdateRecord {
        var record = pendingRecord(for: app)
        let configuration = probe
        do {
            guard case .version(let published, _) = try await CustomSourceChecker.probe(
                kind: configuration.kind, probe: configuration, app: app, client: client),
                // QQ appends the supported processor names to its version string.
                let (version, _) = CustomSourceChecker.extract(published,
                    pattern: #"^([0-9]+(?:\.[0-9]+){1,3})(?:\s+\([^()]*\))?$"#) else {
                throw CheckError.noMetadata
            }
            record.availableVersion = version
            guard let installed = ReleaseVersion.normalized(app.appVersion) else {
                record.detail = L10n.text("VendorUpdateSource.f3cb23e7", "无法读取可比较的本地版本号。")
                return record
            }
            if ReleaseVersion.newer(version, than: installed) {
                record.state = .updateAvailable
                record.detail = L10n.text("VendorUpdateSource.fe64dae5", "厂商已发布新版本。")
            } else {
                record.state = .current
                record.detail = L10n.text("VendorUpdateSource.584475e4", "厂商未发布更高版本。")
            }
        } catch {
            record.state = .failed
            record.detail = error.localizedDescription
        }
        return record
    }
}
