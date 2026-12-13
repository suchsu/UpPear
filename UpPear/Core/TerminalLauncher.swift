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
        let executable: URL
    }

    /// A single action cannot fall through to the argument-free bulk path.
    static func single(_ command: BrewCommandPlan) -> Plan? {
        let name = command.packageName
        guard ActionResolver.validPackageName(name) else { return nil }
        let title: String
        switch command.arguments {
        case ["upgrade", "--formula", name], ["upgrade", "--cask", name]:
            title = "Homebrew 单项升级"
        case ["install", "--cask", "--adopt", name] where ActionResolver.validCaskToken(name):
            title = "交给 Homebrew 管理"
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
        let lines = targets.map { "\($0.name)  \($0.installedVersion) → \($0.availableVersion ?? "最新版")" }
        return makePlan(title: "Homebrew 批量升级", executable: executable, commands: commands,
                        packages: targets.compactMap(\.packageName), lines: lines)
    }

    private static func makePlan(title: String, executable: URL, commands: [[String]],
                                 packages: [String], lines: [String] = []) -> Plan {
        let command = commands.map { ([executable.path] + $0).map(shellQuote).joined(separator: " ") }
            .joined(separator: " && ")
        let summary = lines.map { "printf '  · %s\\n' " + shellQuote($0) }.joined(separator: "\n")
        // zsh reserves $status. Preserve the real exit code, including SIGINT,
        // and wait for Return even if Terminal closes successful shells.
        let script = """
        #!/bin/zsh -f
        export PATH=\(shellQuote(executable.deletingLastPathComponent().path)):/usr/bin:/bin:/usr/sbin:/sbin:$PATH
        printf '%s\\n' \(shellQuote("UpPear · " + title))
        \(summary)
        printf '%s\\n' \(shellQuote(command)) '按 Control-C 可中止。'
        trap 'interrupted=1' INT
        interrupted=0
        \(command)
        result=$?
        trap - INT
        if (( interrupted || result == 130 )); then
          result=130
          echo '操作已中止。'
        elif (( result == 0 )); then
          echo 'Homebrew 命令已完成。'
        else
          echo "Homebrew 退出码 $result，请查看上方输出。"
        fi
        echo '回到 UpPear 检查更新以核实状态。'
        if [[ -t 0 ]]; then read -r '?按回车键结束。'; fi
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
        guard plan.executable == HomebrewUpdateChecker.executable else { throw BulkUpgradeError.brewMissing }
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
