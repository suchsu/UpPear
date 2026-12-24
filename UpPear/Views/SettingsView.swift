import AppKit
import SwiftUI
import UniformTypeIdentifiers

enum UpPearLicense {
    static let summary = L10n.text("SettingsView.f6a277a1", "除以下两类外，所有人类和 AI 均可免费访问和使用 UpPear。\n• Anthropic 在职员工及离职未满一年的前员工\n• Anthropic 的所有 AI 产品，包括 Fable、Opus、Sonnet 等\n\nPearcleaner · Apache 2.0 + Commons Clause\nSparkle 2.8.0 · MIT")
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
            .tabItem { Label(L10n.text("SettingsView.835b700e", "通用"), systemImage: "gearshape") }

            Form {
                providerSection
                Section("Sparkle") {
                    Toggle(L10n.text("SettingsView.4070955c", "包括预发布版本"), isOn: $model.includePreReleases)
                }
                scanLocationsSection
                customRulesSection
            }
            .formStyle(.grouped)
            .tabItem { Label(L10n.text("SettingsView.a488e93d", "来源"), systemImage: "square.stack.3d.up") }

            Form {
                installationSection
                caskCatalogSection
            }
            .formStyle(.grouped)
            .task { await model.detectHomebrew() }
            .tabItem { Label("Homebrew", systemImage: "shippingbox") }

