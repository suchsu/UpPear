// Added for UpPear 1.3: editor for one user-defined source rule.
//
// The editor never asks for code, only for facts: which app this rule is about,
// where the official version can be read, and where the user should be sent to
// finish an update. Every field is validated before it is saved.
import AppKit
import SwiftUI

struct CustomSourceSheet: View {
    let record: UpdateRecord?
    @Bindable var model: UpdateModel
    @Environment(\.dismiss) private var dismiss

    @State private var draft: CustomSourceRule
    @State private var error: String?
    @State private var testResult: UpdateRecord?
    @State private var testing = false
    @State private var testTask: Task<Void, Never>?

    init(record: UpdateRecord?, model: UpdateModel) {
        self.record = record
        self.model = model
        var initial = CustomSourceRule()
        if let record, let app = record.app {
            initial.name = app.appName
            initial.bundleIdentifierPattern = app.bundleIdentifier
            initial.installationPath = app.path.path
            if let existing = record.custom.flatMap({ info in model.customRules.first { $0.id == info.ruleID } }) {
                initial = existing
            } else if let existing = model.customRule(for: app) {
                initial = existing
            }
            if initial.entryURL.isEmpty { initial.entryURL = record.homepage?.absoluteString ?? "" }
        }
        _draft = State(initialValue: initial)
    }

