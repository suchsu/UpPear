import Foundation
import os

enum HomebrewInstallation: Equatable, Sendable {
    case checking, missing, installed(URL), incomplete(String), unsupported

    var message: String {
        switch self {
        case .checking: L10n.text("HomebrewInstallation.e086eba1", "正在检测 Homebrew…")
        case .missing: L10n.text("HomebrewInstallation.0ba6749e", "未安装 Homebrew，其他更新来源和 Cask 目录仍可使用。")
        case .installed(let url): L10n.text("HomebrewInstallation.cf65d3e4", "已安装 · ") + url.path
        case .incomplete(let path): L10n.text("HomebrewInstallation.c024dcc1", "发现 Homebrew 安装痕迹，暂时无法使用。请检查路径和权限后重新检测。\n") + path
        case .unsupported: L10n.text("HomebrewInstallation.a711bfaa", "当前 Homebrew 安装方式需要 macOS 15 或更高版本。请查看官方安装说明。")
        }
    }

    static var candidates: [URL] {
        let env = ProcessInfo.processInfo.environment
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        var paths = ["/opt/homebrew/bin/brew", "/usr/local/bin/brew"]
        if let prefix = env["HOMEBREW_PREFIX"], prefix.hasPrefix("/") { paths.append(prefix + "/bin/brew") }
        paths += [home + "/homebrew/bin/brew", home + "/.homebrew/bin/brew", "/usr/local/homebrew/bin/brew"]
        paths += (env["PATH"] ?? "").split(separator: ":").filter { $0.hasPrefix("/") }.map { $0 + "/brew" }
        var seen = Set<String>()
        return paths.filter { seen.insert($0).inserted }.map { URL(fileURLWithPath: $0) }
    }

    static func executable(_ url: URL) -> Bool {
        let fm = FileManager.default
        guard fm.isExecutableFile(atPath: url.path) else { return false }
        let script = url.resolvingSymlinksInPath()
        let root = script.deletingLastPathComponent().deletingLastPathComponent()
        return script.lastPathComponent == "brew" && fm.isReadableFile(atPath: root.appendingPathComponent("Library/Homebrew/brew.sh").path)
    }

    // Use the same verified prefix for inventory, adoption and Terminal
    // dispatch even when another, incomplete installation appears first.
    private static let verified = OSAllocatedUnfairLock<HomebrewInstallation>(initialState: .checking)

    static var currentExecutable: URL? {
        switch verified.withLock({ $0 }) {
        case .checking: return candidates.first(where: executable)
        case .installed(let url): return executable(url) ? url : nil
        default: return nil
        }
    }

    static func detect() async -> Self {
        let result = await detect(paths: candidates)
        if !Task.isCancelled { verified.withLock { $0 = result } }
        return result
    }

    static func detect(paths: [URL], major: Int = ProcessInfo.processInfo.operatingSystemVersion.majorVersion) async -> Self {
        var trace: String?
        let fm = FileManager.default
        for url in paths {
            let prefix = url.deletingLastPathComponent().deletingLastPathComponent()
            if executable(url),
               let result = try? await CommandRunner.run(executable: url, arguments: ["--prefix"], timeout: 8),
               result.exitCode == 0, result.output.trimmingCharacters(in: .whitespacesAndNewlines) == prefix.path,
               let version = try? await CommandRunner.run(executable: url, arguments: ["--version"], timeout: 8),
               version.exitCode == 0, version.output.hasPrefix("Homebrew ") {
                return .installed(url)
            }
            if trace == nil {
                let traces = [url.path, prefix.path + "/Caskroom", prefix.path + "/Cellar", prefix.path + "/Library/Homebrew",
                              prefix.path + "/Homebrew/Library/Homebrew"]
                trace = traces.first { fm.fileExists(atPath: $0) || (try? fm.destinationOfSymbolicLink(atPath: $0)) != nil }
            }
        }
        if let trace { return .incomplete(trace) }
        return major >= 15 ? .missing : .unsupported
    }
}
