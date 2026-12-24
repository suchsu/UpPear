// Added for UpPear 1.3: install a Sparkle update for *another* app.
//
// Sparkle 2 explicitly supports updating any Sparkle-based bundle from a
// different process by separating `hostBundle` from `applicationBundle`
// (the same mechanism its own sparkle-cli uses). UpPear therefore drives the
// target app's own updater with its own feed and public key: the appcast is
// still verified by the vendor's EdDSA key, nothing is downloaded from UpPear.
//
// UpPear's probe path only ever asks for update *information*; this path is the
// only place that answers `.install`, and it is always triggered by an explicit
// user action on a record UpPear already detected.
import Foundation
@preconcurrency import Sparkle

struct SparkleInstallOutcome: Sendable {
    let name: String
    let succeeded: Bool
    let message: String
}

/// Sparkle reports download and extraction independently. Keep the stage
/// typed so a change to display copy cannot change how progress is measured.
struct SparkleInstallProgress: Sendable {
    enum Phase: Sendable {
        case checking, starting, downloading, extracting, ready, installing
        var title: String {
            switch self {
            case .checking: L10n.text("SparkleInstallRunner.75acb0cb", "检查更新源")
            case .starting: L10n.text("SparkleInstallRunner.54196141", "开始下载")
            case .downloading: L10n.text("SparkleInstallRunner.4673a230", "下载")
            case .extracting: L10n.text("SparkleInstallRunner.09eb6850", "正在解压")
            case .ready: L10n.text("SparkleInstallRunner.adf67c50", "准备安装")
            case .installing: L10n.text("SparkleInstallRunner.afa17e72", "正在安装")
            }
        }
    }

    let phase: Phase
    var fraction: Double? = nil
    var detail: String = ""

    /// Estimated share of one installation, not elapsed time. Only the
    /// confirmed installation outcome completes the last two percent.
    var installationFraction: Double? {
        let measured = fraction.flatMap { $0.isFinite ? min(1, max(0, $0)) : nil }
        switch phase {
        case .checking, .starting: return nil
        case .downloading: return measured.map { 0.80 * $0 }
        case .extracting: return 0.80 + 0.15 * (measured ?? 0)
        case .ready: return 0.95
        case .installing: return 0.98
        }
    }
}

// The feed may change while a batch is waiting. Never approve a different
// release from the one shown when the user requested the update.
struct SparkleTarget: Sendable {
    let version: String?
    let build: String?

    func accepts(version: String, build: String) -> Bool {
        self.version == version && (self.build == nil || self.build == build)
    }
}

@MainActor
enum SparkleInstallRunner {
    /// Runs one full Sparkle cycle for `app`. Returns only when the cycle ends,
    /// the app is installed, or the watchdog fires.
    static func install(app: AppInfo, feedURL: URL, includePreReleases: Bool, target: SparkleTarget,
                        timeout: TimeInterval = 900,
                        progress: @escaping @MainActor (SparkleInstallProgress) -> Void = { _ in }) async -> SparkleInstallOutcome {
        let key = UUID()
        return await withCheckedContinuation { continuation in
            let operation = SparkleInstallOperation(key: key, app: app, target: target, feedURL: feedURL,
                includePreReleases: includePreReleases, timeout: timeout,
                progress: progress) { outcome in
                    continuation.resume(returning: outcome)
                }
            active[key] = operation
            operation.start()
        }
    }

    static func cancelAll() {
        for operation in active.values { operation.cancel() }
        active.removeAll()
    }

    fileprivate static var active: [UUID: SparkleInstallOperation] = [:]
}

@MainActor
private final class SparkleInstallOperation: NSObject, @preconcurrency SPUUserDriver, @preconcurrency SPUUpdaterDelegate {
    private let key: UUID
    private let app: AppInfo
    private let target: SparkleTarget
    private let feedURL: URL
    private let includePreReleases: Bool
    private let timeout: TimeInterval
    private let progress: @MainActor (SparkleInstallProgress) -> Void
    private let completion: (SparkleInstallOutcome) -> Void
    private var updater: SPUUpdater?
    private var watchdog: Task<Void, Never>?
    private var finished = false
    private var installedMessage: String?
    private var terminalMessage: String?
    private var downloadCancellation: (() -> Void)?
    private var expectedBytes: UInt64 = 0
    private var receivedBytes: UInt64 = 0
    private var lastReportedFraction: Double = -1

