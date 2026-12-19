import Foundation
import Security
import Darwin

private extension URL {
    var physicalPath: String? {
        guard let resolved = realpath(path, nil) else { return nil }
        defer { free(resolved) }
        return String(cString: resolved)
    }
}

/// A ticket originates from an identified Sparkle install. A scan by itself
/// cannot create one, even if the app is newer than Homebrew's receipt.
struct CaskReceiptTicket: Codable, Sendable, Equatable {
    let app: AppInfo
    let brew: URL
    let name: String
    let tap: String
    let previous: String
    let receipt: Data
    let version: String
    let build: String
    var token: String { String(name.split(separator: "/").last ?? "") }
    var prefix: URL { brew.deletingLastPathComponent().deletingLastPathComponent() }
    var directory: URL { prefix.appendingPathComponent("Caskroom/" + token) }

    static func capture(_ record: UpdateRecord, brew: URL? = HomebrewUpdateChecker.executable) -> Self? {
        guard record.source == .sparkle, let app = record.app, app.teamIdentifier != nil,
              let version = record.availableVersion, let build = record.availableBuild, !build.isEmpty,
              version.wholeMatch(of: /[0-9]+(?:\.[0-9]+)*(?:-(?:alpha|beta|rc)\.?[0-9]+)?/) != nil,
              let brew, signedCopy(app) else { return nil }
        let owners = owners(of: app, brew: brew)
        guard owners.count == 1, let owner = owners.first, owner.brewExecutable == brew, !owner.isPinned, let tap = owner.tap,
              tap.wholeMatch(of: /[a-zA-Z0-9_.-]+\/[a-zA-Z0-9_.-]+/) != nil,
              ActionResolver.validPackageName(owner.name),
              owner.version.wholeMatch(of: /[0-9]+(?:\.[0-9]+)*(?:-(?:alpha|beta|rc)\.?[0-9]+)?/) != nil,
              CaskVersion(owner.version) < CaskVersion(version),
              (record.channelCandidates ?? []).filter({ $0.source == .homebrewCask }).map(\.packageName) == [owner.name],
              let token = owner.name.split(separator: "/").last else { return nil }
        let directory = brew.deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Caskroom/\(token)")
        guard let receipt = try? Data(contentsOf: directory.appendingPathComponent(".metadata/INSTALL_RECEIPT.json")) else { return nil }
        return Self(app: app, brew: brew, name: owner.name, tap: tap, previous: owner.version,
                    receipt: receipt, version: version, build: build)
    }

    func confirmed() -> Self? {
        guard let fresh = AppScanner.getAppInfo(atPath: app.path) else { return nil }
        let installed = SourceDiscovery.identify(fresh)
        guard app.bundleIdentifier == installed.bundleIdentifier, app.teamIdentifier == installed.teamIdentifier,
              installed.appVersion == version, installed.appBuildNumber == build,
              installed.installationFileID != nil, Self.signedCopy(installed) else { return nil }
        return Self(app: installed, brew: brew, name: name, tap: tap, previous: previous,
                    receipt: receipt, version: version, build: build)
    }

    private static func signedCopy(_ app: AppInfo) -> Bool {
        guard app.path.path == app.path.physicalPath, app.path == app.bundlePath,
              !app.isAppStore, !app.wrapped, !app.isSetapp, !app.bundleIdentifier.isEmpty,
              let team = app.teamIdentifier, !team.isEmpty else { return false }
        var code: SecStaticCode?
        var info: CFDictionary?
        guard SecStaticCodeCreateWithPath(app.path as CFURL, [], &code) == errSecSuccess, let code,
              SecStaticCodeCheckValidity(code, SecCSFlags(rawValue: kSecCSCheckAllArchitectures), nil) == errSecSuccess,
              SecCodeCopySigningInformation(code, SecCSFlags(rawValue: kSecCSSigningInformation), &info) == errSecSuccess,
              let dict = info as? [String: Any] else { return false }
        return dict[kSecCodeInfoTeamIdentifier as String] as? String == team &&
            dict[kSecCodeInfoIdentifier as String] as? String == app.bundleIdentifier
    }

    static func owners(of app: AppInfo, brew: URL) -> [InstalledPackage] {
        let installed = HomebrewInstallation.candidates.filter(HomebrewInstallation.executable)
        let prefixes = installed.contains(brew) ? installed : [brew]
        return prefixes.flatMap { executable in
            HomebrewUpdateChecker.loadInstalledPackages(apps: [app], includeFormulae: false, brewExecutable: executable)
                .packages.filter { $0.app?.id == app.id }
        }
    }
}

