import AppKit
import SwiftUI

struct RecordDetail: View {
    let record: UpdateRecord
    @Bindable var model: UpdateModel
    @State private var showGitHubSource = false
    @State private var showCustomSource = false
    @State private var receiptRequest: UpdateRecord?
    @State private var receiptContentHeight: CGFloat = 457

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
                    GridRow { Text(L10n.text("RecordDetail.9550e475", "更新渠道")).foregroundStyle(.secondary); channelMenu }
                    GridRow { Text(L10n.text("RecordDetail.a8b6c39d", "已安装")).foregroundStyle(.secondary); Text(record.installedVersion.isEmpty ? L10n.text("RecordDetail.4d8c1c5b", "未知") : L10n.version(record.installedVersion)) }
                    if let version = record.availableVersion {
                        GridRow { Text(record.source == .steam ? L10n.text("RecordDetail.5d8b3e34", "分支构建") : L10n.text("RecordDetail.77f52d74", "来源版本")).foregroundStyle(.secondary); Text(L10n.version(version)) }
                    }
                    if let installedBuild = record.installedBuild { GridRow { Text(L10n.text("RecordDetail.74589c24", "构建号")).foregroundStyle(.secondary); Text(L10n.version(installedBuild)) } }
                    if let build = record.availableBuild { GridRow { Text(L10n.text("RecordDetail.75e54a37", "新构建号")).foregroundStyle(.secondary); Text(L10n.version(build)) } }
                    if let path = record.app?.path ?? record.popClip?.packageURL {
                        GridRow(alignment: .firstTextBaseline) {
                            Text(L10n.text("RecordDetail.f42dc9ac", "安装路径")).foregroundStyle(.secondary)
                            Text(path.path).fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
                        }
                    }
                    if let region = record.foundInRegion { GridRow { Text(L10n.text("RecordDetail.aaf3cceb", "商店地区")).foregroundStyle(.secondary); Text(region) } }
                    if let query = record.appStoreQuery {
                        GridRow {
                            Text(query.isCached ? L10n.text("RecordDetail.0fc91b69", "数据时间") : L10n.text("RecordDetail.bbe02afd", "检查时间")).foregroundStyle(.secondary)
                            Text(query.versionCheckedAt ?? query.checkedAt, format: .dateTime.year().month().day().hour().minute())
                        }
                        if let date = query.issue?.retryAt {
                            GridRow { Text(L10n.text("RecordDetail.8b61c29a", "可重试时间")).foregroundStyle(.secondary); Text(date, format: .dateTime.hour().minute()) }
                        }
                    }
                    if let info = record.microsoft {
                        GridRow { Text(L10n.text("RecordDetail.b6607fd1", "微软标识符")).foregroundStyle(.secondary); Text(info.applicationID) }
                        if let channel = info.channel { GridRow { Text(L10n.text("RecordDetail.8fb9fc7c", "更新频道")).foregroundStyle(.secondary); Text(channel) } }
                    }
                    if let info = record.github {
                        GridRow { Text(L10n.text("RecordDetail.720f02a9", "GitHub 仓库")).foregroundStyle(.secondary); Text(info.binding.repository.slug) }
                        GridRow { Text(L10n.text("RecordDetail.fe946c8a", "发布流")).foregroundStyle(.secondary); Text(info.binding.stream.title) }
                        if let manifest = info.binding.requiredManifestAsset {
                            GridRow { Text(L10n.text("RecordDetail.8fb9fc7c", "更新频道")).foregroundStyle(.secondary); Text(manifest.replacingOccurrences(of: "-mac.yml", with: "")) }
                        }
                        if !info.binding.branch.isEmpty { GridRow { Text(L10n.text("RecordDetail.a251448a", "分支")).foregroundStyle(.secondary); Text(info.binding.branch) } }
                        if let tag = info.releaseTag { GridRow { Text(L10n.text("RecordDetail.4a78db0b", "版本标签")).foregroundStyle(.secondary); Text(tag) } }
                        if let name = info.assetName { GridRow { Text(L10n.text("RecordDetail.18a576e1", "安装产物")).foregroundStyle(.secondary); Text(name) } }
                    }
                    if let info = record.electron {
                        GridRow { Text(L10n.text("RecordDetail.8fb9fc7c", "更新频道")).foregroundStyle(.secondary); Text(info.channel) }
                        GridRow { Text(L10n.text("RecordDetail.311979ce", "适用 Mac")).foregroundStyle(.secondary); Text(info.architecture == "arm64" ? "Apple Silicon" : "Intel") }
                    }
                    if let info = record.steam {
                        if let id = info.appID { GridRow { Text("Steam App ID").foregroundStyle(.secondary); Text(id) } }
                        if let branch = info.branch { GridRow { Text(L10n.text("RecordDetail.2912673e", "本地分支")).foregroundStyle(.secondary); Text(branch) } }
                        if let date = info.checkedAt { GridRow { Text(L10n.text("RecordDetail.bbe02afd", "检查时间")).foregroundStyle(.secondary); Text(date, format: .dateTime.year().month().day().hour().minute()) } }
                    }
                    if let info = record.popClip {
                        GridRow { Text(L10n.text("RecordDetail.3acd2d5d", "扩展标识符")).foregroundStyle(.secondary); Text(info.identifier ?? L10n.text("RecordDetail.4d8c1c5b", "未知")) }
                        GridRow { Text(L10n.text("RecordDetail.6a843094", "当前 PopClip")).foregroundStyle(.secondary); Text("\(info.host.appVersion) (\(info.host.appBuildNumber ?? L10n.text("RecordDetail.1cb68f57", "未知构建")))") }
                        if let version = info.latestVersion { GridRow { Text(L10n.text("RecordDetail.f95d0bb4", "官方最新版")).foregroundStyle(.secondary); Text(L10n.version(version)) } }
                        if let version = info.compatibleVersion { GridRow { Text(L10n.text("RecordDetail.369adae7", "兼容更新版本")).foregroundStyle(.secondary); Text(L10n.version(version)) } }
                        if let build = info.minimumHostBuild {
                            GridRow { Text(L10n.text("RecordDetail.9368e65f", "所需 PopClip")).foregroundStyle(.secondary); Text(L10n.text("RecordDetail.ea67fa9f", "%1$@构建 %2$@+", info.minimumHostVersion.map { $0 + " · " } ?? "", build)) }
                        }
                        if let os = info.minimumMacOS { GridRow { Text(L10n.text("RecordDetail.a0bbe33e", "所需 macOS")).foregroundStyle(.secondary); Text("\(os)+") } }
                        if let date = info.checkedAt {
                            GridRow { Text(info.isStale ? L10n.text("RecordDetail.052386ba", "缓存数据时间") : L10n.text("RecordDetail.a7965077", "官方数据时间")).foregroundStyle(.secondary); Text(date, format: .dateTime.year().month().day().hour().minute()) }
                        }
                        if info.isCached { GridRow { Text(L10n.text("RecordDetail.6e89737a", "数据来源")).foregroundStyle(.secondary); Text(info.isStale ? L10n.text("RecordDetail.73c17f1b", "过期缓存，等待核实") : L10n.text("RecordDetail.d2e83af0", "有效的官方目录缓存")) } }
                    }
                    if let info = record.custom {
                        GridRow { Text(L10n.text("RecordDetail.51c22886", "自定义规则")).foregroundStyle(.secondary); Text(info.ruleName) }
                        GridRow { Text(L10n.text("RecordDetail.86b4208b", "探测方式")).foregroundStyle(.secondary); Text(info.probeSummary) }
                        if let matched = info.matchedText {
                            GridRow { Text(L10n.text("RecordDetail.415d9428", "命中文本")).foregroundStyle(.secondary); Text(matched).textSelection(.enabled) }
                        }
                        GridRow { Text(L10n.text("RecordDetail.bbe02afd", "检查时间")).foregroundStyle(.secondary); Text(info.checkedAt, format: .dateTime.year().month().day().hour().minute()) }
                    }
                    if let date = record.releaseDate { GridRow { Text(L10n.text("RecordDetail.87d080e7", "发布日期")).foregroundStyle(.secondary); Text(L10n.releaseDate(date)) } }
                }.font(.callout).textSelection(.enabled)
                primaryActions
                if record.needsReceiptSync, let inventory = record.caskRecord {
                    receiptSection(inventory)
                }
                if let info = record.popClip, let compatibility = info.compatibility {
                    Text(compatibility).font(.callout).foregroundStyle(record.state == .incompatible || info.isStale ? .orange : .secondary)
                }
                if [.failed, .unsupported, .unverified, .incompatible].contains(record.state) || record.source == .custom,
                   !record.detail.isEmpty {
                    Text(record.detail).font(.callout).foregroundStyle(record.state == .failed || record.state == .incompatible ? .orange : .secondary).textSelection(.enabled)
                }
                if let children = record.managedComponents, !children.isEmpty {
                    DisclosureGroup(L10n.text("RecordDetail.7720b682", "由此应用管理的组件（%1$@）", children.count.formatted())) {
                        ForEach(children) { child in
                            VStack(alignment: .leading, spacing: 3) {
                                Text(child.appName).font(.headline)
                                Text(L10n.text("RecordDetail.88d4d5f9", "由 %1$@ 管理", record.name)).font(.callout).foregroundStyle(.secondary)
                                Text(child.path.path).font(.caption).textSelection(.enabled)
                            }.frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 4)
                        }
                    }
                }
                if record.state == .updateAvailable, let explanation = model.actionExplanation(record) {
                    Text(explanation)
                        .font(.caption).foregroundStyle(.secondary)
                }
                if let reference = record.caskReference, record.state != .skipped {
                    adoptionSection(reference)
                }
                if let notes = record.releaseNotes, !notes.isEmpty {
                    Divider()
                    Text(L10n.text("RecordDetail.0ff983ee", "更新说明")).font(.headline)
                    Text(Self.plainNotes(notes)).font(.callout).textSelection(.enabled)
                }
                if let url = record.releaseNotesURL, ["https", "http"].contains(url.scheme) {
                    Link(record.source == .popClip ? L10n.text("RecordDetail.69872f83", "官方详情与历史版本") : L10n.text("RecordDetail.7858aea7", "查看完整更新说明"), destination: url)
                }
                if let url = record.homepage, url != record.releaseNotesURL, ["https", "http"].contains(url.scheme) { Link(L10n.text("RecordDetail.1d93b0df", "开发者网站"), destination: url) }
                if let info = record.appStoreMac { Link(L10n.text("RecordDetail.a969c72e", "查看商店兼容性"), destination: info.pageURL) }
            }.padding(24).frame(maxWidth: .infinity, alignment: .leading)
                .onGeometryChange(for: CGFloat.self) { view in
                    min(590, max(457, ceil(view.size.height)))
                } action: { height in
                    if record.needsReceiptSync { receiptContentHeight = height }
                }
        }
        // Leave room for wrapped actions in longer translations. Very long
        // details still scroll, with the Done button outside the scroll view.
        .frame(height: record.needsReceiptSync ? receiptContentHeight : nil)
        .sheet(isPresented: $showGitHubSource) { GitHubSourceSheet(record: record, model: model) }
        .sheet(isPresented: $showCustomSource) { CustomSourceSheet(record: record, model: model) }
        .environment(\.layoutDirection, L10n.rtl ? .rightToLeft : .leftToRight)
    }

    private func receiptSection(_ inventory: CaskRecord) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(L10n.text("CaskRecord.pending", "Homebrew 记录待同步"), systemImage: "arrow.triangle.2.circlepath")
                .font(.headline).foregroundStyle(Color.pearAccent)
            Text(inventory.name).font(.caption).foregroundStyle(.secondary)
            Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 5) {
                GridRow { Text(L10n.text("CaskRecord.appVersion", "应用版本")); Text(L10n.version(record.app?.receiptVersion ?? "—")) }
                GridRow { Text(L10n.text("CaskRecord.installed", "Homebrew 安装记录")); Text(L10n.version(inventory.installed)) }
                if let latest = inventory.available {
                    GridRow { Text(L10n.text("CaskRecord.available", "Homebrew 可用版本")); Text(L10n.version(latest)) }
                }
            }.font(.callout).textSelection(.enabled)
            Text(inventory.status.explanation).font(.callout).foregroundStyle(.secondary)
            ActionFlow {
                if inventory.status == .ready {
                    Button(L10n.text("CaskRecord.action", "同步记录…")) { receiptRequest = record }
                        .buttonStyle(DetailPrimaryButton())
                        .disabled(!model.canSyncReceipt(record))
                        .accessibilityIdentifier("sync-cask-receipt")
                }
                ReceiptCommands(record: record, model: model)
            }
            Text(L10n.text("Receipt.independent", "仅管理 Homebrew 同步提醒，不影响软件更新。"))
                .font(.caption).foregroundStyle(.secondary)
        }
        .modifier(ReceiptConfirmation(model: model, request: $receiptRequest))
    }

    @ViewBuilder private var channelMenu: some View {
        if record.canConfigureChannel {
            Menu {
                ChannelCommands(record: record, model: model,
                                github: { showGitHubSource = true }, custom: { showCustomSource = true })
            } label: {
                Text(record.source == .unsupported ? L10n.text("RecordDetail.3721f454", "选择渠道…") : record.channelTitle)
            }.disabled(!model.canSelectChannel(record))
                .id(record.rowID)
                .accessibilityIdentifier("record-update-channel")
        } else {
            Text(record.source.title)
        }
    }

    private func adoptionSection(_ reference: CaskReference) -> some View {
        let status = CaskAdoption.availability(record)
        return VStack(alignment: .leading, spacing: 6) {
            Text(L10n.text("RecordDetail.69203533", "版本参考：Homebrew Cask（%1$@）", reference.token)).font(.callout)
            if status == .ready {
                Button(L10n.text("RecordDetail.dfd3ccf2", "交给 Homebrew 管理（Adopt）")) { model.adopt(record) }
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
                    Button(L10n.text("RecordDetail.2629ed2e", "恢复自动检查")) { model.toggleIgnored(record) }
                        .buttonStyle(DetailPrimaryButton()).disabled(!model.canEdit(record))
                } else if skipped != nil {
                    Button(L10n.text("RecordDetail.bc5f10d6", "恢复此更新")) { model.restoreSkippedUpdate(record) }
                        .buttonStyle(DetailPrimaryButton()).disabled(!model.canEdit(record))
                        .accessibilityIdentifier("record-restore-update")
                } else if retry {
                    Button(querying ? L10n.text("RecordDetail.61a2d006", "正在查询") : L10n.text("RecordDetail.3343c062", "重试查询")) { model.retryAppStore(record) }
                        .buttonStyle(DetailPrimaryButton())
                        .disabled(!model.canEdit(record) || querying)
                        .accessibilityIdentifier("record-retry-app-store")
                } else {
                    sourceAction.buttonStyle(DetailPrimaryButton())
                }
                if !ignored {
                    if retry && skipped != nil {
                        Button(querying ? L10n.text("RecordDetail.61a2d006", "正在查询") : L10n.text("RecordDetail.3343c062", "重试查询")) { model.retryAppStore(record) }
                            .disabled(!model.canEdit(record) || querying)
                    }
                    if querying { Button(L10n.text("RecordDetail.d2be45fd", "取消查询")) { model.cancelAppStoreRetry(record.id) } }
                    if retry || (skipped != nil && record.state != .versionSkipped) { sourceAction }
                }
                RecordCommands(record: record, model: model, inDetail: true)
            }
            if let skipped {
                Label(L10n.text("RecordDetail.0fcf837e", "已跳过 %1$@", skipped.displayVersion), systemImage: "forward.end")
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
                    if selected == nil { Label(L10n.text("RecordDetail.db9773fa", "自动选择"), systemImage: "checkmark") }
                    else { Text(L10n.text("RecordDetail.db9773fa", "自动选择")) }
                }
                if let selected, !choices.contains(where: { $0.channelID == selected }) {
                    let name = record.source == .unsupported && selected == "sparkle" ? "Sparkle" : record.channelTitle
                    Label(name + " · " + record.statusTitle, systemImage: "checkmark")
                }
                ForEach(choices, id: \.channelID) { option in
                    let title = option.channelTitle + " · " + (option.availableVersion.map(L10n.version) ?? option.statusTitle)
                    Button { model.selectChannel(option.channelID, for: record) } label: {
                        if selected == option.channelID { Label(title, systemImage: "checkmark") }
                        else { Text(title) }
                    }
                }
                Divider()
            }
            Button(record.github == nil ? L10n.text("RecordDetail.c4fff3cd", "指定 GitHub 来源…") : L10n.text("RecordDetail.92aeb2ac", "修改 GitHub 来源…")) { github() }
                .accessibilityIdentifier("github-edit-source")
            Button(record.custom == nil ? L10n.text("RecordDetail.ce857ac8", "配置自定义来源…") : L10n.text("RecordDetail.9e8233d6", "修改自定义来源…")) { custom() }
                .accessibilityIdentifier("custom-edit-source")
        }
        .disabled(!model.canSelectChannel(record))
    }
}

