import AppKit
import SwiftUI

enum AppFilter: String, CaseIterable, Identifiable {
    case updates, all, failed, unsupported, ignored
    var id: String { rawValue }
    var title: String {
        switch self {
        case .updates: "可用更新"
        case .all: "全部项目"
        case .failed: "检查失败"
        case .unsupported: "手动检查"
        case .ignored: "忽略与跳过"
        }
    }
    var symbol: String {
        switch self {
        case .updates: "arrow.up.circle"
        case .all: "square.grid.2x2"
        case .failed: "exclamationmark.circle"
        case .unsupported: "hand.raised"
        case .ignored: "eye.slash"
        }
    }
    func includes(_ record: UpdateRecord) -> Bool {
        switch self {
        case .updates: record.state == .updateAvailable
        case .all: true
        case .failed: record.state == .failed
        case .unsupported: [.unsupported, .unverified, .incompatible, .managed].contains(record.state)
        case .ignored: [.skipped, .versionSkipped].contains(record.state)
        }
    }
}

// A filter narrows the current page. It never rewrites an app's chosen channel.
struct LibraryQuery: Hashable {
    var page: AppFilter = .updates
    var source: UpdateSource?
    var search = ""
    var showSkipped = false

    var isRestricted: Bool { source != nil || !search.isEmpty }

    func onPage(_ records: [UpdateRecord], skipped: [UpdateRecord]) -> [UpdateRecord] {
        if page == .ignored { return showSkipped ? skipped : records.filter { $0.state == .skipped } }
        return records.filter(page.includes)
    }

    func visible(_ items: [UpdateRecord]) -> [UpdateRecord] {
        items.filter { item in
            (source == nil || source == item.source.libraryFilter) &&
            (search.isEmpty || item.name.localizedCaseInsensitiveContains(search) ||
             item.source.title.localizedCaseInsensitiveContains(search) ||
             item.channelTitle.localizedCaseInsensitiveContains(search))
        }.sorted {
            if ($0.state == .updateAvailable) != ($1.state == .updateAvailable) {
                return $0.state == .updateAvailable
            }
            return $0.name.localizedStandardCompare($1.name) == .orderedAscending
        }
    }
}

private extension UpdateSource {
    var libraryFilter: Self { self == .homebrewFormula ? .homebrewCask : self }
    var filterTitle: String { self == .homebrewCask ? "Homebrew" : title }
}

private struct LibrarySheet: Identifiable {
    enum Kind { case detail, github, custom }
    let kind: Kind
    let id: String
}

struct MainWindow: View {
    @Bindable var model: UpdateModel
    @State private var query: LibraryQuery
    @State private var sheet: LibrarySheet?
    @State private var showWarnings = false
    @Environment(\.controlActiveState) private var activeState

    init(model: UpdateModel, query: LibraryQuery = LibraryQuery()) {
        self.model = model
        _query = State(initialValue: query)
    }

    private func navigate(_ page: AppFilter) {
        guard page != query.page else { return }
        query = LibraryQuery(page: page, showSkipped: page == .ignored && model.ignoredCount == 0 && !model.skippedVersions.isEmpty)
    }

