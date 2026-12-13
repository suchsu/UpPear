import AppKit
import SwiftUI

struct MenuBarView: View {
    @Bindable var model: UpdateModel
    @Bindable var selfUpdater: SelfUpdater
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Text("UpPear · \(model.updateCount) 个可用更新")
        if model.failureCount > 0 { Text("另有 \(model.failureCount) 个检查失败") }
        Divider()
        if model.updateCount > 0 {
            Menu("按来源查看") {
                let counts = Dictionary(grouping: model.records.filter { $0.state == .updateAvailable }, by: \.source)
                ForEach(UpdateSource.allCases, id: \.rawValue) { source in
                    if let records = counts[source] { Text("\(source.title)  ·  \(records.count)") }
                }
            }
        }
        if model.isChecking { Text(model.progress.message) }
        if model.isUpgrading { Text("正在升级 \(model.upgradingName ?? "软件")") }
        Divider()
        Button("检查更新") { model.checkNow() }.disabled(model.isChecking || model.isUpgrading)
        if model.isChecking { Button("取消检查") { model.cancelCheck() } }
        Button("打开 UpPear") { openWindow(id: "main"); NSApplication.shared.activate() }
        SettingsLink { Text("设置…") }
        Button("检查 UpPear 更新…") { selfUpdater.checkForUpdates() }
            .disabled(!selfUpdater.canCheckForUpdates || model.isUpgrading)
        Divider()
        Button("退出 UpPear") { NSApplication.shared.terminate(nil) }.disabled(model.isUpgrading)
    }
}