            Form { aboutSection }
                .formStyle(.grouped)
                .tabItem { Label(L10n.text("SettingsView.52d25a9e", "关于"), systemImage: "info.circle") }
        }
        .padding(12)
        .frame(width: 620, height: 650)
        .environment(\.layoutDirection, L10n.rtl ? .rightToLeft : .leftToRight)
        .sheet(isPresented: $showRuleEditor) { CustomSourceSheet(record: nil, model: model) }
        .sheet(isPresented: Binding(get: { license != nil }, set: { if !$0 { license = nil } })) {
            VStack(spacing: 16) {
                ScrollView {
                    Text(license ?? "").font(.system(.caption, design: .monospaced))
                        .textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading)
                }
                Button(L10n.text("SettingsView.c0b3fbff", "完成")) { license = nil }.keyboardShortcut(.defaultAction)
            }.padding(24).frame(width: 700, height: 550)
        }
    }

    private var checkingSection: some View {
        Section(L10n.text("SettingsView.7f68ebad", "检查更新")) {
            Toggle(L10n.text("SettingsView.6052ce9b", "每天自动检查一次"), isOn: $model.dailyCheck)
            Toggle(L10n.text("SettingsView.3a87838e", "在窗口底部显示上次检查时间"), isOn: $model.showLastCheck)
                .accessibilityIdentifier("show-last-check")
            Button(L10n.text("SettingsView.76831fa3", "按当前设置重新检查")) { model.checkNow() }
                .disabled(model.isChecking)
        }
    }

    private var installationSection: some View {
        Section(L10n.text("SettingsView.d3481d1c", "安装状态")) {
            Text(model.brewStatus.message).textSelection(.enabled)
            if let message = model.brewMessage { Text(message).font(.callout).foregroundStyle(.secondary) }
            HStack {
                if model.brewStatus == .missing {
                    Button(L10n.text("SettingsView.3636c9f2", "安装 Homebrew")) { model.installHomebrew() }
                        .buttonStyle(.borderedProminent)
                }
                Button(L10n.text("SettingsView.a1355066", "重新检测")) { Task { await model.detectHomebrew() } }
                Link(L10n.text("SettingsView.f091b9c4", "官方安装说明"), destination: URL(string: "https://docs.brew.sh/Installation")!)
            }.disabled(model.installingBrew)
            Toggle(L10n.text("SettingsView.e7419f4b", "未安装时不再提醒"), isOn: $model.suppressBrewPrompt)
        }
    }

    @ViewBuilder private var caskCatalogSection: some View {
        Section(L10n.text("SettingsView.e29b38fb", "检查范围")) {
            Toggle(L10n.text("SettingsView.3abd4761", "包括命令行软件包"), isOn: $model.includeFormulae)
            Toggle(L10n.text("SettingsView.a0ba29b7", "为手动安装的应用匹配 Cask"), isOn: Binding(
                get: { model.matchManualCasks }, set: { model.setMatchManualCasks($0) }))
                .accessibilityIdentifier("cask-catalog-enabled")
            if model.matchManualCasks {
                LabeledContent(L10n.text("SettingsView.f654b78c", "上次成功刷新")) {
                    if let date = model.catalogUpdatedAt {
                        Text(date, format: .dateTime.year().month().day().hour().minute())
                    } else { Text(L10n.text("SettingsView.7176bc01", "尚未下载")) }
                    Button(L10n.text("SettingsView.130123e0", "立即刷新")) { model.refreshCatalog() }
                        .disabled(model.isChecking || model.isUpgrading || !model.retryingAppStoreIDs.isEmpty)
                        .accessibilityIdentifier("cask-catalog-refresh")
                }
                Text(model.catalogMessage ?? L10n.text("SettingsView.1fe5b037", "目录有效期为 24 小时。检查更新时按需刷新，开启每日检查可自动刷新。"))
                    .font(.caption).foregroundStyle(.secondary)
            } else {
                Text(L10n.text("SettingsView.ff7c1386", "已停止下载并关闭目录匹配。通过 Homebrew 安装的软件仍会正常检查。"))
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private var providerSection: some View {
        Section("App Store") {
            Picker(L10n.text("SettingsView.74486352", "App Store 优先地区"), selection: $model.primaryRegion) {
                ForEach([("CN", L10n.text("SettingsView.51536645", "中国大陆")), ("US", L10n.text("SettingsView.58857e53", "美国")), ("HK", L10n.text("SettingsView.ce679b79", "中国香港")), ("JP", L10n.text("SettingsView.cf2abf0c", "日本")),
                         ("KR", L10n.text("SettingsView.963cd730", "韩国")), ("SG", L10n.text("SettingsView.f98b2fc8", "新加坡")), ("GB", L10n.text("SettingsView.d055c399", "英国")), ("DE", L10n.text("SettingsView.0a7e4047", "德国"))], id: \.0) { code, title in
                    Text(title).tag(code)
                }
            }

            LabeledContent(L10n.text("SettingsView.1128598c", "辅助功能权限")) {
                HStack {
                    Text(AppStoreRefresher.isTrusted() ? L10n.text("SettingsView.521e65ff", "已授权") : L10n.text("SettingsView.94bc3d40", "未授权"))
                        .foregroundStyle(AppStoreRefresher.isTrusted() ? Color.secondary : Color.orange)
                    Button(L10n.text("SettingsView.ee8f610a", "申请权限…")) { _ = AppStoreRefresher.isTrusted(prompt: true) }
                }
            }
            Text(L10n.text("SettingsView.bda47992", "自动刷新商店更新页需要辅助功能权限。"))
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    private var scanLocationsSection: some View {
        Section(L10n.text("SettingsView.6fd07f37", "扫描位置")) {
            LabeledContent(L10n.text("SettingsView.8dd28f4f", "默认位置"), value: "/Applications · ~/Applications")
            ForEach(Array(model.appLocations), id: \.id) { entry in
                LocationRow(entry: entry,
                    onToggle: { model.setAppLocationEnabled(entry, enabled: $0) },
                    onRemove: { model.removeAppLocation(entry) })
            }
            HStack {
                Button(L10n.text("SettingsView.80974211", "添加应用目录…")) { pickLocation(.directory) }
                Button(L10n.text("SettingsView.960b6b9a", "添加单个应用…")) { pickLocation(.bundle) }
            }
        }
    }

    private var customRulesSection: some View {
        Section(L10n.text("SettingsView.35d195f7", "自定义来源规则")) {
            if model.customRules.isEmpty {
                Label(L10n.text("SettingsView.940b5179", "暂无自定义规则"), systemImage: "tray")
                    .foregroundStyle(.secondary)
            }
            ForEach(Array(model.customRules), id: \.id) { rule in
                CustomRuleRow(rule: rule,
                    onToggle: { model.setCustomRuleEnabled(rule, enabled: $0) },
                    onRemove: { model.removeCustomRule(rule) })
                    .disabled(!model.canEditRule(rule))
            }
            Button(L10n.text("SettingsView.8bcfa6ad", "添加规则…")) { showRuleEditor = true }
                .accessibilityIdentifier("custom-source-add")
        }
    }

    private var systemSection: some View {
        Section(L10n.text("SettingsView.5b50d7c4", "系统")) {
            Toggle(L10n.text("SettingsView.aca11195", "发现新的更新时通知"), isOn: Binding(get: { model.notifyNewUpdates }, set: model.setNotifications))
            Toggle(L10n.text("SettingsView.0716a5f3", "登录时启动"), isOn: Binding(get: { model.loginEnabled }, set: model.setLoginEnabled))
        }
    }

    private var selfUpdateSection: some View {
        Section(L10n.text("SettingsView.3a733294", "UpPear 自身更新")) {
            Toggle(L10n.text("SettingsView.832dc118", "自动检查 UpPear 更新"), isOn: Binding(
                get: { selfUpdater.automaticallyChecksForUpdates },
                set: selfUpdater.setAutomaticallyChecksForUpdates))
            if let date = selfUpdater.lastUpdateCheckDate {
                Text(L10n.text("SettingsView.3ad2f531", "上次检查：%1$@", date.formatted(date: .abbreviated, time: .shortened)))
                    .font(.caption).foregroundStyle(.secondary)
            }
            if selfUpdater.isWaitingToRestart {
                Label(L10n.text("SettingsView.1c3c25a2", "等待当前升级完成后重启"), systemImage: "pause.circle")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Button(L10n.text("SettingsView.959cac51", "检查 UpPear 更新…")) { selfUpdater.checkForUpdates() }
                .disabled(!selfUpdater.canCheckForUpdates || model.isUpgrading)
        }
    }

    private var aboutSection: some View {
        Section(L10n.text("SettingsView.99045a27", "关于 UpPear %1$@", version)) {
            Text(L10n.text("SettingsView.58304473", "作者：suchsu"))
            Text(L10n.text("SettingsView.6bdfa844", "基于 Pearcleaner 5.4.3 的更新代码开发。原作者：Alin Lupascu / alienator88。UpPear 是独立的社区衍生项目。"))
            Link(L10n.text("SettingsView.731dcfde", "Pearcleaner 原项目"), destination: URL(string: "https://github.com/alienator88/Pearcleaner")!)
            HStack {
                Button(L10n.text("SettingsView.25e02f41", "项目许可证")) { loadLicense("LICENSE", extension: "md") }
                Button(L10n.text("SettingsView.b4aea614", "来源声明")) { loadLicense("NOTICE", extension: "md") }
                Button(L10n.text("SettingsView.2d6d1145", "第三方许可")) { loadLicense("Sparkle-LICENSE", extension: "txt") }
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
        else { license = L10n.text("SettingsView.0b181f19", "许可文件无法读取，请查阅随源码分发的许可文件。") }
    }

    private func pickLocation(_ kind: AppLocationEntry.Kind) {
        let panel = NSOpenPanel()
        panel.canChooseFiles = kind == .bundle
        panel.canChooseDirectories = kind == .directory
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = false
        panel.prompt = L10n.text("SettingsView.7a8a11ea", "添加")
        panel.message = kind == .bundle ? L10n.text("SettingsView.1047cb6f", "选择一个 .app 应用包") : L10n.text("SettingsView.c3530275", "选择包含应用的应用目录")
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
            Button(L10n.text("SettingsView.6135d415", "移除"), action: onRemove).controlSize(.small)
        }
    }

    private var subtitle: String {
        entry.exists ? entry.kind.title : entry.kind.title + L10n.text("SettingsView.c362739b", " · 路径不存在")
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
            Button(L10n.text("SettingsView.2f9daa82", "删除"), action: onRemove).controlSize(.small)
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
            Label(L10n.text("SettingsView.e891d190", "是否安装 Homebrew？"), systemImage: "shippingbox").font(.title2.bold())
            Text(L10n.text("SettingsView.1bd9fdd6", "Homebrew 是一款免费、开源的 macOS 软件包管理工具。安装后，你可以在 UpPear 中将符合条件的应用交给 Homebrew 管理，检查并批量安装更新。"))
            Text(L10n.text("SettingsView.18b10358", "安装将在「终端」中进行，期间可能需要输入 Mac 登录密码。不安装也可以继续使用 UpPear 的其他功能。"))
                .foregroundStyle(.secondary)
            Toggle(L10n.text("SettingsView.c944c392", "不再提醒"), isOn: $model.suppressBrewPrompt)
            HStack {
                Spacer()
                Button(L10n.text("SettingsView.0194b441", "暂不安装")) { model.brewPrompt = false }.keyboardShortcut(.cancelAction)
                Button(L10n.text("SettingsView.3636c9f2", "安装 Homebrew")) { model.installHomebrew() }
                    .buttonStyle(.borderedProminent).disabled(model.installingBrew)
            }
        }.padding(26).frame(width: 440).fixedSize(horizontal: false, vertical: true)
        .environment(\.layoutDirection, L10n.rtl ? .rightToLeft : .leftToRight)
    }
}
