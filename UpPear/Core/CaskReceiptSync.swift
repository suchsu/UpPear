import CryptoKit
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

extension InstalledPackage {
    // Homebrew identifies a third-party app by owner/tap/token, but every
    // Caskroom directory (and its lock) uses just the last component.
    var receiptToken: String? {
        guard isCask, let tap, ActionResolver.validPackageName(name),
              let last = name.split(separator: "/").last else { return nil }
        let token = String(last)
        guard ActionResolver.validCaskToken(token),
              name == (isCustomTap ? tap + "/" + token : token) else { return nil }
        return token
    }

    // Scan only literal, single-app tap files. Never run tap Ruby for discovery.
    // The exact file must still match when Homebrew verifies all artifacts.
    func localCaskRevision(target: String) -> String? {
        guard isCustomTap, let token = receiptToken, let tap, let path = tapRbPath, let app else { return nil }
        let parts = tap.split(separator: "/")
        guard parts.count == 2 else { return nil }
        let prefix = brewExecutable.deletingLastPathComponent().deletingLastPathComponent().path
        let casks = "/Library/Taps/\(parts[0])/homebrew-\(parts[1])/Casks/"
        let file = URL(fileURLWithPath: path)
        guard [prefix, prefix + "/Homebrew"].contains(where: { root in
            path == root + casks + token + ".rb" || path == root + casks + String(token.prefix(1)) + "/" + token + ".rb"
        }), file.physicalPath == path, let attrs = try? FileManager.default.attributesOfItem(atPath: path),
            attrs[.type] as? FileAttributeType == .typeRegular,
            (attrs[.size] as? NSNumber)?.intValue ?? Int.max <= 128 * 1024,
            let data = try? Data(contentsOf: file), let text = String(data: data, encoding: .utf8)
        else { return nil }
        let lines = text.components(separatedBy: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty && !$0.hasPrefix("#") }
        guard lines.first == "cask \"\(token)\" do", lines.last == "end",
              lines.filter({ $0.hasPrefix("version ") }) == ["version \"\(target)\""],
              lines.filter({ $0.hasPrefix("app ") }) == ["app \"\(app.path.lastPathComponent)\""] else { return nil }
        // Exclude conditional versions, arbitrary interpolation, installers,
        // hooks and unrelated commands. Homebrew checks the old/new link sets.
        var inTrash = false
        for line in lines.dropFirst().dropLast() {
            if inTrash {
                if line == "]" { inTrash = false; continue }
                guard line.wholeMatch(of: #/"~/[^"#\\]+",?/#) != nil else { return nil }
            } else if line == "zap trash: [" {
                inTrash = true
            } else if line.hasPrefix("binary ") {
                guard line.hasPrefix("binary \"#{appdir}/\(app.path.lastPathComponent)/Contents/"),
                      line.wholeMatch(of: #/binary "#\{appdir\}/[^"#\\]+"(?:, target: "[A-Za-z0-9_+.-]+")?/#) != nil else { return nil }
            } else if line.hasPrefix("url ") {
                let url = line.replacingOccurrences(of: "#{version}", with: target)
                guard url.wholeMatch(of: #/url "https://[^"#\\]+"/#) != nil else { return nil }
            } else {
                guard line.wholeMatch(of: #/(?:app|version|sha256|name|desc|homepage) "[^"#\\]+"/#) != nil
                    || line.wholeMatch(of: #/depends_on macos: :[a-z0-9_]+/#) != nil
                    || line == "auto_updates true" || line == "auto_updates false"
                    || line.wholeMatch(of: #/zap trash: \["~/[^"#\\]+"\]/#) != nil else { return nil }
            }
        }
        guard !inTrash else { return nil }
        return SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
}

/// The app version and build guard against an intervening install. Only the
/// explicitly confirmed Homebrew definition supplies the destination version.
struct CaskReceiptTicket: Codable, Sendable, Equatable {
    let app: AppInfo
    let brew: URL
    let name: String
    let tap: String
    let previous: String
    let receipt: Data
    let version: String
    let build: String?
    let target: String
    var packageFile: String?
    var tapRevision: String?
    var token: String { String(name.split(separator: "/").last ?? "") }
    var prefix: URL { brew.deletingLastPathComponent().deletingLastPathComponent() }
    var directory: URL { prefix.appendingPathComponent("Caskroom/" + token) }

    func confirmed() -> Self? {
        guard let fresh = AppScanner.getAppInfo(atPath: app.path) else { return nil }
        let installed = SourceDiscovery.identify(fresh)
        guard app.bundleIdentifier == installed.bundleIdentifier, app.teamIdentifier == installed.teamIdentifier,
              installed.appVersion == version, installed.appBuildNumber == build,
              installed.installationFileID != nil, Self.signedCopy(installed) else { return nil }
        return Self(app: installed, brew: brew, name: name, tap: tap, previous: previous,
                    receipt: receipt, version: version, build: build, target: target, packageFile: packageFile, tapRevision: tapRevision)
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
    enum Result: Equatable { case complete, pending, skipped, untrusted, failed(String) }
    private enum Invalid: Error { case layout }
    private static var fm: FileManager { .default }

    static func manualTicket(_ package: InstalledPackage, target: String, packageFile: String? = nil,
                             tapRevision: String? = nil) -> CaskReceiptTicket? {
        guard let app = package.app, let tap = package.tap, !package.isPinned,
              let token = package.receiptToken, CaskRecord.isBehind(package.version, app: app),
              package.isCustomTap ? tapRevision != nil && packageFile == nil : tap == "homebrew/cask" && tapRevision == nil
        else { return nil }
        let directory = package.brewExecutable.deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Caskroom/" + token)
        guard let receipt = try? Data(contentsOf: directory.appendingPathComponent(".metadata/INSTALL_RECEIPT.json"))
        else { return nil }
        let ticket = CaskReceiptTicket(app: app, brew: package.brewExecutable, name: package.name,
            tap: tap, previous: package.version, receipt: receipt, version: app.appVersion, build: app.appBuildNumber, target: target, packageFile: packageFile, tapRevision: tapRevision)
        guard (try? validate(directory, ticket: ticket, version: package.version)) == receipt else { return nil }
        return ticket
    }

    // Never trust a cached "ready" status as authority to write. Re-read
    // ownership, source, signature, layout and receipt, then lock.
    static func sync(_ expected: CaskRecord, app: AppInfo,
                     brew: URL? = HomebrewUpdateChecker.executable,
                     client: any HTTPClient = NetworkClient(),
                     apply: @Sendable (CaskReceiptTicket) async -> Result = review) async -> Result {
        guard expected.status == .ready, let target = expected.available, CaskRecord.advances(target, from: expected.installed),
              let brew else { return .skipped }
        let owners = CaskReceiptTicket.owners(of: app, brew: brew)
        guard owners.count == 1, let package = owners.first, package.brewExecutable == brew,
              package.name == expected.name, package.version == expected.installed,
              let ticket = manualTicket(package, target: target, packageFile: expected.packageFile, tapRevision: expected.tapRevision),
              ticket.confirmed() == ticket else { return .skipped }
        let fresh = await HomebrewUpdateChecker.check(package: package, client: client)
        guard fresh.caskRecord == expected, !Task.isCancelled else {
            return .failed(L10n.text("UpdateModel.4da17caa", "更新信息已变化，请重新检查。"))
        }
        return await apply(ticket)
    }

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

    private static let background = ".background.tiff"
    private static let weChatGuide = "操作指引.webloc"

    // Staged auxiliary files are never launched or followed as symlinks.
    private static func regularFile(_ url: URL, maxSize: Int) throws -> Bool {
        let attrs = try fm.attributesOfItem(atPath: url.path)
        return attrs[.type] as? FileAttributeType == .typeRegular && url.physicalPath == url.path &&
            (attrs[.referenceCount] as? NSNumber)?.intValue == 1 &&
            ((attrs[.size] as? NSNumber)?.intValue ?? Int.max) <= maxSize
    }

    private static func validate(_ root: URL, ticket t: CaskReceiptTicket, version: String) throws -> Data {
        let metadata = root.appendingPathComponent(".metadata")
        let stage = root.appendingPathComponent(version)
        let link = stage.appendingPathComponent(t.app.path.lastPathComponent)
        let names = try fm.contentsOfDirectory(atPath: root.path)
        guard Set(names) == [".metadata", version], root.physicalPath == root.path,
              stage.physicalPath == stage.path,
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
              let artifacts = dict["uninstall_artifacts"] as? [[String: Any]] else { throw Invalid.layout }
        let staged = Set(try fm.contentsOfDirectory(atPath: stage.path))
        if let pkg = t.packageFile {
            guard staged == [pkg],
                  artifacts.allSatisfy({ $0.count == 1 && Set($0.keys).isSubset(of: ["uninstall", "zap"]) }),
                  CaskRecord.packageMatches(pkg, artifacts: artifacts, app: t.app),
                  try regularFile(stage.appendingPathComponent(pkg), maxSize: 512 * 1024 * 1024)
            else { throw Invalid.layout }
            return data
        }
        guard staged.subtracting([background, weChatGuide]) == [link.lastPathComponent],
              try fm.destinationOfSymbolicLink(atPath: link.path) == t.app.path.path,
              artifacts.compactMap({ $0["app"] as? [String] }) == [[link.lastPathComponent]] else { throw Invalid.layout }
        if staged.contains(background) {
            guard try regularFile(stage.appendingPathComponent(background), maxSize: 8 * 1024 * 1024)
            else { throw Invalid.layout }
        }
        // WeChat's disk image leaves this specific help link next to the app.
        // Accept only the original destination, not arbitrary Internet shortcuts.
        if staged.contains(weChatGuide) {
            let guide = stage.appendingPathComponent(weChatGuide)
            guard t.tap == "homebrew/cask", t.name == "wechat", t.app.bundleIdentifier == AppScanner.weChatBundleID,
                  try regularFile(guide, maxSize: 4096),
                  let contents = try PropertyListSerialization.propertyList(from: Data(contentsOf: guide), format: nil) as? [String: String],
                  contents == ["URL": "https://mac.weixin.qq.com/?tips"] else { throw Invalid.layout }
        }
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
              t.app.appVersion == t.version, t.app.appBuildNumber == t.build,
              t.prefix.path == t.prefix.physicalPath else { return .skipped }
        guard CaskRecord.isBehind(t.previous, app: t.app),
              CaskRecord.advances(t.target, from: t.previous) else { return .skipped }
        guard identity() else { return .skipped }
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
                owners[0].version == version && !owners[0].isPinned &&
                (t.tapRevision == nil || owners[0].localCaskRevision(target: t.target) == t.tapRevision)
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
                        "tap": t.tap, "revision": t.tapRevision ?? "", "previous": t.previous, "version": t.target, "pkg": t.packageFile ?? ""]
            let input = String(decoding: try JSONEncoder().encode(args), as: UTF8.self)
            let result = try await CommandRunner.run(executable: t.brew, arguments: ["ruby", "-e", script, input],
                timeout: 45, environmentOverrides: ["HOMEBREW_DEVELOPER": "1"])
            let status = result.output.trimmingCharacters(in: .whitespacesAndNewlines)
            guard result.exitCode == 0 else {
                return .failed("Homebrew (\(result.exitCode)) " + String(result.error.prefix(400)))
            }
            if status == "UPPEAR:untrusted" { return .untrusted }
            if status == "UPPEAR:pending" { return .pending }
            guard status == "UPPEAR:prepared", identity(), matches(t.previous),
                  try validate(live, ticket: t, version: t.previous) == t.receipt else { return .skipped }
            let prepared = try validate(copy, ticket: t, version: t.target)
            let replacement = try metadata(copy)
            for auxiliary in t.packageFile.map({ [$0] }) ?? [background, weChatGuide] {
                let oldFile = live.appendingPathComponent(t.previous).appendingPathComponent(auxiliary)
                let newFile = copy.appendingPathComponent(t.target).appendingPathComponent(auxiliary)
                if fm.fileExists(atPath: oldFile.path) || fm.fileExists(atPath: newFile.path) {
                    guard fm.contentsEqual(atPath: oldFile.path, andPath: newFile.path) else { return .skipped }
                }
            }
            guard try metadata(live) == original, !Task.isCancelled else { return .skipped }
            // macOS swaps both directories or neither. No copy/delete fallback.
            guard renamex_np(live.path, copy.path, UInt32(RENAME_SWAP)) == 0 else { return .skipped }
            retainBackup = true
            if identity(), matches(t.target), (try? validate(live, ticket: t, version: t.target)) == prepared,
               (try? metadata(live)) == replacement, (try? metadata(copy)) == original {
                retainBackup = false
                return .complete
            }
            // Don't replace a third party's intervening change with stale data.
            if (try? metadata(live)) == replacement,
               renamex_np(live.path, copy.path, UInt32(RENAME_SWAP)) == 0,
               matches(t.previous), (try? metadata(live)) == original, (try? validate(live, ticket: t, version: t.previous)) == t.receipt {
                retainBackup = false
                return .failed(L10n.text("CaskReceiptSync.ae824a60", "回读异常，原记录已恢复。"))
            }
            return .failed(L10n.text("CaskReceiptSync.cf404689", "未能确认恢复结果，保留现场：%1$@", root.path))
        } catch { return .failed(error.localizedDescription) }
    }
}