enum CaskReceiptSync {
    enum Result: Equatable { case complete, pending, skipped, failed(String) }
    private enum Invalid: Error { case layout }
    private static var fm: FileManager { .default }

    static func review(_ ticket: CaskReceiptTicket) async -> Result {
        guard let url = Bundle.main.url(forResource: "RefreshCask", withExtension: "rb"),
              let script = try? String(contentsOf: url, encoding: .utf8),
              ticket.brew == HomebrewUpdateChecker.executable else { return .skipped }
        return await transaction(ticket, script: script) { ticket.confirmed() == ticket }
    }

    // Check both sides of the exchange for concurrent changes, including
    // config.json and the saved definition, not just INSTALL_RECEIPT.json.
    private static func metadata(_ directory: URL) throws -> [String: Data] {
        let root = directory.appendingPathComponent(".metadata")
        guard let files = fm.enumerator(atPath: root.path) else { throw Invalid.layout }
        var result: [String: Data] = [:]
        for case let path as String in files {
            let url = root.appendingPathComponent(path)
            let attrs = try fm.attributesOfItem(atPath: url.path)
            guard attrs[.type] as? FileAttributeType == .typeRegular else {
                guard attrs[.type] as? FileAttributeType == .typeDirectory else { throw Invalid.layout }
                continue
            }
            guard result.count < 16, (attrs[.size] as? NSNumber)?.intValue ?? Int.max < 4_000_000 else { throw Invalid.layout }
            result[path] = try Data(contentsOf: url)
        }
        return result
    }

    /// Only app links and direct binary links into the app are supported.
    private static func validate(_ root: URL, ticket t: CaskReceiptTicket, version: String) throws -> Data {
        let metadata = root.appendingPathComponent(".metadata")
        let stage = root.appendingPathComponent(version)
        let link = stage.appendingPathComponent(t.app.path.lastPathComponent)
        let names = try fm.contentsOfDirectory(atPath: root.path)
        guard Set(names) == [".metadata", version], root.physicalPath == root.path,
              stage.physicalPath == stage.path,
              try fm.contentsOfDirectory(atPath: stage.path) == [link.lastPathComponent],
              try fm.destinationOfSymbolicLink(atPath: link.path) == t.app.path.path,
              metadata.physicalPath == metadata.path,
              let files = fm.enumerator(atPath: metadata.path) else { throw Invalid.layout }
        for case let path as String in files {
            let attrs = try fm.attributesOfItem(atPath: metadata.appendingPathComponent(path).path)
            let kind = attrs[.type] as? FileAttributeType
            guard kind == .typeRegular || kind == .typeDirectory else { throw Invalid.layout }
        }
        let versions = try fm.contentsOfDirectory(atPath: metadata.path).filter { !$0.hasSuffix(".json") }
        let data = try Data(contentsOf: metadata.appendingPathComponent("INSTALL_RECEIPT.json"))
        guard versions == [version],
              let dict = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let source = dict["source"] as? [String: Any], source["tap"] as? String == t.tap,
              source["version"] as? String == version,
              let artifacts = dict["uninstall_artifacts"] as? [[String: Any]],
              artifacts.compactMap({ $0["app"] as? [String] }) == [[link.lastPathComponent]] else { throw Invalid.layout }
        for artifact in artifacts where artifact["binary"] != nil {
            guard let binary = artifact["binary"] as? [Any], let source = binary.first as? String,
                  source.hasPrefix(t.app.path.path + "/"), URL(fileURLWithPath: source).physicalPath == source,
                  fm.isExecutableFile(atPath: source) else { throw Invalid.layout }
            let target = (binary.last as? [String: String])?["target"] ?? URL(fileURLWithPath: source).lastPathComponent
            let command = t.prefix.appendingPathComponent("bin/" + target)
            guard !target.contains("/"), (try? fm.destinationOfSymbolicLink(atPath: command.path)) != nil,
                  command.physicalPath == source else { throw Invalid.layout }
        }
        return data
    }

