import SwiftUI

struct GitHubSourceSheet: View {
    let record: UpdateRecord
    @Bindable var model: UpdateModel
    @Environment(\.dismiss) private var dismiss
    @State private var repository = ""
    @State private var branch = ""
    @State private var pinnedTag = ""
    @State private var tagPrefix = ""
    @State private var assetPattern = ""
    @State private var baseline = ""
    @State private var stream: GitHubReleaseStream = .stable
    @State private var preview: UpdateRecord?
    @State private var previewBinding: GitHubSourceBinding?
    @State private var error: String?
    @State private var checking = false
    @State private var candidates: [SourceCandidate] = []
    @State private var loaded = false
    @State private var showAdvanced = false
    @State private var assetChoices: [String] = []
    @State private var savedChoices: [GitHubSourceBinding] = []
    @State private var selectedPriorBinding: GitHubSourceBinding?
    @State private var previewTask: Task<Void, Never>?

    private var fingerprint: String {
        [repository, branch, pinnedTag, tagPrefix, assetPattern, baseline, stream.rawValue].joined(separator: "\n")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(L10n.text("GitHubSourceSheet.47853d36", "指定 GitHub 更新来源")).font(.title2.bold())
            Text(record.name + " · " + record.installedVersion).foregroundStyle(.secondary)
            ScrollView {
                Form {
                    Section(L10n.text("GitHubSourceSheet.89b2ecbe", "仓库")) {
                        TextField(L10n.text("GitHubSourceSheet.6ce29b51", "GitHub 链接或 owner/repo"), text: $repository)
                            .accessibilityIdentifier("github-repository")
                        if !savedChoices.isEmpty {
                            Menu(L10n.text("GitHubSourceSheet.dced81af", "已保存的来源")) {
                                ForEach(savedChoices) { binding in
                                    Button(binding.repository.slug + " · " + (binding.branch.isEmpty ? binding.stream.title : binding.branch)) {
                                        adopt(binding)
                                    }
                                }
                            }
                        }
                        if !candidates.isEmpty {
                            Menu(L10n.text("GitHubSourceSheet.6bccadbd", "从应用内项目链接选择")) {
                                ForEach(candidates) { candidate in
                                    Button(candidate.repository.slug) {
                                        repository = candidate.repository.slug
                                        assetPattern = candidate.assetPattern ?? ""
                                    }.help(candidate.evidence)
                                }
                            }
                        }
                    }
                    Section(L10n.text("GitHubSourceSheet.e0e704b3", "发行版")) {
                        Picker(L10n.text("GitHubSourceSheet.fe946c8a", "发布流"), selection: $stream) {
                            ForEach(GitHubReleaseStream.allCases, id: \.self) { Text($0.title).tag($0) }
                        }
                        if !assetChoices.isEmpty {
                            Picker(L10n.text("GitHubSourceSheet.4ef515ab", "安装包"), selection: $assetPattern) {
                                Text(L10n.text("GitHubSourceSheet.db9773fa", "自动选择")).tag("")
                                if !assetPattern.isEmpty, !assetChoices.contains(assetPattern) {
                                    Text(assetPattern).tag(assetPattern)
                                }
                                ForEach(assetChoices, id: \.self) { Text($0).tag($0) }
                            }
                        }
                        DisclosureGroup(L10n.text("GitHubSourceSheet.91a61fdd", "高级选项"), isExpanded: $showAdvanced) {
                            TextField(L10n.text("GitHubSourceSheet.a251448a", "分支"), text: $branch, prompt: Text(L10n.text("GitHubSourceSheet.bc3355be", "任意分支")))
                            TextField(L10n.text("GitHubSourceSheet.85c1f1ee", "固定标签"), text: $pinnedTag, prompt: Text(L10n.text("GitHubSourceSheet.832e0e3a", "跟随新版")))
                            TextField(L10n.text("GitHubSourceSheet.4331e043", "标签前缀"), text: $tagPrefix, prompt: Text(L10n.text("GitHubSourceSheet.0bc793c3", "例如 desktop-v")))
                            TextField(L10n.text("GitHubSourceSheet.6a4d57d3", "安装包规则"), text: $assetPattern, prompt: Text(L10n.text("GitHubSourceSheet.dac5416f", "例如 *mac*arm64*.dmg")))
                            TextField(L10n.text("GitHubSourceSheet.95674fa7", "已安装的发行版本"), text: $baseline, prompt: Text(record.installedVersion))
                        }
                    }
                    if let preview {
                        Section(L10n.text("GitHubSourceSheet.0ae4ad56", "检查预览")) {
                            LabeledContent(L10n.text("GitHubSourceSheet.5f76b2bf", "版本"), value: "\(record.installedVersion) → \(preview.availableVersion ?? L10n.text("GitHubSourceSheet.a8b0bd9c", "待确认"))")
                            LabeledContent(L10n.text("GitHubSourceSheet.6320b4a8", "状态"), value: preview.state.title)
                            if let info = preview.github {
                                LabeledContent(L10n.text("GitHubSourceSheet.89b2ecbe", "仓库"), value: info.binding.repository.slug)
                                LabeledContent(L10n.text("GitHubSourceSheet.7645dd9f", "分支 / 发布流"), value: (info.binding.branch.isEmpty ? L10n.text("GitHubSourceSheet.37d7daab", "未限定分支") : info.binding.branch) + " · " + info.binding.stream.title)
                                LabeledContent("tag", value: info.releaseTag ?? L10n.text("GitHubSourceSheet.1c6022b7", "未匹配"))
                                LabeledContent(L10n.text("GitHubSourceSheet.faa3e87e", "产物"), value: info.assetName ?? L10n.text("GitHubSourceSheet.ef68a268", "未确认，请指定规则"))
                            }
                            if [.failed, .unverified, .incompatible].contains(preview.state) {
                                Text(preview.detail).font(.callout).foregroundStyle(.orange).textSelection(.enabled)
                            }
                        }
                    }
                }.formStyle(.grouped)
            }
            if let error { Text(error).foregroundStyle(.orange).font(.callout) }
            HStack {
                if let app = record.app, model.githubBinding(for: app) != nil {
                    Button(L10n.text("GitHubSourceSheet.4259c99a", "解除手动绑定")) { model.removeGitHubBinding(for: app); dismiss() }
                        .disabled(!model.canSelectChannel(record))
                }
                Spacer()
                Button(L10n.text("GitHubSourceSheet.2cd0f3be", "取消")) { dismiss() }.keyboardShortcut(.cancelAction)
                Button(checking ? L10n.text("GitHubSourceSheet.6b72c3d6", "正在检查…") : L10n.text("GitHubSourceSheet.64a7bd6c", "检查并预览")) { checkPreview() }
                    .disabled(checking || repository.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .accessibilityIdentifier("github-preview")
                Button(L10n.text("GitHubSourceSheet.9c63dfbc", "保存来源")) {
                    guard let binding = previewBinding else { return }
                    model.saveGitHubBinding(binding); dismiss()
                }.buttonStyle(.borderedProminent).disabled(previewBinding == nil || checking || !model.canSelectChannel(record))
                    .accessibilityIdentifier("github-save")
            }
        }.padding(24).frame(width: 700, height: 600)
        .onAppear { load() }
        .onChange(of: fingerprint) { _, _ in
            preview = nil; previewBinding = nil; error = nil
            previewTask?.cancel(); previewTask = nil; checking = false
        }
        .onDisappear { previewTask?.cancel() }
    }

