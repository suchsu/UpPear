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
        case .brewMissing: L10n.text("TerminalLauncher.1214b5d5", "未找到可执行的 brew，请先安装 Homebrew。")
        case .terminalMissing: L10n.text("TerminalLauncher.77aaae3c", "未找到终端 App，无法在前台展示升级过程。")
        case .noTargets: L10n.text("TerminalLauncher.5aa14e6a", "没有可执行升级的项目。")
        case .sparkleUnavailable: L10n.text("TerminalLauncher.8ebc3696", "该项目没有可用的 Sparkle 更新源。")
        }
    }
}

enum TerminalLauncher {
    struct Plan: Sendable {
        let script: String
        let title: String
        let packages: [String]
        let executable: URL
        var installsHomebrew = false
    }

    static var installHomebrew: Plan {
        let script = """
        #!/bin/zsh -f
        export PATH=/usr/bin:/bin:/usr/sbin:/sbin
        unset NONINTERACTIVE CI
        if [[ -e /opt/homebrew/bin/brew || -e /usr/local/bin/brew ]]; then
          printf '%s\\n' \(shellQuote(L10n.text("TerminalLauncher.8eb16031", "已发现 Homebrew，请回到 UpPear 重新检测。")))
          exit 1
        fi
        /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
        result=$?
        printf '%s\\n' \(shellQuote(L10n.text("TerminalLauncher.a991d562", "请回到 UpPear 查看检测结果。")))
        if [[ -t 0 ]]; then read -r \(shellQuote("?" + L10n.text("TerminalLauncher.01c56d16", "按回车键结束。"))); fi
        exit "$result"
        """
        return Plan(script: script, title: L10n.text("TerminalLauncher.3636c9f2", "安装 Homebrew"), packages: [], executable: URL(fileURLWithPath: "/bin/bash"), installsHomebrew: true)
    }

    /// The completion file contains only process status. Never capture stdin
    /// or Terminal output. Report completion before the optional Return prompt.
    static func tracked(_ plan: Plan, marker: URL) -> Plan {
        let path = shellQuote(marker.path)
        let header = """
        #!/bin/zsh -f
        readonly uppear_marker=\(path)
        print -r -- "pid:$$" > "$uppear_marker"
        trap 'print -r -- "exit:$?" > "$uppear_marker"' EXIT
        """
        var script = plan.script
        if let start = script.range(of: "#!/bin/zsh -f", options: .anchored) {
            script.replaceSubrange(start, with: header)
        }
        if let end = script.range(of: "if [[ -t 0 ]];", options: .backwards) {
            script.insert(contentsOf: "trap - EXIT\nprint -r -- \"exit:$result\" > \"$uppear_marker\"\n", at: end.lowerBound)
        }
        return Plan(script: script, title: plan.title, packages: plan.packages, executable: plan.executable, installsHomebrew: plan.installsHomebrew)
    }

    @MainActor
    static func perform(_ plan: Plan) async throws -> Int32 {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("UpPear/terminal", isDirectory: true)
        let marker = dir.appendingPathComponent(UUID().uuidString)
        let script = try await open(tracked(plan, marker: marker))
        defer {
            try? FileManager.default.removeItem(at: marker)
            try? FileManager.default.removeItem(at: script)
        }
        var started = false
        for second in 0... {
            try await Task.sleep(for: .seconds(1))
            let value = (try? String(contentsOf: marker, encoding: .utf8))?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            if value.hasPrefix("exit:"), let code = Int32(value.dropFirst(5)) { return code }
            if value.hasPrefix("pid:"), let pid = Int32(value.dropFirst(4)), pid > 1 {
                started = true
                if kill(pid, 0) != 0 && errno == ESRCH { return 130 }
            }
            if !started && second >= 90 { throw CheckError.timedOut }
        }
        throw CancellationError()
    }

    /// A single action cannot fall through to the argument-free bulk path.
    static func single(_ command: BrewCommandPlan) -> Plan? {
        let name = command.packageName
        guard ActionResolver.validPackageName(name) else { return nil }
        let title: String
        switch command.arguments {
        case ["upgrade", "--formula", name], ["upgrade", "--cask", name]:
            title = L10n.text("TerminalLauncher.546116d5", "Homebrew 单项升级")
        case ["install", "--cask", "--adopt", name] where ActionResolver.validCaskToken(name):
            title = L10n.text("TerminalLauncher.10d60c09", "交给 Homebrew 管理")
        default: return nil
        }
        return makePlan(title: title, executable: command.executable, commands: [command.arguments], packages: [name])
    }

