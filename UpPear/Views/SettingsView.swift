import AppKit
import SwiftUI
import UniformTypeIdentifiers

enum UpPearLicense {
    static let summary = """
    除以下两类外，所有人类和 AI 均可免费访问和使用 UpPear。
    • Anthropic 在职员工及离职未满一年的前员工
    • Anthropic 的所有 AI 产品，包括 Fable、Opus、Sonnet 等

    Pearcleaner · Apache 2.0 + Commons Clause
    Sparkle 2.8.0 · MIT
    """
}

struct SettingsView: View {
    @Bindable var model: UpdateModel
    @Bindable var selfUpdater: SelfUpdater
    @State private var license: String?
    @State private var showRuleEditor = false

    var body: some View {
        TabView {
            Form {
                checkingSection
                systemSection
                selfUpdateSection
            }
            .formStyle(.grouped)
            .tabItem { Label("通用", systemImage: "gearshape") }

            Form {
                providerSection
                Section("Sparkle") {
                    Toggle("包括预发布版本", isOn: $model.includePreReleases)
                }
                scanLocationsSection
                customRulesSection
            }
            .formStyle(.grouped)
            .tabItem { Label("来源", systemImage: "square.stack.3d.up") }

            Form {
                installationSection
                caskCatalogSection
            }
            .formStyle(.grouped)
            .task { await model.detectHomebrew() }
            .tabItem { Label("Homebrew", systemImage: "shippingbox") }

            Form { aboutSection }
                .formStyle(.grouped)
                .tabItem { Label("关于", systemImage: "info.circle") }
        }
        .padding(12)
        .frame(width: 620, height: 650)
        .sheet(isPresented: $showRuleEditor) { CustomSourceSheet(record: nil, model: model) }
        .sheet(isPresented: Binding(get: { license != nil }, set: { if !$0 { license = nil } })) {
            VStack(spacing: 16) {
                ScrollView {
                    Text(license ?? "").font(.system(.caption, design: .monospaced))
                        .textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading)
                }
                Button("完成") { license = nil }.keyboardShortcut(.defaultAction)
            }.padding(24).frame(width: 700, height: 550)
        }
    }

    private var checkingSection: some View {
        Section("检查更新") {
            Toggle("每天自动检查一次", isOn: $model.dailyCheck)
            Toggle("在窗口底部显示上次检查时间", isOn: $model.showLastCheck)
                .accessibilityIdentifier("show-last-check")
            Button("按当前设置重新检查") { model.checkNow() }
                .disabled(model.isChecking)
        }
    }

    private var installationSection: some View {
        Section("安装状态") {
            Text(model.brewStatus.message).textSelection(.enabled)
            if let message = model.brewMessage { Text(message).font(.callout).foregroundStyle(.secondary) }
            HStack {
                if model.brewStatus == .missing {
                    Button("安装 Homebrew") { model.installHomebrew() }
                        .buttonStyle(.borderedProminent)
                }
                Button("重新检测") { Task { await model.detectHomebrew() } }
                Link("官方安装说明", destination: URL(string: "https://docs.brew.sh/Installation")!)
            }.disabled(model.installingBrew)
            Toggle("未安装时不再提醒", isOn: $model.suppressBrewPrompt)
        }
    }

    @ViewBuilder private var caskCatalogSection: some View {
        Section("检查范围") {
            Toggle("包括命令行软件包", isOn: $model.includeFormulae)
            Toggle("为手动安装的应用匹配 Cask", isOn: Binding(
                get: { model.matchManualCasks }, set: { model.setMatchManualCasks($0) }))
                .accessibilityIdentifier("cask-catalog-enabled")
            if model.matchManualCasks {
                LabeledContent("上次成功刷新") {
                    if let date = model.catalogUpdatedAt {
                        Text(date, format: .dateTime.year().month().day().hour().minute())
                    } else { Text("尚未下载") }
                    Button("立即刷新") { model.refreshCatalog() }
                        .disabled(model.isChecking || model.isUpgrading || !model.retryingAppStoreIDs.isEmpty)
                        .accessibilityIdentifier("cask-catalog-refresh")
                }
                Text(model.catalogMessage ?? "目录有效期为 24 小时。检查更新时按需刷新，开启每日检查可自动刷新。")
                    .font(.caption).foregroundStyle(.secondary)
            } else {
                Text("已停止下载并关闭目录匹配。通过 Homebrew 安装的软件仍会正常检查。")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private var providerSection: some View {
        Section("App Store") {
            Picker("App Store 优先地区", selection: $model.primaryRegion) {
                ForEach([("CN", "中国大陆"), ("US", "美国"), ("HK", "中国香港"), ("JP", "日本"),
                         ("KR", "韩国"), ("SG", "新加坡"), ("GB", "英国"), ("DE", "德国")], id: \.0) { code, title in
                    Text(title).tag(code)
                }
            }

            LabeledContent("辅助功能权限") {
                HStack {
                    Text(AppStoreRefresher.isTrusted() ? "已授权" : "未授权")
                        .foregroundStyle(AppStoreRefresher.isTrusted() ? Color.secondary : Color.orange)
                    Button("申请权限…") { _ = AppStoreRefresher.isTrusted(prompt: true) }
                }
            }
            Text("自动刷新商店更新页需要辅助功能权限。")
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    private var scanLocationsSection: some View {
        Section("扫描位置") {
            LabeledContent("默认位置", value: "/Applications · ~/Applications")
            ForEach(Array(model.appLocations), id: \.id) { entry in
                LocationRow(entry: entry,
                    onToggle: { model.setAppLocationEnabled(entry, enabled: $0) },
                    onRemove: { model.removeAppLocation(entry) })
            }
            HStack {
                Button("添加应用目录…") { pickLocation(.directory) }
                Button("添加单个应用…") { pickLocation(.bundle) }
            }
        }
    }

    private var customRulesSection: some View {
        Section("自定义来源规则") {
            if model.customRules.isEmpty {
                Label("暂无自定义规则", systemImage: "tray")
                    .foregroundStyle(.secondary)
            }
            ForEach(Array(model.customRules), id: \.id) { rule in
                CustomRuleRow(rule: rule,
                    onToggle: { model.setCustomRuleEnabled(rule, enabled: $0) },
                    onRemove: { model.removeCustomRule(rule) })
                    .disabled(!model.canEditRule(rule))
            }
            Button("添加规则…") { showRuleEditor = true }
                .accessibilityIdentifier("custom-source-add")
        }
    }

    private var systemSection: some View {
        Section("系统") {
            Toggle("发现新的更新时通知", isOn: Binding(get: { model.notifyNewUpdates }, set: model.setNotifications))
            Toggle("登录时启动", isOn: Binding(get: { model.loginEnabled }, set: model.setLoginEnabled))
        }
    }

    private var selfUpdateSection: some View {
        Section("UpPear 自身更新") {
            Toggle("自动检查 UpPear 更新", isOn: Binding(
                get: { selfUpdater.automaticallyChecksForUpdates },
                set: selfUpdater.setAutomaticallyChecksForUpdates))
            if let date = selfUpdater.lastUpdateCheckDate {
                Text("上次检查：\(date.formatted(date: .abbreviated, time: .shortened))")
                    .font(.caption).foregroundStyle(.secondary)
            }
            if selfUpdater.isWaitingToRestart {
                Label("等待当前升级完成后重启", systemImage: "pause.circle")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Button("检查 UpPear 更新…") { selfUpdater.checkForUpdates() }
                .disabled(!selfUpdater.canCheckForUpdates || model.isUpgrading)
        }
    }

    private var aboutSection: some View {
        Section("关于 UpPear \(version)") {
            Text("作者：suchsu")
            Text("基于 Pearcleaner 5.4.3 的更新代码开发。原作者：Alin Lupascu / alienator88。UpPear 是独立的社区衍生项目。")
            Link("Pearcleaner 原项目", destination: URL(string: "https://github.com/alienator88/Pearcleaner")!)
            HStack {
                Button("项目许可证") { loadLicense("LICENSE", extension: "md") }
                Button("来源声明") { loadLicense("NOTICE", extension: "md") }
                Button("第三方许可") { loadLicense("Sparkle-LICENSE", extension: "txt") }
            }
            Text(UpPearLicense.summary)
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "2.0.0"
    }

    private func loadLicense(_ name: String, extension ext: String) {
        if let url = Bundle.main.url(forResource: name, withExtension: ext),
           let content = try? String(contentsOf: url, encoding: .utf8) { license = content }
        else { license = "许可文件无法读取，请查阅随源码分发的许可文件。" }
    }

    private func pickLocation(_ kind: AppLocationEntry.Kind) {
        let panel = NSOpenPanel()
        panel.canChooseFiles = kind == .bundle
        panel.canChooseDirectories = kind == .directory
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = false
        panel.prompt = "添加"
        panel.message = kind == .bundle ? "选择一个 .app 应用包" : "选择包含应用的应用目录"
        if kind == .bundle { panel.allowedContentTypes = [.application] }
        guard panel.runModal() == .OK, let url = panel.url else { return }
        model.addAppLocation(AppLocationEntry(path: url.path, kind: kind))
    }
}

private struct LocationRow: View {
    let entry: AppLocationEntry
    let onToggle: @MainActor @Sendable (Bool) -> Void
    let onRemove: () -> Void

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Toggle("", isOn: Binding(get: { entry.isEnabled }, set: onToggle))
                .labelsHidden().toggleStyle(.switch).controlSize(.mini)
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.path).font(.callout).lineLimit(1).truncationMode(.middle)
                Text(subtitle).font(.caption).foregroundStyle(entry.exists ? Color.secondary : Color.orange)
            }
            Spacer()
            Button("移除", action: onRemove).controlSize(.small)
        }
    }

    private var subtitle: String {
        entry.exists ? entry.kind.title : entry.kind.title + " · 路径不存在"
    }
}

private struct CustomRuleRow: View {
    let rule: CustomSourceRule
    let onToggle: @MainActor @Sendable (Bool) -> Void
    let onRemove: () -> Void

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Toggle("", isOn: Binding(get: { rule.isEnabled }, set: onToggle))
                .labelsHidden().toggleStyle(.switch).controlSize(.mini)
            VStack(alignment: .leading, spacing: 2) {
                Text(rule.displayName)
                Text(subtitle).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Button("删除", action: onRemove).controlSize(.small)
        }
    }

    private var subtitle: String {
        rule.identitySummary + " · " + rule.probe.kind.title
    }
}

struct HomebrewPrompt: View {
    @Bindable var model: UpdateModel

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Label("是否安装 Homebrew？", systemImage: "shippingbox").font(.title2.bold())
            Text("Homebrew 是一款免费、开源的 macOS 软件包管理工具。安装后，你可以在 UpPear 中将符合条件的应用交给 Homebrew 管理，检查并批量安装更新。")
            Text("安装将在「终端」中进行，期间可能需要输入 Mac 登录密码。不安装也可以继续使用 UpPear 的其他功能。")
                .foregroundStyle(.secondary)
            Toggle("不再提醒", isOn: $model.suppressBrewPrompt)
            HStack {
                Spacer()
                Button("暂不安装") { model.brewPrompt = false }.keyboardShortcut(.cancelAction)
                Button("安装 Homebrew") { model.installHomebrew() }
                    .buttonStyle(.borderedProminent).disabled(model.installingBrew)
            }
        }.padding(26).frame(width: 440).fixedSize(horizontal: false, vertical: true)
    }
}
