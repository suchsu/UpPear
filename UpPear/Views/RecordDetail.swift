import AppKit
import SwiftUI

struct RecordDetail: View {
    let record: UpdateRecord
    @Bindable var model: UpdateModel
    @State private var showGitHubSource = false
    @State private var showCustomSource = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                VStack(alignment: .leading, spacing: 10) {
                    Image(nsImage: model.icon(for: record)).resizable().scaledToFit().frame(width: 64, height: 64)
                    Text(record.name).font(.title2.bold()).textSelection(.enabled)
                    Label(record.statusTitle, systemImage: record.state == .updateAvailable ? "arrow.up.circle" : "info.circle")
                        .font(.callout).foregroundStyle(record.state == .failed ? .orange : .secondary)
                }
                Grid(alignment: .leading, horizontalSpacing: 18, verticalSpacing: 8) {
                    GridRow { Text("更新来源").foregroundStyle(.secondary); Text(record.source.title) }
                    GridRow { Text("已安装").foregroundStyle(.secondary); Text(record.installedVersion.isEmpty ? "未知" : record.installedVersion) }
                    if let version = record.availableVersion {
                        GridRow { Text(record.source == .steam ? "分支构建" : "源中版本").foregroundStyle(.secondary); Text(version) }
                    }
                }.font(.callout).textSelection(.enabled)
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
                primaryActions
                if let reference = record.caskReference, record.state != .skipped {
                    adoptionSection(reference)
                }
                if [.unsupported, .caskReference].contains(record.source), let app = record.app, !app.isAppStore, !app.isSetapp {
                    VStack(alignment: .leading, spacing: 8) {
                        Button("指定 GitHub 来源…") { showGitHubSource = true }
                            .disabled(model.isChecking || model.isUpgrading)
                            .accessibilityIdentifier("github-edit-source")
                        Button("配置自定义来源…") { showCustomSource = true }
                            .disabled(model.isChecking || model.isUpgrading)
                            .accessibilityIdentifier("custom-edit-source")
                    }.buttonStyle(.bordered)
                }
                DisclosureGroup("详细信息") {
                    Grid(alignment: .leading, horizontalSpacing: 18, verticalSpacing: 12) {
                        if let installedBuild = record.installedBuild { GridRow { Text("构建号").foregroundStyle(.secondary); Text(installedBuild) } }
                        if let build = record.availableBuild { GridRow { Text("新构建号").foregroundStyle(.secondary); Text(build) } }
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
                    if let app = record.app { Text(app.path.path).font(.caption).foregroundStyle(.tertiary).textSelection(.enabled) }
                    if let info = record.popClip { Text(info.packageURL.path).font(.caption).foregroundStyle(.tertiary).textSelection(.enabled) }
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

    private func adoptionSection(_ reference: CaskReference) -> some View {
        let status = CaskAdoption.availability(record)
        return VStack(alignment: .leading, spacing: 6) {
            Text("版本参考：Homebrew Cask（\(reference.token)）").font(.callout)
            if status == .ready {
                Button("交给 Homebrew 管理（Adopt）") { model.adopt(record) }
                    .disabled(model.isChecking || model.isUpgrading)
                    .accessibilityIdentifier("cask-adopt")
            }
            Text(status.explanation).font(.caption).foregroundStyle(.secondary)
        }
    }

    private var primaryActions: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center, spacing: 8) {
                if model.skippedVersions[record.id] != nil {
                    Button("恢复此更新") { model.restoreSkippedUpdate(record) }
                        .buttonStyle(.borderedProminent).tint(.green)
                        .disabled(model.isChecking || model.isUpgrading)
                        .accessibilityIdentifier("record-restore-update")
                } else if record.state != .versionSkipped {
                    if record.source == .appStore, [.failed, .unverified].contains(record.state) {
                        Button { model.retryAppStore(record) } label: {
                            HStack {
                                if model.retryingAppStoreIDs.contains(record.id) { ProgressView().controlSize(.small) }
                                Text(model.retryingAppStoreIDs.contains(record.id) ? "正在查询" : "重试查询")
                            }
                        }.buttonStyle(.borderedProminent).tint(.green)
                            .disabled(model.isChecking || model.isUpgrading || model.ignoredIDs.contains(record.id) || model.retryingAppStoreIDs.contains(record.id))
                            .accessibilityIdentifier("record-retry-app-store")
                    } else {
                        sourceAction.buttonStyle(.borderedProminent).tint(.green)
                    }
                }
                Menu {
                    if model.skippedVersions[record.id] == nil, SkippedUpdate(record: record) != nil {
                        Button("跳过此更新") { model.skipUpdate(record) }
                            .disabled(model.isChecking || model.isUpgrading)
                            .accessibilityIdentifier("record-skip-update")
                    }
                    Button(model.ignoredIDs.contains(record.id) ? "恢复自动检查" : "忽略此项目") { model.toggleIgnored(record) }
                        .disabled(model.isChecking || model.isUpgrading)
                    if let app = record.app {
                        if !app.isAppStore, !app.isSetapp, [.github, .electron].contains(record.source) {
                            Button(record.github == nil ? "指定 GitHub 来源…" : "修改 GitHub 来源…") { showGitHubSource = true }
                                .disabled(model.isChecking || model.isUpgrading)
                                .accessibilityIdentifier("github-edit-source")
                        }
                        if !app.isAppStore, !app.isSetapp, record.source == .custom {
                            Button("修改自定义来源…") { showCustomSource = true }
                                .disabled(model.isChecking || model.isUpgrading)
                                .accessibilityIdentifier("custom-edit-source")
                        }
                        Button("在 Finder 中显示") { NSWorkspace.shared.activateFileViewerSelecting([app.path]) }
                    }
                    if let info = record.popClip {
                        Button("在 Finder 中显示扩展") { NSWorkspace.shared.activateFileViewerSelecting([info.packageURL]) }
                        Button("安装后重新检查") { model.checkNow() }.disabled(model.isChecking || model.isUpgrading)
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }.menuStyle(.borderlessButton).fixedSize().help("更多操作")
            }
            if let skipped = model.skippedVersions[record.id] {
                Label("已跳过 \(skipped.displayVersion)", systemImage: "forward.end")
                    .font(.caption).foregroundStyle(.secondary)
            }
            if model.skippedVersions[record.id] != nil, record.state != .versionSkipped,
               !(record.source == .appStore && [.failed, .unverified].contains(record.state)) {
                sourceAction.buttonStyle(.bordered)
            }
            if record.source == .appStore, [.failed, .unverified].contains(record.state), record.state != .versionSkipped {
                if model.skippedVersions[record.id] != nil {
                    Button(model.retryingAppStoreIDs.contains(record.id) ? "正在查询" : "重试查询") { model.retryAppStore(record) }
                        .disabled(model.isChecking || model.isUpgrading || model.ignoredIDs.contains(record.id) || model.retryingAppStoreIDs.contains(record.id))
                        .accessibilityIdentifier("record-retry-app-store")
                }
                if model.retryingAppStoreIDs.contains(record.id) {
                    Button("取消查询") { model.cancelAppStoreRetry(record.id) }.buttonStyle(.borderless)
                }
                sourceAction.buttonStyle(.bordered)
            }
        }
    }

    private var sourceAction: some View {
        Button(ActionResolver.action(for: record, primaryRegion: model.primaryRegion).title) { model.performAction(record) }
            .disabled(model.isChecking || model.isUpgrading).accessibilityIdentifier("record-action")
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