    var body: some View {
        let records = model.records
        let page = query.onPage(records, skipped: query.page == .ignored ? model.skippedRecords : [])
        let visible = query.visible(page)
        let sources = Set(page.map { $0.source.libraryFilter }).sorted { $0.filterTitle < $1.filterTitle }
        NavigationSplitView {
            sidebar(records)
                .navigationSplitViewColumnWidth(min: 164, ideal: 185, max: 230)
        } detail: {
            VStack(spacing: 0) {
                if query.page == .ignored {
                    Picker("管理更新", selection: $query.showSkipped) {
                        Text("已忽略 (\(model.ignoredCount))").tag(false)
                        Text("已跳过 (\(model.skippedVersions.count))").tag(true)
                    }.labelsHidden().pickerStyle(.segmented).fixedSize().padding(.vertical, 10)
                }
                if let source = query.source {
                    HStack {
                        Button { query.source = nil } label: {
                            Label(source.filterTitle, systemImage: "xmark.circle.fill")
                        }.controlSize(.small).help("清除来源筛选")
                        Spacer()
                    }.padding(.horizontal, 20).padding(.vertical, 6)
                }
                // A search or page change can hide the Sparkle section.
                // Keep the queue controls reachable without creating a second list.
                if let session = runningBatch,
                   query.page != .updates || !visible.contains(where: { $0.source == .sparkle }) {
                    SparkleQueueSummary(session: session, onStop: model.cancelBulkUpgrade)
                        .padding(.horizontal, 18).frame(height: 36)
                }
                library(visible)
                if showsStatus || model.errorMessage != nil || model.noticeMessage != nil { Divider() }
                if let error = model.errorMessage {
                    message(error, error: true) { model.errorMessage = nil }
                } else if let notice = model.noticeMessage {
                    message(notice, error: false) { model.noticeMessage = nil }
                }
                if showsStatus { statusBar(visible) }
            }
            .frame(minWidth: 540, maxWidth: .infinity, maxHeight: .infinity)
            .navigationTitle(query.page.title)
            .searchable(text: $query.search, placement: .toolbar, prompt: "搜索软件与扩展")
            .toolbar { tools(sources) }
        }
        .tint(.pearAccent)
        .task(id: activeState) {
            // An application becoming active for Settings or its menu extra
            // does not mean the library window has been brought forward.
            if activeState == .key && NSApp.isActive { await model.detectHomebrew(foreground: true) }
        }
        .sheet(isPresented: $model.brewPrompt) { HomebrewPrompt(model: model) }
        .onChange(of: query.showSkipped) { _, _ in query.source = nil }
        .onChange(of: sources) { _, values in
            if let source = query.source, !values.contains(source) { query.source = nil }
        }
        .sheet(item: $sheet) { item in
            LibrarySheetContent(item: item, model: model)
        }
        .sheet(isPresented: Binding(get: { !model.pendingSparkleBulk.isEmpty },
                                    set: { if !$0 { model.cancelSparkleBulkConfirmation() } })) {
            SparkleBulkConfirmation(records: model.pendingSparkleBulk, model: model)
        }
    }

