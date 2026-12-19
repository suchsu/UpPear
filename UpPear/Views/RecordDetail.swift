import AppKit
import SwiftUI

struct RecordDetail: View {
    let record: UpdateRecord
    @Bindable var model: UpdateModel
    @State private var showGitHubSource = false
    @State private var showCustomSource = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 14) {
                    Image(nsImage: model.icon(for: record)).resizable().scaledToFit().frame(width: 56, height: 56)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(record.name).font(.title2.bold()).textSelection(.enabled)
                        Text(record.statusTitle).font(.callout)
                            .foregroundStyle(record.state == .failed ? Color.orange : .secondary)
                    }
                    Spacer(minLength: 0)
                }
                Grid(alignment: .leading, horizontalSpacing: 18, verticalSpacing: 8) {
                    GridRow { Text("更新渠道").foregroundStyle(.secondary); channelMenu }
                    GridRow { Text("已安装").foregroundStyle(.secondary); Text(record.installedVersion.isEmpty ? "未知" : record.installedVersion) }
                    if let version = record.availableVersion {
                        GridRow { Text(record.source == .steam ? "分支构建" : "来源版本").foregroundStyle(.secondary); Text(version) }
                    }
                    if let installedBuild = record.installedBuild { GridRow { Text("构建号").foregroundStyle(.secondary); Text(installedBuild) } }
                    if let build = record.availableBuild { GridRow { Text("新构建号").foregroundStyle(.secondary); Text(build) } }
                    if let path = record.app?.path ?? record.popClip?.packageURL {
                        GridRow(alignment: .firstTextBaseline) {
                            Text("安装路径").foregroundStyle(.secondary)
                            Text(path.path).fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
                        }
                    }
                    if let region = record.foundInRegion { GridRow { Text("商店地区").foregroundStyle(.secondary); Text(region) } }
                    if let query = record.appStoreQuery {
                        GridRow {
                            Text(query.isCached ? "数据时间" : "检查时间").foregroundStyle(.secondary)
                            Text(query.versionCheckedAt ?? query.checkedAt, format: .dateTime.year().month().day().hour().minute())
                        }
                        if let date = query.issue?.retryAt {
                            GridRow { Text("可重试时间").foregroundStyle(.secondary); Text(date, format: .dateTime.hour().minute()) }
                        }
                    }
                    if let info = record.microsoft {
                        GridRow { Text("微软标识符").foregroundStyle(.secondary); Text(info.applicationID) }
                        if let channel = info.channel { GridRow { Text("更新频道").foregroundStyle(.secondary); Text(channel) } }
                    }
                    if let info = record.github {
                        GridRow { Text("GitHub 仓库").foregroundStyle(.secondary); Text(info.binding.repository.slug) }
                        GridRow { Text("发布流").foregroundStyle(.secondary); Text(info.binding.stream.title) }
                        if let manifest = info.binding.requiredManifestAsset {
                            GridRow { Text("更新频道").foregroundStyle(.secondary); Text(manifest.replacingOccurrences(of: "-mac.yml", with: "")) }
                        }
                        if !info.binding.branch.isEmpty { GridRow { Text("分支").foregroundStyle(.secondary); Text(info.binding.branch) } }
                        if let tag = info.releaseTag { GridRow { Text("版本标签").foregroundStyle(.secondary); Text(tag) } }
                        if let name = info.assetName { GridRow { Text("安装产物").foregroundStyle(.secondary); Text(name) } }
                    }
                    if let info = record.electron {
                        GridRow { Text("更新频道").foregroundStyle(.secondary); Text(info.channel) }
                        GridRow { Text("适用 Mac").foregroundStyle(.secondary); Text(info.architecture == "arm64" ? "Apple Silicon" : "Intel") }
                    }
                    if let info = record.steam {
                        if let id = info.appID { GridRow { Text("Steam App ID").foregroundStyle(.secondary); Text(id) } }
                        if let branch = info.branch { GridRow { Text("本地分支").foregroundStyle(.secondary); Text(branch) } }
                        if let date = info.checkedAt { GridRow { Text("检查时间").foregroundStyle(.secondary); Text(date, format: .dateTime.year().month().day().hour().minute()) } }
                    }
                    if let info = record.popClip {
                        GridRow { Text("扩展标识符").foregroundStyle(.secondary); Text(info.identifier ?? "未知") }
                        GridRow { Text("当前 PopClip").foregroundStyle(.secondary); Text("\(info.host.appVersion) (\(info.host.appBuildNumber ?? "未知构建"))") }
                        if let version = info.latestVersion { GridRow { Text("官方最新版").foregroundStyle(.secondary); Text(version) } }
                        if let version = info.compatibleVersion { GridRow { Text("兼容更新版本").foregroundStyle(.secondary); Text(version) } }
                        if let build = info.minimumHostBuild {
                            GridRow { Text("所需 PopClip").foregroundStyle(.secondary); Text("\(info.minimumHostVersion.map { $0 + " · " } ?? "")构建 \(build)+") }
                        }
                        if let os = info.minimumMacOS { GridRow { Text("所需 macOS").foregroundStyle(.secondary); Text("\(os)+") } }
                        if let date = info.checkedAt {
                            GridRow { Text(info.isStale ? "缓存数据时间" : "官方数据时间").foregroundStyle(.secondary); Text(date, format: .dateTime.year().month().day().hour().minute()) }
                        }
                        if info.isCached { GridRow { Text("数据来源").foregroundStyle(.secondary); Text(info.isStale ? "过期缓存，等待核实" : "有效的官方目录缓存") } }
                    }
                    if let info = record.custom {
                        GridRow { Text("自定义规则").foregroundStyle(.secondary); Text(info.ruleName) }
                        GridRow { Text("探测方式").foregroundStyle(.secondary); Text(info.probeSummary) }
                        if let matched = info.matchedText {
                            GridRow { Text("命中文本").foregroundStyle(.secondary); Text(matched).textSelection(.enabled) }
                        }
                        GridRow { Text("检查时间").foregroundStyle(.secondary); Text(info.checkedAt, format: .dateTime.year().month().day().hour().minute()) }
                    }
                    if let date = record.releaseDate { GridRow { Text("发布日期").foregroundStyle(.secondary); Text(String(date.prefix(10))) } }
                }.font(.callout).textSelection(.enabled)
                primaryActions
                if let info = record.popClip, let compatibility = info.compatibility {
                    Text(compatibility).font(.callout).foregroundStyle(record.state == .incompatible || info.isStale ? .orange : .secondary)
                }
                if [.failed, .unsupported, .unverified, .incompatible].contains(record.state) || record.source == .custom,
                   !record.detail.isEmpty {
                    Text(record.detail).font(.callout).foregroundStyle(record.state == .failed || record.state == .incompatible ? .orange : .secondary).textSelection(.enabled)
                }
                if let children = record.managedComponents, !children.isEmpty {
                    DisclosureGroup("由此应用管理的组件（\(children.count)）") {
                        ForEach(children) { child in
                            VStack(alignment: .leading, spacing: 3) {
                                Text(child.appName).font(.headline)
                                Text("由 \(record.name) 管理").font(.callout).foregroundStyle(.secondary)
                                Text(child.path.path).font(.caption).textSelection(.enabled)
                            }.frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 4)
                        }
                    }
                }
                if case .sparkleInstall = ActionResolver.action(for: record) {
                    Text("更新时应用可能会退出并重新打开，请先保存工作。")
                        .font(.caption).foregroundStyle(.secondary)
                }
                if let reference = record.caskReference, record.state != .skipped {
                    adoptionSection(reference)
                }
                if let notes = record.releaseNotes, !notes.isEmpty {
                    Divider()
                    Text("更新说明").font(.headline)
                    Text(Self.plainNotes(notes)).font(.callout).textSelection(.enabled)
                }
                if let url = record.releaseNotesURL, ["https", "http"].contains(url.scheme) {
                    Link(record.source == .popClip ? "官方详情与历史版本" : "查看完整更新说明", destination: url)
                }
                if let url = record.homepage, url != record.releaseNotesURL, ["https", "http"].contains(url.scheme) { Link("开发者网站", destination: url) }
                if let info = record.appStoreMac { Link("查看商店兼容性", destination: info.pageURL) }
            }.padding(24).frame(maxWidth: .infinity, alignment: .leading)
        }
        .sheet(isPresented: $showGitHubSource) { GitHubSourceSheet(record: record, model: model) }
        .sheet(isPresented: $showCustomSource) { CustomSourceSheet(record: record, model: model) }
    }

    @ViewBuilder private var channelMenu: some View {
        if record.canConfigureChannel {
            Menu {
                ChannelCommands(record: record, model: model,
                                github: { showGitHubSource = true }, custom: { showCustomSource = true })
            } label: {
                Text(record.source == .unsupported ? "选择渠道…" : record.channelTitle)
            }.disabled(!model.canSelectChannel(record))
                .accessibilityIdentifier("record-update-channel")
        } else {
            Text(record.source.title)
        }
    }

    private func adoptionSection(_ reference: CaskReference) -> some View {
        let status = CaskAdoption.availability(record)
        return VStack(alignment: .leading, spacing: 6) {
            Text("版本参考：Homebrew Cask（\(reference.token)）").font(.callout)
            if status == .ready {
                Button("交给 Homebrew 管理（Adopt）") { model.adopt(record) }
                    .disabled(!model.canEdit(record) || !model.canUpgrade(.homebrew))
                    .accessibilityIdentifier("cask-adopt")
            }
            Text(status.explanation).font(.caption).foregroundStyle(.secondary)
        }
    }

    private var primaryActions: some View {
        let skipped = model.skippedVersions[record.id]
        let ignored = model.ignoredIDs.contains(record.id)
        let retry = record.source == .appStore && [.failed, .unverified].contains(record.state)
        let querying = model.retryingAppStoreIDs.contains(record.id)
        return VStack(alignment: .leading, spacing: 8) {
            ActionFlow {
                if ignored {
                    Button("恢复自动检查") { model.toggleIgnored(record) }
                        .buttonStyle(DetailPrimaryButton()).disabled(!model.canEdit(record))
                } else if skipped != nil {
                    Button("恢复此更新") { model.restoreSkippedUpdate(record) }
                        .buttonStyle(DetailPrimaryButton()).disabled(!model.canEdit(record))
                        .accessibilityIdentifier("record-restore-update")
                } else if retry {
                    Button(querying ? "正在查询" : "重试查询") { model.retryAppStore(record) }
                        .buttonStyle(DetailPrimaryButton())
                        .disabled(!model.canEdit(record) || querying)
                        .accessibilityIdentifier("record-retry-app-store")
                } else {
                    sourceAction.buttonStyle(DetailPrimaryButton())
                }
                if !ignored {
                    if retry && skipped != nil {
                        Button(querying ? "正在查询" : "重试查询") { model.retryAppStore(record) }
                            .disabled(!model.canEdit(record) || querying)
                    }
                    if querying { Button("取消查询") { model.cancelAppStoreRetry(record.id) } }
                    if retry || (skipped != nil && record.state != .versionSkipped) { sourceAction }
                }
                RecordCommands(record: record, model: model, inDetail: true)
            }
            if let skipped {
                Label("已跳过 \(skipped.displayVersion)", systemImage: "forward.end")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private var sourceAction: some View {
        Button(ActionResolver.action(for: record, primaryRegion: model.primaryRegion).title) { model.performAction(record) }
            .disabled(!model.canPerform(record)).accessibilityIdentifier("record-action")
    }

    private static func plainNotes(_ string: String) -> String {
        string.replacingOccurrences(of: "(?is)<(script|style)[^>]*>.*?</\\1>", with: "", options: .regularExpression)
            .replacingOccurrences(of: "(?i)<br\\s*/?>|</p>|</li>", with: "\n", options: .regularExpression)
            .replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
            .replacingOccurrences(of: "&amp;", with: "&").replacingOccurrences(of: "&lt;", with: "<")
            .replacingOccurrences(of: "&gt;", with: ">").replacingOccurrences(of: "&nbsp;", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

struct ChannelCommands: View {
    let record: UpdateRecord
    @Bindable var model: UpdateModel
    let github: () -> Void
    let custom: () -> Void

    var body: some View {
        let choices = model.channelOptions(for: record)
        let selected = model.preferredChannels[record.channelIdentity]
        Group {
            if choices.count > 1 || selected != nil || choices.contains(where: { $0.channelID != record.channelID }) {
                Button { model.selectChannel(nil, for: record) } label: {
                    if selected == nil { Label("自动选择", systemImage: "checkmark") }
                    else { Text("自动选择") }
                }
                ForEach(choices, id: \.channelID) { option in
                    let title = option.channelTitle + " · " + (option.availableVersion ?? option.statusTitle)
                    Button { model.selectChannel(option.channelID, for: record) } label: {
                        if selected == option.channelID { Label(title, systemImage: "checkmark") }
                        else { Text(title) }
                    }
                }
                Divider()
            }
            Button(record.github == nil ? "指定 GitHub 来源…" : "修改 GitHub 来源…") { github() }
                .accessibilityIdentifier("github-edit-source")
            Button(record.custom == nil ? "配置自定义来源…" : "修改自定义来源…") { custom() }
                .accessibilityIdentifier("custom-edit-source")
        }
        .disabled(!model.canSelectChannel(record))
    }
}

struct RecordCommands: View {
    let record: UpdateRecord
    @Bindable var model: UpdateModel

    var inDetail = false

    var body: some View {
        if !inDetail && model.skippedVersions[record.id] != nil {
            Button("恢复此更新") { model.restoreSkippedUpdate(record) }
                .disabled(!model.canEdit(record))
        } else if model.skippedVersions[record.id] == nil && SkippedUpdate(record: record) != nil {
            Button("跳过此更新") { model.skipUpdate(record) }
                .disabled(!model.canEdit(record))
                .accessibilityIdentifier("record-skip-update")
        }
        if !inDetail || !model.ignoredIDs.contains(record.id) {
            Button(model.ignoredIDs.contains(record.id) ? "恢复自动检查" : "忽略此项目") { model.toggleIgnored(record) }
                .disabled(!model.canEdit(record))
        }
        if let app = record.app {
            Button("在 Finder 中显示") { NSWorkspace.shared.activateFileViewerSelecting([app.path]) }
        }
        if let info = record.popClip {
            Button("在 Finder 中显示扩展") { NSWorkspace.shared.activateFileViewerSelecting([info.packageURL]) }
            Button("安装后重新检查") { model.checkNow() }.disabled(model.isChecking)
        }
    }
}

private struct DetailPrimaryButton: ButtonStyle {
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .fontWeight(.medium)
            .foregroundStyle(enabled ? Color.white : .secondary)
            .padding(.horizontal, 12).frame(minHeight: 24)
            .background(enabled ? Color(red: 0.10, green: 0.48, blue: 0.27) : Color.secondary.opacity(0.12),
                        in: RoundedRectangle(cornerRadius: 7))
            .opacity(configuration.isPressed ? 0.75 : 1)
    }
}

/// Keep the reading and keyboard order of the buttons when rows wrap.
private struct ActionFlow: Layout {
    private func arrange(_ children: Subviews, width: CGFloat) -> ([CGRect], CGSize) {
        var frames: [CGRect] = []
        var x: CGFloat = 0, y: CGFloat = 0, bottom: CGFloat = 0, right: CGFloat = 0
        for child in children {
            let size = child.sizeThatFits(.unspecified)
            if x > 0 && x + size.width > width {
                x = 0
                y = bottom + 9
            }
            let frame = CGRect(origin: CGPoint(x: x, y: y), size: size)
            frames.append(frame)
            x = frame.maxX + 8
            right = max(right, frame.maxX)
            bottom = max(bottom, frame.maxY)
        }
        return (frames, CGSize(width: right, height: bottom))
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(subviews, width: proposal.width ?? .infinity).1
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let frames = arrange(subviews, width: bounds.width).0
        for (child, frame) in zip(subviews, frames) {
            child.place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                        proposal: ProposedViewSize(frame.size))
        }
    }
}
