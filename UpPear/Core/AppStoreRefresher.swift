// Added for UpPear 1.3: bring the App Store update list forward and refresh it.
//
// The App Store updates pane only refreshes on a rubber-band overscroll driven
// by a trackpad gesture. A discrete mouse wheel (which a synthetic "scroll by
// N lines" event would be) cannot trigger it, and there is no public API. So the
// gesture is replayed the way a person performs it: continuous pixel-unit scroll
// events carrying began/changed/ended phases, released after the pull is held.
// This needs the Accessibility permission, which is requested on first use.
import AppKit
import ApplicationServices

@MainActor
enum AppStoreRefresher {
    static let bundleIdentifier = "com.apple.AppStore"
    static let updatesURL = URL(string: "macappstore://itunes.apple.com/WebObjects/MZStore.woa/wa/viewSoftwareUpdates")!

    struct Outcome: Sendable {
        let message: String
        let didPostGesture: Bool
    }

    static func isTrusted(prompt: Bool = false) -> Bool {
        // The documented key is stable; the imported constant is a mutable
        // global and cannot be touched from a concurrent context.
        let options = ["AXTrustedCheckOptionPrompt": prompt] as CFDictionary
        return AXIsProcessTrustedWithOptions(options)
    }

    static func openUpdatesAndRefresh() async -> Outcome {
        guard NSWorkspace.shared.open(updatesURL) else {
            return Outcome(message: L10n.text("AppStoreRefresher.d9d4a4df", "无法打开 App Store 更新页面。"), didPostGesture: false)
        }
        guard let application = await waitForApplication() else {
            return Outcome(message: L10n.text("AppStoreRefresher.5d1da624", "App Store 没有在预期时间内打开，请手动打开后点击「全部升级」重试。"), didPostGesture: false)
        }
        application.activate(options: [.activateAllWindows])
        // The update list is fetched after the tab appears; acting too early
        // would scroll an empty shell and never reach the overscroll threshold.
        try? await Task.sleep(for: .milliseconds(1500))

        guard isTrusted() else {
            _ = isTrusted(prompt: true)
            return Outcome(message: L10n.text("AppStoreRefresher.4588146a", "已打开 App Store 更新页面，但模拟下拉刷新需要「辅助功能」权限：请到系统设置 › 隐私与安全性 › 辅助功能中允许 UpPear，然后重试。"),
                           didPostGesture: false)
        }
        guard let frame = windowFrame(for: application.processIdentifier) else {
            return Outcome(message: L10n.text("AppStoreRefresher.ae883c14", "已打开 App Store 更新页面，但未找到可操作窗口。请在 App Store 窗口处于前台时重试。"),
                           didPostGesture: false)
        }
        application.activate(options: [.activateAllWindows])
        try? await Task.sleep(for: .milliseconds(400))
        await postPullToRefresh(in: frame)
        return Outcome(message: L10n.text("AppStoreRefresher.88424b3e", "已打开 App Store 更新页面并执行下拉刷新。稍后回到 UpPear 检查更新即可看到商店侧的结果。"),
                       didPostGesture: true)
    }

    private static func waitForApplication() async -> NSRunningApplication? {
        for _ in 0..<20 {
            if let running = NSRunningApplication.runningApplications(withBundleIdentifier: bundleIdentifier).first {
                return running
            }
            try? await Task.sleep(for: .milliseconds(250))
        }
        return nil
    }

    private static func windowFrame(for pid: pid_t) -> CGRect? {
        guard let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements],
                                                       kCGNullWindowID) as? [[String: Any]] else { return nil }
        var best: CGRect?
        for window in windows {
            guard (window[kCGWindowOwnerPID as String] as? pid_t) == pid,
                  (window[kCGWindowLayer as String] as? Int) == 0,
                  let bounds = window[kCGWindowBounds as String] as? [String: Any],
                  let frame = CGRect(dictionaryRepresentation: bounds as CFDictionary),
                  frame.width > 200, frame.height > 200 else { continue }
            if best == nil || frame.width * frame.height > best!.width * best!.height { best = frame }
        }
        return best
    }

    /// Replays one trackpad pull: began → 24 changed events → hold → ended.
    static func postPullToRefresh(in frame: CGRect) async {
        let point = CGPoint(x: frame.midX, y: frame.minY + frame.height * 0.35)
        CGWarpMouseCursorPosition(point)
        try? await Task.sleep(for: .milliseconds(120))
        let source = CGEventSource(stateID: .hidSystemState)

        func post(delta: Int64, phase: CGScrollPhase) {
            guard let event = CGEvent(scrollWheelEvent2Source: source, units: .pixel, wheelCount: 1,
                                      wheel1: Int32(clamping: delta), wheel2: 0, wheel3: 0) else { return }
            event.location = point
            event.setIntegerValueField(.scrollWheelEventIsContinuous, value: 1)
            event.setIntegerValueField(.scrollWheelEventScrollPhase, value: Int64(phase.rawValue))
            event.setIntegerValueField(.scrollWheelEventPointDeltaAxis1, value: delta)
            event.setIntegerValueField(.scrollWheelEventFixedPtDeltaAxis1, value: delta << 16)
            event.post(tap: .cghidEventTap)
        }

        post(delta: 0, phase: .began)
        for _ in 0..<24 {
            try? await Task.sleep(for: .milliseconds(12))
            post(delta: 9, phase: .changed)
        }
        // Hold the overscroll briefly: the refresh is triggered on release, the
        // same way a finger keeps the list pulled before letting go.
        try? await Task.sleep(for: .milliseconds(320))
        post(delta: 0, phase: .ended)
    }
}