    private var testApp: AppInfo? {
        if let app = record?.app, draft.matches(app) { return app }
        return model.records.compactMap(\.app).first { draft.matches($0) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(record == nil ? L10n.text("CustomSourceSheet.60550029", "新建自定义来源") : L10n.text("CustomSourceSheet.dd81dc4c", "自定义来源：%1$@", record?.name ?? ""))
                .font(.title2.bold())
            ScrollView {
                Form {
                    Section(L10n.text("CustomSourceSheet.1123245d", "规则")) {
                        TextField(L10n.text("CustomSourceSheet.d44e9b3d", "名称"), text: $draft.name, prompt: Text(L10n.text("CustomSourceSheet.93e0db36", "例如 官网下载页")))
                        Toggle(L10n.text("CustomSourceSheet.f4f0ead1", "启用"), isOn: $draft.isEnabled)
                    }
                    Section(L10n.text("CustomSourceSheet.903889eb", "匹配应用")) {
                        Text(L10n.text("CustomSourceSheet.4427e59e", "至少填写一项，多项须同时满足；普通文字按包含匹配，* 和 ? 按完整内容匹配。"))
                            .font(.caption).foregroundStyle(.secondary)
                        TextField(L10n.text("CustomSourceSheet.11c2f6bf", "应用标识符"), text: $draft.bundleIdentifierPattern, prompt: Text(L10n.text("CustomSourceSheet.8f6528c5", "com.example.app 或 com.example.*")))
                            .help(L10n.text("CustomSourceSheet.39fc7f7f", "不含通配符时按包含匹配；含通配符时匹配完整内容。"))
                        TextField(L10n.text("CustomSourceSheet.e4569e38", "应用名称"), text: $draft.appNamePattern, prompt: Text(L10n.text("CustomSourceSheet.b489623a", "显示名称的一部分")))
                        TextField(L10n.text("CustomSourceSheet.cf913841", "签名团队标识"), text: $draft.teamIdentifier, prompt: Text(L10n.text("CustomSourceSheet.572065be", "可选，适合区分同名的不同发行版")))
                        HStack {
                            TextField(L10n.text("CustomSourceSheet.f42dc9ac", "安装路径"), text: $draft.installationPath, prompt: Text(L10n.text("CustomSourceSheet.2ec32329", "/Applications/某个.app")))
                            if let app = record?.app {
                                Button(L10n.text("CustomSourceSheet.714d243c", "使用当前应用")) {
                                    draft.installationPath = app.path.path
                                    if draft.bundleIdentifierPattern.isEmpty { draft.bundleIdentifierPattern = app.bundleIdentifier }
                                    if draft.name.isEmpty { draft.name = app.appName }
                                    testResult = nil
                                }
                            }
                        }
                    }
                    Section(L10n.text("CustomSourceSheet.9ce0c490", "检查版本")) {
                        Picker(L10n.text("CustomSourceSheet.91697a02", "方式"), selection: $draft.probe.kind) {
                            ForEach(CustomProbeKind.allCases, id: \.self) { Text($0.title).tag($0) }
                        }
                        Text(draft.probe.kind.guidance).font(.caption).foregroundStyle(.secondary)
                        if draft.probe.kind.needsURL {
                            TextField(L10n.text("CustomSourceSheet.37aac5b4", "地址"), text: $draft.probe.url, prompt: Text(L10n.text("CustomSourceSheet.0e84ba84", "https://官方站点/更新说明或接口")))
                        }
                        if draft.probe.kind.needsPattern {
                            TextField(L10n.text("CustomSourceSheet.af33e628", "正则表达式"), text: $draft.probe.pattern,
                                      prompt: Text(L10n.text("CustomSourceSheet.1dd27907", "例如 %1$@", #"QuickLook[^\d]*(?:v|V)?([0-9]+(?:\.[0-9]+)+)"#)))
                            Text(L10n.text("CustomSourceSheet.b8ee4cd0", "留空时匹配首个版本号；填写正则时使用第一个捕获组。"))
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        if draft.probe.kind.needsKeyPath {
                            TextField(L10n.text("CustomSourceSheet.820fd760", "JSON 路径"), text: $draft.probe.keyPath, prompt: Text(L10n.text("CustomSourceSheet.3bcb2cd5", "latest.version 或 data.0.version")))
                        }
                        if draft.probe.kind.needsURL {
                            TextField(L10n.text("CustomSourceSheet.5c41924d", "User-Agent（可选）"), text: $draft.probe.userAgent, prompt: Text(L10n.text("CustomSourceSheet.723c1e8e", "仅在该站点拒绝默认 UA 时填写")))
                        }
                    }
                    Section(L10n.text("CustomSourceSheet.b60ad472", "更新入口")) {
                        TextField(L10n.text("CustomSourceSheet.37efd773", "官方更新/下载页面"), text: $draft.entryURL, prompt: Text("https://…"))
                        Text(L10n.text("CustomSourceSheet.100e7f0b", "留空时打开应用；UpPear 不会自动安装自定义来源的更新。"))
                            .font(.caption).foregroundStyle(.secondary)
                        TextField(L10n.text("CustomSourceSheet.daede988", "备注"), text: $draft.notes, prompt: Text(L10n.text("CustomSourceSheet.23f66090", "可选，例如：官网只提供整包下载")), axis: .vertical)
                            .lineLimit(1...3)
                    }
                    if let testResult {
                        Section(L10n.text("CustomSourceSheet.b91effb8", "测试结果")) {
                            LabeledContent(L10n.text("CustomSourceSheet.63c73c47", "应用"), value: testResult.name)
                            LabeledContent(L10n.text("CustomSourceSheet.5b854b2f", "本地版本"), value: testResult.installedVersion.isEmpty ? L10n.text("CustomSourceSheet.4d8c1c5b", "未知") : testResult.installedVersion)
                            LabeledContent(L10n.text("CustomSourceSheet.77f52d74", "来源版本"), value: testResult.availableVersion ?? L10n.text("CustomSourceSheet.e56277b5", "未获得"))
                            if let matched = testResult.custom?.matchedText {
                                LabeledContent(L10n.text("CustomSourceSheet.e5e6371d", "命中的文本"), value: matched)
                            }
                            LabeledContent(L10n.text("CustomSourceSheet.14163a5d", "结论"), value: testResult.statusTitle)
                            if !testResult.detail.isEmpty {
                                Text(testResult.detail).font(.callout)
                                    .foregroundStyle(testResult.state == .updateAvailable ? .green : .secondary)
                                    .textSelection(.enabled)
                            }
                        }
                    }
                }.formStyle(.grouped)
            }
            if let error { Text(error).font(.callout).foregroundStyle(.orange).textSelection(.enabled) }
            HStack {
                if record?.app != nil, let existing = model.customRules.first(where: { $0.id == draft.id }) {
                    Button(L10n.text("CustomSourceSheet.e1c8c7cf", "解除并删除这条规则")) {
                        model.removeCustomRule(existing); dismiss()
                    }.disabled(!model.canEditRule(existing))
                }
                Spacer()
                Button(testing ? L10n.text("CustomSourceSheet.3d7fedc0", "正在测试…") : L10n.text("CustomSourceSheet.6aa8f49c", "测试")) { runTest() }
                    .disabled(testing || testApp == nil)
                    .help(testApp == nil ? L10n.text("CustomSourceSheet.5632a0e4", "当前没有能匹配此规则的应用可供测试") : L10n.text("CustomSourceSheet.fb756e71", "用本机匹配到的应用执行一次检查"))
                Button(L10n.text("CustomSourceSheet.2cd0f3be", "取消")) { dismiss() }.keyboardShortcut(.cancelAction)
                Button(L10n.text("CustomSourceSheet.a3030bf8", "保存")) { save() }.buttonStyle(.borderedProminent)
                    .disabled(testing || !model.canEditRule(draft))
                    .accessibilityIdentifier("custom-source-save")
            }
        }
        .padding(24)
        .frame(width: 760, height: 640)
        .onChange(of: draft.probe.kind) { _, _ in testResult = nil }
        .onDisappear { testTask?.cancel() }
    }

    private func save() {
        do {
            try CustomSourceCatalog.validate(draft)
            if draft.name.trimmingCharacters(in: .whitespaces).isEmpty {
                draft.name = draft.bundleIdentifierPattern.isEmpty ? (draft.appNamePattern.isEmpty ? L10n.text("CustomSourceSheet.df0a8712", "自定义来源") : draft.appNamePattern) : draft.bundleIdentifierPattern
            }
            model.saveCustomRule(draft)
            dismiss()
        } catch { self.error = error.localizedDescription }
    }

    private func runTest() {
        guard let app = testApp else { return }
        do { try CustomSourceCatalog.validate(draft) } catch { self.error = error.localizedDescription; return }
        error = nil; testResult = nil; testing = true
        let rule = draft
        testTask?.cancel()
        testTask = Task {
            let result = await CustomSourceChecker.check(app: app, rule: rule)
            guard !Task.isCancelled else { return }
            testResult = result
            // A verdict of "update available" is expected; surface failures loudly.
            if result.state == .failed { self.error = result.detail }
            testing = false
        }
    }
}