    private func sidebar(_ records: [UpdateRecord]) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Image(nsImage: NSApplication.shared.applicationIconImage)
                    .resizable().scaledToFit().frame(width: 36, height: 36)
                Text("UpPear").font(.title3.weight(.semibold)).foregroundStyle(Color.libraryInk)
            }.padding(.horizontal, 14).padding(.top, 10).padding(.bottom, 8)
            ForEach(AppFilter.allCases) { item in
                let count = item == .ignored ? model.ignoredCount + model.skippedVersions.count :
                    records.filter(item.includes).count
                let selected = query.page == item
                Button { navigate(item) } label: {
                    HStack(spacing: 9) {
                        Image(systemName: item.symbol)
                            .frame(width: 17)
                            .foregroundStyle(item == .failed && count > 0 ? Color.libraryWarning : .pearAccent)
                        Text(item.title).lineLimit(1).foregroundStyle(Color.libraryInk)
                        Spacer(minLength: 2)
                        if count > 0 {
                            Text("\(count)").font(.callout.monospacedDigit()).foregroundStyle(Color.libraryInk.opacity(0.75))
                        }
                    }
                    .fontWeight(selected ? .semibold : .regular)
                    .padding(.horizontal, 10).frame(height: 35)
                    .background(selected ? Color.pearAccent.opacity(0.15) : Color.clear,
                                in: RoundedRectangle(cornerRadius: 10))
                    .contentShape(Rectangle())
                }.buttonStyle(.plain)
                    .padding(.horizontal, 9)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                    .accessibilityIdentifier("sidebar-\(item.rawValue)")
            }
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    @ToolbarContentBuilder private func tools(_ sources: [UpdateSource]) -> some ToolbarContent {
        ToolbarItemGroup {
            if query.page == .failed, !model.failedAppStoreRecords.isEmpty {
                Button("重试商店查询", systemImage: "arrow.clockwise.circle") { model.retryFailedAppStore() }
                    .disabled(model.isChecking || !model.retryingAppStoreIDs.isEmpty)
            }
            Menu {
                Picker("筛选来源", selection: $query.source) {
                    Text("全部来源").tag(UpdateSource?.none)
                    ForEach(sources, id: \.rawValue) { source in
                        Text(source.filterTitle).tag(Optional(source))
                    }
                }.pickerStyle(.inline)
            } label: {
                Label("筛选来源", systemImage: query.source == nil ?
                      "line.3.horizontal.decrease.circle" : "line.3.horizontal.decrease.circle.fill")
            }.disabled(sources.count < 2 && query.source == nil)
                .help("按当前来源筛选").accessibilityIdentifier("filter-source")
            if model.isChecking || !model.retryingAppStoreIDs.isEmpty {
                Button("取消检查", systemImage: "xmark.circle") { model.cancelCheck() }
            } else {
                Button("检查更新", systemImage: "arrow.clockwise") { model.checkNow() }
                    .keyboardShortcut("r", modifiers: .command)
                    .help("检查更新 (⌘R)")
            }
        }
    }

    private var runningBatch: BulkUpgradeSession? {
        guard let session = model.bulkSession, !session.isFinished, session.items.count > 1 else { return nil }
        return session
    }

    @ViewBuilder private func library(_ items: [UpdateRecord]) -> some View {
        if items.isEmpty {
            emptyState.frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            GeometryReader { proxy in
                let columns = LibraryColumns(width: proxy.size.width, all: query.page == .all)
                VStack(spacing: 0) {
                    if columns.table { columns.header }
                    ScrollView {
                        LazyVStack(spacing: 0, pinnedViews: runningBatch == nil ? [] : [.sectionHeaders]) {
                            if query.page == .updates {
                                ForEach(BulkUpgradePlanner.sections(in: items)) { section in
                                    Section {
                                        rows(section.records, columns: columns)
                                    } header: {
                                        sectionHeader(section)
                                    }
                                }
                            } else {
                                rows(items, columns: columns)
                            }
                        }.padding(.horizontal, columns.inset).padding(.bottom, 10)
                    }.id(query)
                }
            }
        }
    }

    @ViewBuilder private func rows(_ records: [UpdateRecord], columns: LibraryColumns) -> some View {
        ForEach(records) { record in
            LibraryRow(record: record, model: model, page: query.page, columns: columns) { kind in
                sheet = LibrarySheet(kind: kind, id: record.id)
            }
            if records.last?.id != record.id { Divider().padding(.leading, columns.icon + 10) }
        }
    }

    private func sectionHeader(_ section: BulkUpgradeSection) -> some View {
        Group {
            if section.group == .sparkle, let session = runningBatch {
                HStack {
                    SparkleQueueSummary(session: session, onStop: model.cancelBulkUpgrade)
                    if !model.bulkTargets(for: .sparkle).isEmpty {
                        Button("加入队列") { model.upgradeAll(.sparkle) }
                            .disabled(!model.canUpgrade(.sparkle) || query.isRestricted)
                    }
                }
            } else {
                HStack(spacing: 7) {
                    Image(systemName: section.group.symbol).foregroundStyle(.secondary)
                    Text(section.group.title).font(.headline)
                    Spacer()
                    if section.group.supportsBulkUpgrade {
                        let count = model.bulkTargets(for: section.group).count
                        if count > 1 || (count == 1 && (section.group != .sparkle || model.isBulkRunning)) {
                            Button(section.group.bulkTitle) { model.upgradeAll(section.group) }
                                .buttonStyle(.borderless).font(.callout.weight(.medium))
                                .disabled(!model.canUpgrade(section.group) || query.isRestricted)
                                .help(query.isRestricted ? "清除搜索和筛选后可批量处理" : section.group.bulkHelp)
                                .accessibilityIdentifier("bulk-upgrade-\(section.group.rawValue)")
                        }
                    }
                }
            }
        }.frame(height: 30).padding(.top, 13).background(.background)
    }

    private func message(_ text: String, error: Bool, dismiss: @escaping () -> Void) -> some View {
        HStack {
            Image(systemName: error ? "exclamationmark.circle" : "info.circle")
                .foregroundStyle(error ? Color.orange : .green)
            Text(text).font(.callout).textSelection(.enabled)
            Spacer()
            Button("关闭", systemImage: "xmark", action: dismiss).labelStyle(.iconOnly).buttonStyle(.plain)
        }.padding(.horizontal, 18).padding(.top, 8)
    }

    private var showsStatus: Bool {
        model.showLastCheck || model.isChecking || model.refreshRequested ||
            model.bulkSession != nil || model.snapshot?.warnings.isEmpty == false
    }

    private func statusBar(_ visible: [UpdateRecord]) -> some View {
        HStack(spacing: 10) {
            if model.isChecking {
                if model.progress.total > 0 {
                    ProgressView(value: Double(model.progress.completed), total: Double(model.progress.total))
                        .progressViewStyle(.linear).frame(width: 110)
                } else { ProgressView().controlSize(.small) }
                Text(model.progress.message).lineLimit(1)
            } else if let session = model.bulkSession, !session.isFinished,
                      let item = session.singleItem, !visible.contains(where: { $0.id == item.id }) {
                Text(item.name).lineLimit(1)
                SparkleRowProgress(item: item).frame(width: 104)
                    .frame(height: 36)
                    .overlay(alignment: .bottom) {
                        SparkleProgressLine(fraction: item.fraction, label: "\(item.name) 安装进度")
                    }
            } else if model.showLastCheck, !model.refreshRequested {
                if let snapshot = model.snapshot {
                    Text("上次检查于 \(snapshot.completedAt, style: .relative)前")
                        .accessibilityIdentifier("last-check-time")
                } else { Text("尚未检查") }
            }
            if model.refreshRequested { Text("更新结束后刷新").lineLimit(1) }
            Spacer()
            if let session = model.bulkSession, session.isFinished {
                SparkleResult(session: session, dismiss: { model.bulkSession = nil })
                    .layoutPriority(1)
            }
            if let warnings = model.snapshot?.warnings, !warnings.isEmpty {
                Button("\(warnings.count) 条检查说明", systemImage: "info.circle") { showWarnings.toggle() }
                    .buttonStyle(.plain)
                    .popover(isPresented: $showWarnings) {
                        ScrollView {
                            Text(warnings.joined(separator: "\n\n")).textSelection(.enabled)
                                .frame(maxWidth: .infinity, alignment: .leading).padding()
                        }.frame(width: 390, height: 230)
                    }
            }
        }
        .font(.callout).foregroundStyle(.secondary).padding(.horizontal, 20)
        .frame(height: 38).accessibilityIdentifier("update-summary")
    }

    private var emptyState: some View {
        let initial = model.snapshot == nil
        let failed = query.page == .updates && !query.isRestricted && model.failureCount > 0
        let title = model.isChecking ? "正在检查" : initial ? "检查 Mac 上的软件" :
            query.isRestricted ? "没有匹配的项目" : query.page == .updates ? "没有可用更新" :
            query.page == .failed ? "没有检查失败的项目" : query.page == .ignored ?
            (query.showSkipped ? "没有已跳过的更新" : "没有已忽略的项目") : "没有项目"
        return ContentUnavailableView {
            Label(title, systemImage: model.isChecking || initial ? "arrow.triangle.2.circlepath" :
                    query.isRestricted ? "magnifyingglass" : failed ? "exclamationmark.circle" : "checkmark.circle")
        } actions: {
            if !model.isChecking {
                if initial {
                    Button("检查更新") { model.checkNow() }.buttonStyle(.borderedProminent)
                } else if query.isRestricted {
                    Button("清除筛选与搜索") { query.source = nil; query.search = "" }
                } else if failed {
                    Button("查看 \(model.failureCount) 个检查失败的项目") { navigate(.failed) }
                }
            }
        }
    }
}

