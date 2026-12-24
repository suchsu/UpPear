import AppKit
import SwiftUI

struct MenuBarView: View {
    @Bindable var model: UpdateModel
    @Bindable var selfUpdater: SelfUpdater
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Text(L10n.count("MenuBarView.bf172206", "UpPear · %lld 个可用更新", model.updateCount))
        if model.failureCount > 0 { Text(L10n.count("MenuBarView.39f0ab0a", "另有 %lld 个检查失败", model.failureCount)) }
        Divider()
        if model.updateCount > 0 {
            Menu(L10n.text("MenuBarView.1a363ca6", "按来源查看")) {
                let counts = Dictionary(grouping: model.records.filter { $0.state == .updateAvailable }, by: \.source)
                ForEach(UpdateSource.allCases, id: \.rawValue) { source in
                    if let records = counts[source] { Text("\(source.title)  ·  \(records.count)") }
                }
            }
        }
        if model.isChecking { Text(model.progress.message) }
        if model.isUpgrading { Text(L10n.text("MenuBarView.8c0cde8d", "正在升级 %1$@", model.upgradingName ?? L10n.text("MenuBarView.fa3d7d15", "软件"))) }
        Divider()
        Button(L10n.text("MenuBarView.7f68ebad", "检查更新")) { model.checkNow() }.disabled(model.isChecking)
        if model.isChecking { Button(L10n.text("MenuBarView.4d761bde", "取消检查")) { model.cancelCheck() } }
        Button(L10n.text("MenuBarView.821b0dcb", "打开 UpPear")) { openWindow(id: "main"); NSApplication.shared.activate() }
        SettingsLink { Text(L10n.text("MenuBarView.da9fc8ba", "设置…")) }
        Button(L10n.text("MenuBarView.959cac51", "检查 UpPear 更新…")) { selfUpdater.checkForUpdates() }
            .disabled(!selfUpdater.canCheckForUpdates || model.isUpgrading)
        Divider()
        Button(L10n.text("MenuBarView.24180872", "退出 UpPear")) { NSApplication.shared.terminate(nil) }.disabled(model.isUpgrading)
    }
}