    static func brewUpgradePlan(records: [UpdateRecord]) -> Plan? {
        let targets = BulkUpgradePlanner.brewTargets(in: records)
        guard let executable = targets.first?.brewExecutable,
              targets.allSatisfy({ $0.brewExecutable == executable }) else { return nil }
        // Never issue an unqualified upgrade, even when all targets were excluded.
        // Keep the namespaces separate when a formula and cask share a name.
        var commands: [[String]] = []
        for source in [UpdateSource.homebrewFormula, .homebrewCask] {
            let names = targets.filter { $0.source == source }.compactMap(\.packageName)
            if !names.isEmpty {
                commands.append(["upgrade", source == .homebrewCask ? "--cask" : "--formula"] + names)
            }
        }
        guard !commands.isEmpty else { return nil }
        let lines = targets.map { "\($0.name)  \($0.installedVersion) → \($0.availableVersion ?? L10n.text("TerminalLauncher.1f41bacb", "最新版"))" }
        return makePlan(title: L10n.text("TerminalLauncher.2df2b53e", "Homebrew 批量升级"), executable: executable, commands: commands,
                        packages: targets.compactMap(\.packageName), lines: lines)
    }

    private static func makePlan(title: String, executable: URL, commands: [[String]],
                                 packages: [String], lines: [String] = []) -> Plan {
        let command = commands.map { ([executable.path] + $0).map(shellQuote).joined(separator: " ") }
            .joined(separator: " && ")
        let marker = "UPPEAR_EXIT_CODE"
        let resultMessage = L10n.text("TerminalLauncher.1f2dde13", "Homebrew 退出码 %1$@，请查看上方输出。", marker)
            .components(separatedBy: marker).map(shellQuote).joined(separator: #""$result""#)
        let summary = lines.map { "printf '  · %s\\n' " + shellQuote($0) }.joined(separator: "\n")
        // zsh reserves $status. Preserve the real exit code, including SIGINT,
        // and wait for Return even if Terminal closes successful shells.
        let script = """
        #!/bin/zsh -f
        export PATH=\(shellQuote(executable.deletingLastPathComponent().path)):/usr/bin:/bin:/usr/sbin:/sbin:$PATH
        printf '%s\\n' \(shellQuote("UpPear · " + title))
        \(summary)
        printf '%s\\n' \(shellQuote(command)) \(shellQuote(L10n.text("TerminalLauncher.061250a3", "按 Control-C 可中止。")))
        trap 'interrupted=1' INT
        interrupted=0
        \(command)
        result=$?
        trap - INT
        if (( interrupted || result == 130 )); then
          result=130
          printf '%s\\n' \(shellQuote(L10n.text("TerminalLauncher.4b092d2f", "操作已中止。")))
        elif (( result == 0 )); then
          printf '%s\\n' \(shellQuote(L10n.text("TerminalLauncher.cec761e2", "Homebrew 命令已完成。")))
        else
          printf '%s\\n' \(resultMessage)
        fi
        printf '%s\\n' \(shellQuote(L10n.text("TerminalLauncher.c51d4e33", "回到 UpPear 检查更新以核实状态。")))
        if [[ -t 0 ]]; then read -r \(shellQuote("?" + L10n.text("TerminalLauncher.01c56d16", "按回车键结束。"))); fi
        exit "$result"
        """
        return Plan(script: script, title: title, packages: packages, executable: executable)
    }

    static func write(_ plan: Plan, in directory: URL) throws -> URL {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true,
                                                attributes: [.posixPermissions: 0o700])
        let scriptURL = directory.appendingPathComponent("UpPear-brew-\(UUID().uuidString).command")
        try Data(plan.script.utf8).write(to: scriptURL, options: .withoutOverwriting)
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: scriptURL.path)
        return scriptURL
    }

    @MainActor
    static func open(_ plan: Plan, terminal: URL? = terminalURL()) async throws -> URL {
        guard let terminal else { throw BulkUpgradeError.terminalMissing }
        if plan.packages.isEmpty {
            guard plan.executable == installHomebrew.executable,
                  plan.installsHomebrew else { throw BulkUpgradeError.noTargets }
        } else if plan.executable != HomebrewUpdateChecker.executable {
            throw BulkUpgradeError.brewMissing
        }
        let directory = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("UpPear/terminal", isDirectory: true)
        let scriptURL = try write(plan, in: directory)
        try await reveal(scriptURL, in: terminal)
        return scriptURL
    }

    @MainActor
    static func reveal(_ scriptURL: URL, in terminal: URL) async throws {
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = true
        let app = try await NSWorkspace.shared.open([scriptURL], withApplicationAt: terminal, configuration: configuration)
        app.activate(options: [.activateAllWindows])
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