private struct LibrarySheetContent: View {
    let item: LibrarySheet
    @Bindable var model: UpdateModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        if let record = model.records.first(where: { $0.id == item.id }) ?? model.skippedRecords.first(where: { $0.id == item.id }) {
            switch item.kind {
            case .github: GitHubSourceSheet(record: record, model: model)
            case .custom: CustomSourceSheet(record: record, model: model)
            case .detail:
                VStack(spacing: 0) {
                    RecordDetail(record: record, model: model)
                    Divider()
                    HStack {
                        Spacer()
                        Button("完成") { dismiss() }.keyboardShortcut(.cancelAction)
                    }.padding(14)
                }.frame(width: 500, height: 510)
                    .onChange(of: model.canEdit(record)) { _, allowed in if !allowed && model.isUpgrading && !model.isChecking { dismiss() } }
            }
        } else {
            Button("关闭") { dismiss() }.keyboardShortcut(.cancelAction).padding(30)
                .onAppear { dismiss() }
        }
    }
}

private struct LibraryColumns {
    let table: Bool
    let narrow: Bool
    var inset: CGFloat { narrow ? 14 : 22 }
    var icon: CGFloat { table || narrow ? 32 : 40 }
    var channel: CGFloat { narrow ? 104 : 134 }
    let combinedVersion: CGFloat
    let version: CGFloat = 100
    let actions: CGFloat = 122
    init(width: CGFloat, all: Bool) {
        combinedVersion = min(228, max(174, width - 570))
        narrow = width < 710
        table = all && !narrow
    }