extension AppInfo {
    var receiptVersion: String {
        guard let build = appBuildNumber, !build.isEmpty, build != appVersion else { return appVersion }
        return appVersion + " (" + build + ")"
    }
}

struct ReceiptConfirmation: ViewModifier {
    let model: UpdateModel
    @Binding var request: UpdateRecord?

    func body(content: Content) -> some View {
        content.alert(L10n.text("CaskRecord.confirm", "同步 Homebrew 安装记录？"), isPresented: Binding(
            get: { request != nil }, set: { if !$0 { request = nil } }
        ), presenting: request) { item in
            Button(L10n.text("Receipt.confirmMatch", "确认匹配并同步")) { model.confirmReceiptSync(item) }
                .disabled(!model.canSyncReceipt(item))
            Button(L10n.text("BulkUpgradeSheet.2cd0f3be", "取消"), role: .cancel) {}
        } message: { item in
            if let info = item.caskRecord, let app = item.app, let target = info.available {
                Text([info.tapRevision == nil ? item.name : item.name + "\n" + info.name,
                      L10n.text("CaskRecord.appVersion", "应用版本") + "  " + L10n.version(app.receiptVersion),
                      L10n.text("CaskRecord.available", "Homebrew 可用版本") + "  " + L10n.version(target),
                      L10n.text("CaskRecord.installed", "Homebrew 安装记录") + "  " + L10n.transition(info.installed, target),
                      "", info.status.explanation].joined(separator: "\n"))
            }
        }
    }
}

