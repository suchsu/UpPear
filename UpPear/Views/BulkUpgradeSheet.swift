// Added for UpPear 1.3: bulk upgrade confirmation and progress surfaces.
import SwiftUI

/// Sparkle installation replaces real app bundles and quits running apps, so it
/// always passes a confirmation step. Homebrew and App Store do their own
/// visible work and do not need this sheet.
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

/// Inline progress card shown above the list while a bulk run is active or after
/// it finished with something the user should see.
struct BulkUpgradeProgress: View {
    let session: BulkUpgradeSession
    let onCancel: () -> Void
    let onDismiss: () -> Void
    @State private var expanded = true

    private var total: Int { session.items.count }
    private var finished: Int { session.completedCount }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: session.isFinished
                      ? (session.failureCount > 0 ? "exclamationmark.circle" : "checkmark.circle")
                      : "arrow.triangle.2.circlepath")
                    .foregroundStyle(session.isFinished ? (session.failureCount > 0 ? Color.orange : Color.green) : Color.secondary)
                Text("\(session.group.title) 批量升级")
                    .font(.callout.weight(.semibold))
                Text("\(finished)/\(total)")
                    .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                if let active = session.activeItem, let fraction = active.fraction, !session.isFinished {
                    Text("\(Int((fraction * 100).rounded()))%")
                        .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                }
                Spacer()
                if !session.isFinished {
                    Button(session.stopRequested ? "正在停止" : "停止后续", action: onCancel)
                        .controlSize(.small).disabled(session.stopRequested)
                }
                Button {
                    // While a run is active the card can only be collapsed:
                    // hiding it would leave the user without any progress view.
                    if session.isFinished { onDismiss() } else { expanded.toggle() }
                } label: {
                    Image(systemName: session.isFinished ? "xmark" : (expanded ? "chevron.up" : "chevron.down"))
                        .font(.caption)
                }
                .buttonStyle(.borderless)
                .help(session.isFinished ? "关闭" : (expanded ? "收起" : "展开"))
            }
            if !session.isFinished {
                ProgressView(value: session.overallFraction, total: 1)
                    .progressViewStyle(.linear)
                    .frame(maxWidth: .infinity)
                if let active = session.activeItem {
                    Text(activeMessage(active))
                        .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            if expanded {
                ScrollView {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(session.items) { item in
                            VStack(alignment: .leading, spacing: 3) {
                                HStack(alignment: .firstTextBaseline, spacing: 8) {
                                    Image(systemName: symbol(for: item.state))
                                        .foregroundStyle(color(for: item.state)).font(.caption)
                                    Text(item.name).font(.caption)
                                    Spacer(minLength: 4)
                                    Text(item.state.title)
                                        .font(.caption2).foregroundStyle(.secondary)
                                }
                                if item.isActive {
                                    if let fraction = item.fraction {
                                        ProgressView(value: fraction, total: 1).progressViewStyle(.linear)
                                    } else {
                                        ProgressView().progressViewStyle(.linear).controlSize(.small)
                                    }
                                    Text(activeMessage(item)).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                                } else if !item.message.isEmpty {
                                    Text(item.message).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                                }
                            }
                        }
                    }.padding(.vertical, 2)
                }.frame(maxHeight: 160)
                if !session.note.isEmpty {
                    Text(session.note).font(.caption2).foregroundStyle(.secondary)
                }
            }
        }
        .padding(.horizontal, 18).padding(.vertical, 12)
        .background(.quaternary.opacity(0.35), in: RoundedRectangle(cornerRadius: 10))
        .padding(.horizontal, 14).padding(.bottom, 8)
    }

    private func activeMessage(_ item: BulkUpgradeItem) -> String {
        item.phase.isEmpty ? item.message : "\(item.phase) · \(item.message)"
    }

    private func symbol(for state: BulkUpgradeItemState) -> String {
        switch state {
        case .waiting: "circle.dotted"
        case .running: "arrow.triangle.2.circlepath"
        case .succeeded: "checkmark.circle.fill"
        case .failed: "xmark.octagon.fill"
        case .skipped: "minus.circle"
        }
    }

    private func color(for state: BulkUpgradeItemState) -> Color {
        switch state {
        case .waiting: .secondary
        case .running: .secondary
        case .succeeded: .green
        case .failed: .orange
        case .skipped: .secondary
        }
    }
}
