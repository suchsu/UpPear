// Added for UpPear 1.3: bulk upgrade confirmation and progress surfaces.
import SwiftUI

/// Only batch installs need this confirmation.
struct SparkleBulkConfirmation: View {
    let records: [UpdateRecord]
    @Bindable var model: UpdateModel

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Label("全部升级 \(records.count) 个 Sparkle 应用", systemImage: "sparkles").font(.title2.bold())
            Text("将按顺序使用各应用的更新源安装。正在运行的应用可能会退出并重新打开，请先保存内容。")
                .font(.callout).foregroundStyle(.secondary)
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(records) { record in
                        HStack(spacing: 10) {
                            Image(systemName: "arrow.up.circle").foregroundStyle(.green)
                            Text(record.name).font(.callout)
                            Spacer()
                            Text("\(record.installedVersion) → \(record.availableVersion ?? "—")")
                                .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                        }
                    }
                }.padding(.vertical, 4)
            }
            .frame(maxHeight: 260)
            Text("如需管理员授权，系统会弹出授权窗口。停止后续升级时，当前项目仍会继续。")
                .font(.caption).foregroundStyle(.secondary)
            HStack {
                Spacer()
                Button("取消") { model.cancelSparkleBulkConfirmation() }.keyboardShortcut(.cancelAction)
                Button("开始全部升级") { model.confirmSparkleBulk() }
                    .buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction)
                    .accessibilityIdentifier("bulk-sparkle-confirm")
            }
        }
        .padding(26)
        .frame(width: 560)
    }
}

/// The percentage and bar always use the same fraction. Round down at
/// the end so the last app in a long queue cannot show 100% prematurely.
private func percent(_ fraction: Double) -> String {
    let value = Int((fraction * 100).rounded())
    return "\(fraction < 1 ? min(99, value) : value)%"
}

/// The host row supplies the width and bottom inset. The line never
/// participates in column sizing or intercepts clicks.
struct SparkleProgressLine: View {
    let fraction: Double?
    let label: String

    var body: some View {
        Group {
            if let fraction {
                GeometryReader { bounds in
                    Capsule().fill(.secondary.opacity(0.16))
                        .overlay(alignment: .leading) {
                            Capsule().fill(Color.pearAccent)
                                .frame(width: bounds.size.width * fraction)
                        }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityValue(percent(fraction))
            } else {
                ProgressView().progressViewStyle(.linear).controlSize(.small)
                    .scaleEffect(x: 1, y: 0.45)
            }
        }
        .frame(height: 2.5)
        .accessibilityLabel(label)
        .allowsHitTesting(false)
    }
}

struct SparkleQueueSummary: View {
    let session: BulkUpgradeSession
    let onStop: () -> Void

    var body: some View {
        let fraction = session.overallFraction
        HStack(spacing: 10) {
            Image(systemName: session.group.symbol)
            Text(session.group.title).font(.headline).foregroundStyle(.primary)
            Spacer()
            Text("已处理 \(session.completedCount)/\(session.items.count)")
            Text(percent(fraction)).frame(width: 38, alignment: .trailing)
            Button(session.stopRequested ? "正在停止" : "停止后续", action: onStop)
                .controlSize(.small)
                .disabled(session.stopRequested || !session.items.contains { $0.state == .waiting })
                .help("当前应用完成后停止，跳过剩余应用")
                .accessibilityIdentifier("sparkle-stop")
        }
        .font(.callout.monospacedDigit())
        .foregroundStyle(.secondary)
        .frame(height: 30)
        .overlay(alignment: .bottom) {
            SparkleProgressLine(fraction: fraction, label: "Sparkle 总进度")
        }
        .accessibilityIdentifier("sparkle-total")
    }
}

struct SparkleRowProgress: View {
    let item: BulkUpgradeItem

    var body: some View {
        VStack(alignment: .trailing, spacing: 2) {
            HStack(spacing: 5) {
                Text(item.phase).fontWeight(.medium)
                if let fraction = item.fraction {
                    Text(percent(fraction)).foregroundStyle(Color.pearAccent)
                }
            }
            if !item.message.isEmpty {
                Text(item.message).foregroundStyle(.secondary)
            }
        }
        .font(.caption.monospacedDigit()).lineLimit(1).minimumScaleFactor(0.8)
        .frame(maxWidth: .infinity, alignment: .trailing)
        .help([item.phase, item.message].filter { !$0.isEmpty }.joined(separator: " · "))
        .accessibilityIdentifier("sparkle-progress-\(item.id)")
    }
}

struct SparkleRowStatus: View {
    let item: BulkUpgradeItem
    var body: some View {
        Group {
            switch item.state {
            case .waiting: Label("等待中", systemImage: "clock").foregroundStyle(.secondary)
            case .succeeded: Label("已更新", systemImage: "checkmark.circle.fill").foregroundStyle(Color.pearAccent)
            case .failed: Label("失败", systemImage: "exclamationmark.circle").foregroundStyle(Color.libraryWarning)
            case .skipped: Label("跳过", systemImage: "minus.circle").foregroundStyle(.secondary)
            case .running: EmptyView()
            }
        }.font(.callout).lineLimit(1).help(item.message.isEmpty ? item.state.title : item.message)
    }
}

/// The automatic recheck can remove installed apps from the list. Keep
/// their outcomes accessible from the status bar until dismissed.
struct SparkleResult: View {
    let session: BulkUpgradeSession
    let dismiss: () -> Void
    @State private var showDetails = false

    private var summary: String {
        if let item = session.singleItem { return "\(item.name) 更新\(item.state.title)" }
        let successes = session.items.filter { $0.state == .succeeded }.count
        let skipped = session.items.count - successes - session.failureCount
        var text = "已更新 \(successes) 个"
        if session.failureCount > 0 { text += "，失败 \(session.failureCount) 个" }
        if skipped > 0 { text += "，跳过 \(skipped) 个" }
        return text
    }

    var body: some View {
        HStack(spacing: 6) {
            Button { showDetails.toggle() } label: {
                Label(summary, systemImage: session.failureCount > 0 ? "exclamationmark.circle" : "checkmark.circle")
                    .foregroundStyle(session.failureCount > 0 ? Color.libraryWarning : Color.pearAccent)
                    .lineLimit(1)
            }
            .help("查看更新结果")
            .popover(isPresented: $showDetails) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(session.items) { item in
                            VStack(alignment: .leading, spacing: 3) {
                                HStack {
                                    Text(item.name).fontWeight(.medium)
                                    Spacer()
                                    SparkleRowStatus(item: item)
                                }
                                Text(item.message).font(.callout).foregroundStyle(.secondary).textSelection(.enabled)
                            }
                        }
                    }.padding()
                }.frame(width: 340).frame(maxHeight: 260)
            }
            Button("关闭更新结果", systemImage: "xmark", action: dismiss).labelStyle(.iconOnly)
        }.buttonStyle(.plain)
    }
}
