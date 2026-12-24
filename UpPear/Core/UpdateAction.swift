import Foundation

public enum UpdateAction: Sendable {
    case appStore(URL)
    case openApplication(URL)
    case sparkleInstall
    case brewUpgrade(BrewCommandPlan)
    case microsoftAutoUpdate(URL)
    case extensionDownload(URL)
    case officialPage(URL)
    case customEntry(URL)
    case steam(URL)
    case manual

    public var title: String {
        switch self {
        case .appStore: L10n.text("UpdateAction.803b4191", "打开 App Store")
        case .openApplication: L10n.text("UpdateAction.8924b903", "打开应用")
        case .sparkleInstall, .brewUpgrade: L10n.text("UpdateAction.3055a035", "更新")
        case .microsoftAutoUpdate: L10n.text("UpdateAction.991bb0c6", "打开 Microsoft AutoUpdate")
        case .extensionDownload: L10n.text("UpdateAction.c1969065", "下载兼容扩展")
        case .officialPage: L10n.text("UpdateAction.f71cdf18", "查看官方详情")
        case .customEntry: L10n.text("UpdateAction.db3a8663", "打开官方更新入口")
        case .steam: L10n.text("UpdateAction.667992b3", "打开 Steam")
        case .manual: L10n.text("UpdateAction.e0079d56", "手动检查")
        }
    }
}

public struct BrewCommandPlan: Sendable {
    public let executable: URL
    public let arguments: [String]
    public let packageName: String
    public var displayCommand: String {
        ([executable.path] + arguments).map(TerminalLauncher.shellQuote).joined(separator: " ")
    }
}

public enum ActionResolver {
    public static func action(for record: UpdateRecord, primaryRegion: String = "CN") -> UpdateAction {
        // Source identity outranks detections and any stale Homebrew metadata.
        if record.app?.isAppStore == true || record.source == .appStore {
            if record.app?.wrapped == true, record.state != .updateAvailable && record.state != .current && record.state != .failed,
               let app = record.app { return .openApplication(app.path) }
            if let id = record.adamID {
                let region = (record.foundInRegion ?? primaryRegion).lowercased()
                if region.range(of: "^[a-z]{2}$", options: .regularExpression) != nil,
                   let url = URL(string: "macappstore://itunes.apple.com/\(region)/app/id\(id)") {
                    return .appStore(url)
                }
            }
            return .appStore(URL(string: "macappstore://itunes.apple.com/WebObjects/MZStore.woa/wa/viewSoftwareUpdates")!)
        }
        if record.source == .sparkle, record.state == .updateAvailable,
           record.sparkleInformationOnly != true, let app = record.app,
           !app.isSetapp, app.feedURL != nil {
            return .sparkleInstall
        }
        if record.source == .steam {
            if let id = record.steam?.appID, id.range(of: #"^[1-9][0-9]{0,11}$"#, options: .regularExpression) != nil {
                return .steam(URL(string: "steam://nav/games/details/\(id)")!)
            }
            return .steam(URL(string: "steam://nav/downloads")!)
        }
        if record.source == .github, let info = record.github {
            // The first release uses a reviewable official page, not automatic
            // installation of an unverified binary selected by its filename.
            return .officialPage(record.releaseNotesURL ?? info.binding.repository.url.appendingPathComponent("releases"))
        }
        if record.source == .electron, let app = record.app { return .openApplication(app.path) }
        if record.source == .popClip {
            if record.state == .updateAvailable, let info = record.popClip, !info.isStale,
               info.compatibleVersion == record.availableVersion, let url = info.downloadURL,
               PopClipURLPolicy.isDownload(url) { return .extensionDownload(url) }
            if let url = record.popClip?.detailURL, PopClipURLPolicy.isOfficial(url) { return .officialPage(url) }
            return .officialPage(URL(string: "https://www.popclip.app/extensions/")!)
        }
        if record.source == .microsoftAutoUpdate {
            if let url = record.microsoft?.updaterURL { return .microsoftAutoUpdate(url) }
            // Ignored records can still open the updater without starting a check.
            if let updater = MicrosoftAutoUpdateChecker.installedUpdater() { return .microsoftAutoUpdate(updater.path) }
            return .officialPage(MicrosoftAutoUpdateChecker.supportURL)
        }
        if record.source == .vendor, let app = record.app, let source = VendorUpdateSource(app: app) {
            return .customEntry(source.updatePage)
        }
        if record.source == .custom, let info = record.custom {
            if let url = info.entryURL, ["http", "https"].contains(url.scheme?.lowercased() ?? "") {
                return .customEntry(url)
            }
            if let app = record.app { return .openApplication(app.path) }
            return .manual
        }
        if record.source == .caskReference, let url = record.homepage, url.scheme == "https" {
            return .officialPage(url)
        }
        if record.state == .updateAvailable, [.homebrewCask, .homebrewFormula].contains(record.source) {
            guard !record.isPinned, let executable = record.brewExecutable,
                  let package = record.packageName, validPackageName(package) else { return .manual }
            return .brewUpgrade(BrewCommandPlan(executable: executable,
                arguments: ["upgrade", record.source == .homebrewCask ? "--cask" : "--formula", package],
                packageName: package))
        }
        if let app = record.app { return .openApplication(app.path) }
        return .manual
    }

    static func validPackageName(_ name: String) -> Bool {
        name.wholeMatch(of: /[A-Za-z0-9][A-Za-z0-9@+._-]*(?:\/[A-Za-z0-9][A-Za-z0-9@+._-]*\/[A-Za-z0-9][A-Za-z0-9@+._-]*)?/) != nil
    }

    static func validCaskToken(_ name: String) -> Bool {
        name.wholeMatch(of: /[a-z0-9][a-z0-9@+._-]*/) != nil
    }
}