    private func load() {
        guard !loaded, let original = record.app else { return }; loaded = true
        let app = SourceDiscovery.identify(original)
        candidates = SourceDiscovery.candidates(for: app)
        savedChoices = model.githubBindings.filter {
            $0.installationPath == app.id || ($0.matchesIdentity(app) && !FileManager.default.fileExists(atPath: $0.installationPath))
        }
        if let binding = model.githubBinding(for: app) ?? record.github?.binding {
            adopt(binding)
        } else if savedChoices.count == 1, let binding = savedChoices.first { adopt(binding) }
        else if savedChoices.isEmpty, candidates.count == 1, let candidate = candidates.first {
            repository = candidate.repository.slug; assetPattern = candidate.assetPattern ?? ""
        }
    }

    private func adopt(_ binding: GitHubSourceBinding) {
        selectedPriorBinding = binding
        repository = binding.repository.slug; branch = binding.branch; pinnedTag = binding.pinnedTag
        tagPrefix = binding.tagPrefix; assetPattern = binding.assetPattern
        baseline = binding.installedReleaseVersion; stream = binding.stream
    }

    private func checkPreview() {
        guard let original = record.app else { return }
        do {
            let app = SourceDiscovery.identify(original)
            let repo = try GitHubRepository(repository)
            var binding = GitHubSourceBinding(app: app, repository: repo, evidence: L10n.text("GitHubSourceSheet.32938b6e", "用户在来源预览中手动指定"))
            if let prior = selectedPriorBinding ?? model.githubBinding(for: app) ?? record.github?.binding, prior.repository == repo {
                binding.id = prior.id; binding.repositoryID = prior.repositoryID
                binding.requiredManifestAsset = prior.requiredManifestAsset
            }
            binding.branch = branch.trimmingCharacters(in: .whitespacesAndNewlines)
            binding.pinnedTag = pinnedTag.trimmingCharacters(in: .whitespacesAndNewlines)
            if let url = URL(string: repository), url.host?.lowercased() == "github.com" {
                let parts = url.pathComponents.filter { $0 != "/" }
                if parts.count > 3, parts[2] == "tree", binding.branch.isEmpty { binding.branch = parts.dropFirst(3).joined(separator: "/") }
                if parts.count > 4, parts[2] == "releases", parts[3] == "tag", binding.pinnedTag.isEmpty { binding.pinnedTag = parts.dropFirst(4).joined(separator: "/") }
            }
            binding.tagPrefix = tagPrefix; binding.assetPattern = assetPattern
            binding.installedReleaseVersion = baseline; binding.stream = stream
            try binding.validate()
            checking = true; error = nil; previewBinding = nil
            let draft = binding, expected = fingerprint
            previewTask = Task {
                let result = await GitHubUpdateChecker.check(app: app, binding: draft, api: GitHubAPI.production())
                guard !Task.isCancelled, fingerprint == expected else { return }
                preview = result; previewBinding = result.github?.binding ?? draft; checking = false
                assetChoices = result.github?.candidateAssets ?? []
            }
        } catch { self.error = error.localizedDescription; checking = false }
    }
}