    var header: some View {
        HStack(spacing: 10) {
            Text("项目").frame(maxWidth: .infinity, alignment: .leading)
            Text("已安装").frame(width: version, alignment: .leading)
            Text("版本 / 状态").frame(width: version, alignment: .leading)
            Text("更新渠道").frame(width: channel, alignment: .leading)
            Color.clear.frame(width: actions, height: 1)
        }.font(.callout).foregroundStyle(.secondary)
            .padding(.horizontal, inset).frame(height: 36)
            .overlay(alignment: .bottom) { Divider() }
    }
}

private struct LibraryRow: View {
    let record: UpdateRecord
    @Bindable var model: UpdateModel
    let page: AppFilter
    let columns: LibraryColumns
    let present: (LibrarySheet.Kind) -> Void

    private var installation: BulkUpgradeItem? {
        guard record.source == .sparkle, let session = model.bulkSession, !session.isFinished else { return nil }
        return session.items.first { $0.id == record.id && $0.state != .failed }
    }

    private var installed: String { record.installedVersion.isEmpty ? "未知" : record.installedVersion }
    private var latest: String { record.availableVersion ?? "未知" }
    private var retry: Bool { record.source == .appStore && [.failed, .unverified].contains(record.state) }
    private var isUpdate: Bool { record.state == .updateAvailable }
    private var action: UpdateAction { ActionResolver.action(for: record, primaryRegion: model.primaryRegion) }