    static func transaction(_ t: CaskReceiptTicket, script: String,
                            identity: @Sendable () -> Bool) async -> Result {
        guard ActionResolver.validPackageName(t.name), ActionResolver.validCaskToken(t.token),
              CaskVersion(t.previous) < CaskVersion(t.version),
              t.app.appVersion == t.version, t.app.appBuildNumber == t.build,
              t.previous.wholeMatch(of: /[0-9]+(?:\.[0-9]+)*(?:-(?:alpha|beta|rc)\.?[0-9]+)?/) != nil,
              t.version.wholeMatch(of: /[0-9]+(?:\.[0-9]+)*(?:-(?:alpha|beta|rc)\.?[0-9]+)?/) != nil,
              t.prefix.path == t.prefix.physicalPath, identity() else { return .skipped }
        let live = t.directory
        let pin = t.prefix.appendingPathComponent("var/homebrew/pinned_casks/" + t.token)
        guard !fm.fileExists(atPath: pin.path), (try? fm.destinationOfSymbolicLink(atPath: pin.path)) == nil else { return .skipped }
        let lock = t.prefix.appendingPathComponent("var/homebrew/locks/\(t.token).cask.lock")
        let fd = open(lock.path, O_CREAT | O_RDWR | O_NOFOLLOW | O_CLOEXEC, 0o600)
        guard fd >= 0 else { return .skipped }
        defer { close(fd) }
        guard flock(fd, LOCK_EX | LOCK_NB) == 0 else { return .pending }
        func matches(_ version: String) -> Bool {
            var held = stat(), current = stat()
            let owners = CaskReceiptTicket.owners(of: t.app, brew: t.brew)
            return fstat(fd, &held) == 0 && lstat(lock.path, &current) == 0 && current.st_ino == held.st_ino &&
                owners.count == 1 && owners[0].brewExecutable == t.brew && owners[0].name == t.name && owners[0].tap == t.tap &&
                owners[0].version == version && !owners[0].isPinned
        }
        guard matches(t.previous), (try? validate(live, ticket: t, version: t.previous)) == t.receipt else { return .skipped }
        let root = t.prefix.appendingPathComponent(".uppear-" + UUID().uuidString)
        let copy = root.appendingPathComponent(t.token)
        var retainBackup = false
        do {
            try fm.createDirectory(at: root, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
            defer { if !retainBackup { try? fm.removeItem(at: root) } }
            let original = try metadata(live)
            try fm.copyItem(at: live, to: copy)
            guard try validate(copy, ticket: t, version: t.previous) == t.receipt else { throw Invalid.layout }
            let args = ["root": root.path, "prefix": t.prefix.path, "app": t.app.path.path, "token": t.token,
                        "tap": t.tap, "previous": t.previous, "version": t.version]
            let input = String(decoding: try JSONEncoder().encode(args), as: UTF8.self)
            let result = try await CommandRunner.run(executable: t.brew, arguments: ["ruby", "-e", script, input],
                timeout: 45, environmentOverrides: ["HOMEBREW_DEVELOPER": "1"])
            let status = result.output.trimmingCharacters(in: .whitespacesAndNewlines)
            guard result.exitCode == 0 else {
                return .failed("Homebrew (\(result.exitCode)) " + String(result.error.prefix(400)))
            }
            if status == "UPPEAR:pending" { return .pending }
            guard status == "UPPEAR:prepared", identity(), matches(t.previous),
                  try validate(live, ticket: t, version: t.previous) == t.receipt else { return .skipped }
            let prepared = try validate(copy, ticket: t, version: t.version)
            let replacement = try metadata(copy)
            guard try metadata(live) == original, !Task.isCancelled else { return .skipped }
            // macOS swaps both directories or neither. No copy/delete fallback.
            guard renamex_np(live.path, copy.path, UInt32(RENAME_SWAP)) == 0 else { return .skipped }
            retainBackup = true
            if identity(), matches(t.version), (try? validate(live, ticket: t, version: t.version)) == prepared,
               (try? metadata(live)) == replacement, (try? metadata(copy)) == original {
                retainBackup = false
                return .complete
            }
            // Don't replace a third party's intervening change with stale data.
            if (try? metadata(live)) == replacement,
               renamex_np(live.path, copy.path, UInt32(RENAME_SWAP)) == 0,
               matches(t.previous), (try? metadata(live)) == original, (try? validate(live, ticket: t, version: t.previous)) == t.receipt {
                retainBackup = false
                return .failed("回读异常，原记录已恢复。")
            }
            return .failed("未能确认恢复结果，保留现场：\(root.path)")
        } catch { return .failed(error.localizedDescription) }
    }
}