    init(key: UUID, app: AppInfo, target: SparkleTarget, feedURL: URL, includePreReleases: Bool, timeout: TimeInterval,
         progress: @escaping @MainActor (SparkleInstallProgress) -> Void,
         completion: @escaping (SparkleInstallOutcome) -> Void) {
        self.key = key
        self.app = app
        self.target = target
        self.feedURL = feedURL
        self.includePreReleases = includePreReleases
        self.timeout = timeout
        self.progress = progress
        self.completion = completion
        super.init()
    }

    func start() {
        guard let bundle = Bundle(url: app.bundlePath) else {
            finish(succeeded: false, message: L10n.text("SparkleInstallRunner.f3485eb9", "无法读取 %1$@ 的应用包。", app.appName))
            return
        }
        guard app.feedURL != nil else {
            finish(succeeded: false, message: L10n.text("SparkleInstallRunner.4c25adfb", "该应用没有声明 Sparkle 更新源。"))
            return
        }
        let updater = SPUUpdater(hostBundle: bundle, applicationBundle: bundle, userDriver: self, delegate: self)
        self.updater = updater
        do {
            try updater.start()
            // `checkForUpdates` performs a user-initiated cycle, which is what
            // allows an installation (a background check only downloads).
            progress(SparkleInstallProgress(phase: .checking))
            updater.checkForUpdates()
            watchdog = Task { [weak self] in
                guard let self else { return }
                try? await Task.sleep(for: .seconds(self.timeout))
                self.finish(succeeded: false, message: L10n.text("SparkleInstallRunner.2c39fcbf", "等待安装超时，未确认结果。"))
            }
        } catch {
            finish(succeeded: false, message: error.localizedDescription)
        }
    }

    func cancel() {
        downloadCancellation?()
        finish(succeeded: false, message: L10n.text("SparkleInstallRunner.2ad07a03", "已取消。"))
    }

    private func finish(succeeded: Bool, message: String) {
        guard !finished else { return }
        finished = true
        watchdog?.cancel()
        watchdog = nil
        updater = nil
        completion(SparkleInstallOutcome(name: app.appName, succeeded: succeeded, message: message))
        SparkleInstallRunner.active[key] = nil
    }

    /// Download progress is throttled: Sparkle reports every network chunk, and
    /// a 0.5 % granularity is smooth without flooding SwiftUI.
    private func reportDownload() {
        guard expectedBytes > 0 else {
            progress(SparkleInstallProgress(phase: .downloading,
                                            detail: receivedBytes > 0 ? Self.byteText(receivedBytes) : L10n.text("SparkleInstallRunner.369ca5e1", "正在下载…")))
            return
        }
        let fraction = min(max(Double(receivedBytes) / Double(expectedBytes), 0), 1)
        guard fraction - lastReportedFraction >= 0.005 || fraction >= 1 else { return }
        lastReportedFraction = fraction
        progress(SparkleInstallProgress(phase: .downloading, fraction: fraction,
                                        detail: "\(Self.byteText(receivedBytes)) / \(Self.byteText(expectedBytes))"))
    }

    private static func byteText(_ value: UInt64) -> String {
        ByteCountFormatter.string(fromByteCount: Int64(value), countStyle: .file)
    }

    // MARK: - SPUUpdaterDelegate

    func feedURLString(for updater: SPUUpdater) -> String? { feedURL.absoluteString }
    func allowedChannels(for updater: SPUUpdater) -> Set<String> {
        includePreReleases ? ["beta", "alpha", "nightly", "rc", "dev", "release"] : ["release"]
    }
    func updaterShouldPromptForPermissionToCheck(forUpdates updater: SPUUpdater) -> Bool { false }
    func allowedSystemProfileKeys(for updater: SPUUpdater) -> [String]? { [] }
    func updater(_ updater: SPUUpdater, mayPerform updateCheck: SPUUpdateCheck) throws {
        guard !finished else { throw CancellationError() }
    }
    func updater(_ updater: SPUUpdater, didFinishUpdateCycleFor updateCheck: SPUUpdateCheck, error: Error?) {
        guard !finished else { return }
        if let installedMessage {
            finish(succeeded: true, message: installedMessage)
        } else if let terminalMessage {
            finish(succeeded: false, message: terminalMessage)
        } else if let error {
            finish(succeeded: false, message: error.localizedDescription)
        } else {
            finish(succeeded: false, message: L10n.text("SparkleInstallRunner.9351f0b3", "更新流程结束，但未收到安装完成的确认。"))
        }
    }

    // MARK: - SPUUserDriver

    func show(_ request: SPUUpdatePermissionRequest, reply: @escaping (SUUpdatePermissionResponse) -> Void) {
        // Never silently enrol a third-party app into automatic checks.
        reply(SUUpdatePermissionResponse(automaticUpdateChecks: false, sendSystemProfile: false))
    }