    var body: some View {
        let item = installation
        HStack(spacing: 10) {
            Button { present(.detail) } label: {
                HStack(spacing: 10) {
                    Image(nsImage: model.icon(for: record)).resizable().scaledToFit()
                        .frame(width: columns.icon, height: columns.icon)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(record.name).font(.body.weight(.medium)).lineLimit(1).help(record.name)
                        if columns.narrow {
                            HStack(spacing: 6) {
                                if page == .all && !isUpdate {
                                    Text(installed).font(.callout.monospacedDigit()).foregroundStyle(.secondary).lineLimit(1)
                                }
                                versionLabel
                            }
                        }
                        if record.isPinned || record.isPreRelease {
                            Text(record.isPinned ? "已固定版本" : "预发布版").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    Spacer(minLength: 0)
                }.contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityIdentifier("detail-\(record.id)")
            if columns.table {
                Text(installed).help(installed).lineLimit(1).frame(width: columns.version, alignment: .leading)
                    .foregroundStyle(.secondary)
                versionLabel.frame(width: columns.version, alignment: .leading)
            }
            channelLabel.frame(width: columns.channel, alignment: columns.table ? .leading : .trailing)
            if !columns.table && !columns.narrow {
                versionLabel.frame(width: columns.combinedVersion, alignment: .trailing)
            }
            HStack(spacing: 9) {
                if let item, item.isActive {
                    SparkleRowProgress(item: item)
                } else {
                    Spacer(minLength: 0)
                    if let item {
                        SparkleRowStatus(item: item)
                    } else {
                        rowAction
                    }
                }
                Menu {
                    Button("查看详情…") { present(.detail) }
                    if record.canConfigureChannel {
                        Menu("更新渠道") { channelChoices }
                    }
                    Divider()
                    RecordCommands(record: record, model: model)
                } label: { Image(systemName: "ellipsis").frame(width: 20, height: 22).contentShape(Rectangle()) }
                .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
                .tint(.secondary).accessibilityLabel("\(record.name) 更多操作").help("更多操作")
            }.frame(width: columns.actions)
        }
        .padding(.vertical, 7)
        .frame(minHeight: columns.table ? 50 : 58)
        .overlay(alignment: .bottom) {
            if let item, item.isActive {
                SparkleProgressLine(fraction: item.fraction, label: "\(item.name) 安装进度")
                    .padding(.bottom, 3)
            }
        }
        .contextMenu {
            Button("查看详情…") { present(.detail) }
            if record.canConfigureChannel { Menu("更新渠道") { channelChoices } }
            Divider()
            RecordCommands(record: record, model: model)
        }
    }

    private var channelChoices: some View {
        ChannelCommands(record: record, model: model, github: { present(.github) }, custom: { present(.custom) })
    }

    @ViewBuilder private var channelLabel: some View {
        let choices = model.channelOptions(for: record)
        if record.canConfigureChannel && (choices.count > 1 || model.preferredChannels[record.channelIdentity] != nil ||
            choices.contains(where: { $0.channelID != record.channelID })) {
            Menu { channelChoices } label: {
                HStack(spacing: 4) {
                    Text(record.channelTitle).lineLimit(1)
                    Image(systemName: "chevron.up.chevron.down").font(.caption2)
                }.font(.callout).foregroundStyle(Color.pearAccent)
            }.menuStyle(.borderlessButton).menuIndicator(.hidden)
                .disabled(!model.canSelectChannel(record)).help("选择 \(record.name) 的更新渠道")
                .accessibilityIdentifier("channel-\(record.id)")
        } else if page != .updates || record.bulkGroup == .other {
            Text(record.source == .unsupported ? "未指定" : record.channelTitle)
                .font(.callout).lineLimit(1).foregroundStyle(.secondary).help(record.channelTitle)
        }
    }

    @ViewBuilder private var versionLabel: some View {
        if isUpdate {
            HStack(spacing: 7) {
                if !columns.table {
                    Text(installed).foregroundStyle(.secondary)
                    Image(systemName: "arrow.right").font(.caption).foregroundStyle(.secondary)
                }
                Text(latest).fontWeight(.medium)
            }.font(.callout.monospacedDigit()).lineLimit(1).help("\(installed) → \(latest)")
        } else {
            let status = record.state == .versionSkipped ?
                "已跳过 \(model.skippedVersions[record.id]?.displayVersion ?? latest)" : record.statusTitle
            Text(status).font(.callout).lineLimit(1).help(status)
                .foregroundStyle([.failed, .incompatible].contains(record.state) ? Color.orange : .secondary)
        }
    }

    @ViewBuilder private var rowAction: some View {
        if model.skippedVersions[record.id] != nil {
            command("恢复更新") { model.restoreSkippedUpdate(record) }
        } else if record.state == .skipped {
            command("恢复检查") { model.toggleIgnored(record) }
        } else if model.retryingAppStoreIDs.contains(record.id) {
            command("取消查询") { model.cancelAppStoreRetry(record.id) }
        } else if retry {
            command("重试") { model.retryAppStore(record) }
        } else if isUpdate && !record.isPinned {
            command(action.shortTitle, enabled: model.canPerform(record)) { model.performAction(record) }
                .help(action.title + (record.source == .sparkle ? "，应用可能会退出并重新打开" : ""))
        } else if record.state == .unsupported && record.canConfigureChannel {
            command("配置渠道") { present(.detail) }
        } else if record.state != .current {
            command("查看详情") { present(.detail) }
        }
    }

    private func command(_ title: String, enabled: Bool? = nil, run: @escaping () -> Void) -> some View {
        Button(action: run) {
            Text(title).lineLimit(1).frame(minWidth: 50)
        }.controlSize(.regular).buttonStyle(.bordered).buttonBorderShape(.capsule)
            .disabled(!(enabled ?? model.canEdit(record))).accessibilityIdentifier("action-\(record.id)")
    }
}

private extension UpdateAction {
    var shortTitle: String {
        switch self {
        case .appStore: "打开商店"
        case .microsoftAutoUpdate: "打开更新器"
        case .officialPage: "查看官网"
        case .customEntry: "打开官网"
        case .extensionDownload: "下载扩展"
        default: title
        }
    }
}

extension Color {
    static let libraryInk = Color(nsColor: NSColor(name: nil) { appearance in
        NSColor(white: appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? 0.94 : 0.12, alpha: 1)
    })
    static let libraryWarning = Color(nsColor: NSColor(name: nil) { appearance in
        if appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua {
            return NSColor(srgbRed: 1, green: 0.7, blue: 0.35, alpha: 1)
        }
        return NSColor(srgbRed: 0.7, green: 0.34, blue: 0.06, alpha: 1)
    })
    static let pearAccent = Color(nsColor: NSColor(name: nil) { appearance in
        if appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua {
            return NSColor(srgbRed: 0.45, green: 0.87, blue: 0.62, alpha: 1)
        }
        return NSColor(srgbRed: 0.09, green: 0.45, blue: 0.28, alpha: 1)
    })
}
