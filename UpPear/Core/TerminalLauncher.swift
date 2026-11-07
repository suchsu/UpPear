// Added for UpPear 1.3: run Homebrew work where the user can see it.
//
// A long `brew upgrade` must never run invisibly: sudo prompts, conflicts and
// slow downloads are only actionable in a real Terminal window. UpPear writes a
// `.command` script and opens it with Terminal, so no automation permission is
// required and the user keeps a normal interactive shell.
import AppKit
import Foundation

enum BulkUpgradeError: Error, LocalizedError {
    case brewMissing, terminalMissing, noTargets, sparkleUnavailable

    var errorDescription: String? {
        switch self {
        case .brewMissing: "未找到可执行的 brew，请先安装 Homebrew。"
        case .terminalMissing: "未找到终端 App，无法在前台展示升级过程。"
        case .noTargets: "没有可执行升级的项目。"
        case .sparkleUnavailable: "该项目没有可用的 Sparkle 更新源。"
        }
    }
}

enum TerminalLauncher {
    struct Plan: Sendable {
        let script: String
        let title: String
        let packages: [String]
    }

    static func brewUpgradePlan(records: [UpdateRecord]) -> Plan? {
        let targets = records.filter { record in
            if case .brewUpgrade = ActionResolver.action(for: record) { return true }
            return false
        }
        guard !targets.isEmpty else { return nil }
        let brew = targets.first?.brewExecutable?.path ?? "brew"
        var lines = records.compactMap { record -> String? in
            guard record.state == .updateAvailable || record.state == .versionSkipped else { return nil }
            let from = record.installedVersion.isEmpty ? "未知版本" : record.installedVersion
            return "\(record.name)  \(from) → \(record.availableVersion ?? "最新版")  [\(record.source.title)]"
        }
        if lines.isEmpty { lines = ["（未列出具体项目，Homebrew 将升级所有过期的软件包）"] }
        var script = """
        #!/bin/zsh -l
        # 由 UpPear 生成（\(Date.now.formatted(date: .numeric, time: .standard))）。
        # 这个窗口就是实际执行升级的地方：可以随时 Control-C 中止，也可直接输入 sudo 密码。
        clear
        echo "UpPear · Homebrew 批量升级"
        echo "========================================"
        echo "本次检测到的可用更新："
        """
        for line in lines { script += "\nprintf '  · %s\\n' " + shellQuote(line) }
        script += """

        echo ""
        echo "即将执行：\(brew) upgrade"
        echo "如需中止，按 Control-C。"
        echo "========================================"
        \(shellQuote(brew)) upgrade
        status=$?
        echo "========================================"
        if [ $status -eq 0 ]; then
          echo "✅ Homebrew 批量升级已完成。"
        else
          echo "⚠️ brew upgrade 退出码 $status，请查看上方输出。"
        fi
        echo "回到 UpPear 点击「检查更新」即可刷新状态。这个窗口会保留。"
        """
        return Plan(script: script, title: "UpPear · Homebrew 批量升级",
                    packages: targets.compactMap(\.packageName))
    }

    /// Writes the script and reveals it in Terminal, foregrounded.
    @MainActor
    static func open(_ plan: Plan) async throws -> URL {
        let terminal = terminalURL()
        guard let terminal else { throw BulkUpgradeError.terminalMissing }
        let directory = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("UpPear/terminal", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let stamp = Int(Date().timeIntervalSince1970)
        let scriptURL = directory.appendingPathComponent("UpPear-brew-\(stamp).command")
        try plan.script.write(to: scriptURL, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: scriptURL.path)
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = true
        _ = try await NSWorkspace.shared.open([scriptURL], withApplicationAt: terminal, configuration: configuration)
        NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.Terminal").first?
            .activate(options: [.activateAllWindows])
        return scriptURL
    }

    static func terminalURL() -> URL? {
        ["/System/Applications/Utilities/Terminal.app", "/Applications/Utilities/Terminal.app"]
            .first { FileManager.default.fileExists(atPath: $0) }
            .map { URL(fileURLWithPath: $0) }
    }

    static func shellQuote(_ string: String) -> String {
        if string.range(of: #"^[A-Za-z0-9_@+./:=-]+$"#, options: .regularExpression) != nil { return string }
        return "'" + string.replacingOccurrences(of: "'", with: "'\"'\"'") + "'"
    }
}