    func showUserInitiatedUpdateCheck(cancellation: @escaping () -> Void) {
        progress(SparkleInstallProgress(phase: .checking))
    }

    func showUpdateFound(with appcastItem: SUAppcastItem, state: SPUUserUpdateState,
                         reply: @escaping (SPUUserUpdateChoice) -> Void) {
        guard !appcastItem.isInformationOnlyUpdate else {
            terminalMessage = L10n.text("SparkleInstallRunner.9b631b24", "此更新仅提供信息，请在应用中手动更新。")
            reply(.dismiss)
            return
        }
        guard target.accepts(version: appcastItem.displayVersionString, build: appcastItem.versionString) else {
            terminalMessage = L10n.text("UpdateModel.4da17caa", "更新信息已变化，请重新检查。")
            reply(.dismiss)
            return
        }
        progress(SparkleInstallProgress(phase: .starting, detail: L10n.text("SparkleInstallRunner.a669c9ed", "发现 %1$@", appcastItem.displayVersionString)))
        reply(.install)
    }

    func showUpdateReleaseNotes(with downloadData: SPUDownloadData) {}
    func showUpdateReleaseNotesFailedToDownloadWithError(_ error: Error) {}
    func showUpdateNotFoundWithError(_ error: Error, acknowledgement: @escaping () -> Void) {
        terminalMessage = L10n.text("SparkleInstallRunner.f2342453", "更新源没有可安装的新版本。")
        acknowledgement()
        finish(succeeded: false, message: terminalMessage ?? L10n.text("SparkleInstallRunner.a5bc1f62", "未找到更新。"))
    }
    func showUpdaterError(_ error: Error, acknowledgement: @escaping () -> Void) {
        terminalMessage = error.localizedDescription
        acknowledgement()
        finish(succeeded: false, message: terminalMessage ?? error.localizedDescription)
    }
    func showDownloadInitiated(cancellation: @escaping () -> Void) {
        downloadCancellation = cancellation
        expectedBytes = 0
        receivedBytes = 0
        lastReportedFraction = -1
        progress(SparkleInstallProgress(phase: .downloading, detail: L10n.text("SparkleInstallRunner.8be0ea36", "正在连接…")))
    }
    func showDownloadDidReceiveExpectedContentLength(_ expectedContentLength: UInt64) {
        expectedBytes = expectedContentLength
        reportDownload()
    }
    func showDownloadDidReceiveData(ofLength length: UInt64) {
        receivedBytes += length
        reportDownload()
    }
    func showDownloadDidStartExtractingUpdate() {
        downloadCancellation = nil
        expectedBytes = 0
        receivedBytes = 0
        progress(SparkleInstallProgress(phase: .extracting))
    }
    func showExtractionReceivedProgress(_ extractionProgress: Double) {
        progress(SparkleInstallProgress(phase: .extracting, fraction: extractionProgress))
    }
    func showReady(toInstallAndRelaunch reply: @escaping (SPUUserUpdateChoice) -> Void) {
        progress(SparkleInstallProgress(phase: .ready, detail: L10n.text("SparkleInstallRunner.a9c66c7d", "应用即将退出并替换")))
        reply(.install)
    }
    func showInstallingUpdate(withApplicationTerminated applicationTerminated: Bool,
                              retryTerminatingApplication: @escaping () -> Void) {
        progress(SparkleInstallProgress(phase: .installing,
                                         detail: applicationTerminated ? L10n.text("SparkleInstallRunner.9585e1db", "正在替换应用…") : L10n.text("SparkleInstallRunner.cebc8bda", "等待应用退出…")))
    }
    func showUpdateInstalledAndRelaunched(_ relaunched: Bool, acknowledgement: @escaping () -> Void) {
        installedMessage = relaunched ? L10n.text("SparkleInstallRunner.1d4e5f51", "已安装并重新启动。") : L10n.text("SparkleInstallRunner.45e92e40", "已安装。")
        acknowledgement()
        finish(succeeded: true, message: installedMessage ?? L10n.text("SparkleInstallRunner.45e92e40", "已安装。"))
    }
    func dismissUpdateInstallation() {
        // Sparkle calls this on both success and failure; the delegate and the
        // installation acknowledgement determine the actual outcome.
    }
    func showUpdateInFocus() {}
    func showCanCheck(forUpdates canCheckForUpdates: Bool) {}
    func dismissUserInitiatedUpdateCheck() {}
    func showSendingTerminationSignal() {}
}