struct ReceiptCommands: View {
    let record: UpdateRecord
    let model: UpdateModel

    var body: some View {
        if let info = record.caskRecord, record.needsReceiptSync {
            if let target = info.available, CaskRecord.advances(target, from: info.installed) {
                Button(L10n.text("Receipt.skip", "跳过此版本的同步")) { model.hideReceipt(record, allVersions: false) }
                    .disabled(!model.canEdit(record)).accessibilityIdentifier("receipt-skip")
            }
            Button(L10n.text("Receipt.ignore", "忽略此软件的同步提醒")) { model.hideReceipt(record, allVersions: true) }
                .disabled(!model.canEdit(record)).accessibilityIdentifier("receipt-ignore")
        }
    }
}

struct RecordCommands: View {
    let record: UpdateRecord
    @Bindable var model: UpdateModel

    var inDetail = false

    var body: some View {
        if !inDetail && model.skippedVersions[record.id] != nil {
            Button(L10n.text("RecordDetail.bc5f10d6", "恢复此更新")) { model.restoreSkippedUpdate(record) }
                .disabled(!model.canEdit(record))
        } else if model.skippedVersions[record.id] == nil && SkippedUpdate(record: record) != nil {
            Button(L10n.text("RecordDetail.9d1e72ac", "跳过此更新")) { model.skipUpdate(record) }
                .disabled(!model.canEdit(record))
                .accessibilityIdentifier("record-skip-update")
        }
        if (!inDetail || !model.ignoredIDs.contains(record.id)) && !(inDetail && record.needsReceiptSync && record.state != .updateAvailable) {
            Button(model.ignoredIDs.contains(record.id) ? L10n.text("RecordDetail.2629ed2e", "恢复自动检查") : L10n.text("RecordDetail.53562e40", "忽略此项目")) { model.toggleIgnored(record) }
                .disabled(!model.canEdit(record))
        }
        if let app = record.app {
            Button(L10n.text("RecordDetail.1280364b", "在 Finder 中显示")) { NSWorkspace.shared.activateFileViewerSelecting([app.path]) }
        }
        if let info = record.popClip {
            Button(L10n.text("RecordDetail.dee8071d", "在 Finder 中显示扩展")) { NSWorkspace.shared.activateFileViewerSelecting([info.packageURL]) }
            Button(L10n.text("RecordDetail.a8f3c9fc", "安装后重新检查")) { model.checkNow() }.disabled(model.isChecking)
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
