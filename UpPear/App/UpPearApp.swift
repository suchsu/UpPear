// Modified for UpPear: keep fixture and screenshot automation outside production sources.
import AppKit
import SwiftUI

@main
struct UpPearApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @State private var model = UpdateModel()
    @State private var selfUpdater = SelfUpdater()

    var body: some Scene {
        Window("UpPear", id: "main") {
            MainWindow(model: model)
                .frame(minWidth: 780, minHeight: 540)
                .task {
                    delegate.isUpgradeInProgress = { model.isUpgrading }
                    selfUpdater.start(isUpgradeInProgress: { model.isUpgrading })
                    model.start()
                }
        }
        .defaultSize(width: 1000, height: 700)
        .commands {
            CommandGroup(replacing: .appInfo) {
                Button(L10n.text("UpPearApp.081b73e5", "关于 UpPear")) { delegate.showAbout() }
            }
            CommandGroup(after: .appInfo) {
                Button(L10n.text("UpPearApp.959cac51", "检查 UpPear 更新…")) { selfUpdater.checkForUpdates() }
                    .disabled(!selfUpdater.canCheckForUpdates || model.isUpgrading)
            }
            CommandGroup(after: .newItem) {
                Button(L10n.text("UpPearApp.e64da2a4", "检查软件更新")) { model.checkNow() }
                    .keyboardShortcut("r", modifiers: .command)
                    .disabled(model.isChecking)
            }
            CommandGroup(replacing: .appTermination) {
                Button(L10n.text("UpPearApp.24180872", "退出 UpPear")) { NSApplication.shared.terminate(nil) }
                    .keyboardShortcut("q", modifiers: .command).disabled(model.isUpgrading)
            }
        }
        MenuBarExtra {
            MenuBarView(model: model, selfUpdater: selfUpdater)
        } label: {
            Label(model.updateCount > 0 ? "\(model.updateCount)" : "UpPear", systemImage: "arrow.up.circle")
                .accessibilityIdentifier("uppear-status-item")
                .accessibilityLabel(L10n.count("UpPearApp.4eba20b5", "UpPear，%lld 个可用更新", model.updateCount))
        }
        Settings { SettingsView(model: model, selfUpdater: selfUpdater) }
    }

}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    var isUpgradeInProgress: @MainActor () -> Bool = { false }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        isUpgradeInProgress() ? .terminateCancel : .terminateNow
    }
    func showAbout() {
        NSApplication.shared.orderFrontStandardAboutPanel(options: [
            .applicationName: "UpPear",
            .applicationVersion: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "",
            .credits: NSAttributedString(string: L10n.text("UpPearApp.6f9c0cb1", "作者：suchsu\n基于 Pearcleaner 5.4.3 的更新功能\n原作者：Alin Lupascu / alienator88\n%1$@\n\nUpPear 是独立社区衍生项目。", UpPearLicense.summary))
        ])
    }
}
