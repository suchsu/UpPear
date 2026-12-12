import Foundation
import Security

/// Only compare an already scanned, sourceless sibling to an actual embedded
/// copy. A matching team (or an absent team on an ad-hoc build) is insufficient.
struct ComponentOwnership: Sendable {
    let children: [String: [AppInfo]]
    let childIDs: Set<String>

    static func resolve(apps: [AppInfo], manual: [AppInfo]) -> Self {
        let groups = Dictionary(grouping: apps, by: \.bundleIdentifier)
        let siblings = Dictionary(grouping: manual, by: { $0.path.deletingLastPathComponent().standardizedFileURL.path })
        var owners: [String: [AppInfo]] = [:]

        for parent in apps where !parent.bundleIdentifier.isEmpty && !parent.wrapped {
            guard groups[parent.bundleIdentifier]?.count == 1,
                  let local = siblings[parent.path.deletingLastPathComponent().standardizedFileURL.path],
                  local.contains(where: { $0.id != parent.id }) else { continue }
            var validParent: Bool?
            for folder in ["Contents/Resources/Launchers", "Contents/Helpers", "Contents/Library/LoginItems"] {
                let directory = parent.path.appendingPathComponent(folder)
                guard let paths = try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil,
                    options: .skipsHiddenFiles) else { continue }
                for path in paths where path.pathExtension == "app" {
                    guard let child = local.first(where: { $0.path.lastPathComponent == path.lastPathComponent }),
                          child.id != parent.id, !child.bundleIdentifier.isEmpty, !child.wrapped,
                          groups[child.bundleIdentifier]?.count == 1,
                          child.teamIdentifier == parent.teamIdentifier,
                          path.resolvingSymlinksInPath().path == path.standardizedFileURL.path,
                          child.path.resolvingSymlinksInPath().path == child.id,
                          let embedded = AppScanner.getAppInfo(atPath: path),
                          embedded.bundleIdentifier == child.bundleIdentifier,
                          let hash = signature(of: child), signature(of: embedded) == hash else { continue }
                    if validParent == nil { validParent = signature(of: parent) != nil }
                    guard validParent == true else { continue }
                    owners[child.id, default: []].append(parent)
                }
            }
        }
        // Options+ installs its plug-in service as a separate PKG. Only link
        // the signed pair when the active Options+ depot actually manages it.
        if let service = manual.first(where: { $0.bundleIdentifier == "com.logi.pluginservice" }),
           groups[service.bundleIdentifier]?.count == 1,
           let parents = groups["com.logi.optionsplus"], parents.count == 1, let parent = parents.first,
           managesLogiService(parent: parent, service: service) {
            owners[service.id, default: []].append(parent)
        }
        var children: [String: [AppInfo]] = [:]
        // Reject chains and cycles rather than hiding an owner or its children.
        for child in manual where owners[child.id]?.count == 1 {
            guard let owner = owners[child.id]?.first, owners[owner.id] == nil else { continue }
            children[owner.id, default: []].append(child)
        }
        return Self(children: children, childIDs: Set(children.values.flatMap { $0.map(\.id) }))
    }

    private static func managesLogiService(parent: AppInfo, service: AppInfo) -> Bool {
        let root = URL(fileURLWithPath: "/Library/Application Support/Logi/LogiOptionsPlus")
        guard parent.id == "/Applications/logioptionsplus.app",
              service.id == "/Applications/Utilities/LogiPluginService.app",
              parent.teamIdentifier == "QED4VVPZWA", service.teamIdentifier == parent.teamIdentifier,
              parent.path.resolvingSymlinksInPath().path == parent.id,
              service.path.resolvingSymlinksInPath().path == service.id,
              let data = try? Data(contentsOf: root.appendingPathComponent("current.json")),
              let current = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              current["version"] as? String == parent.appVersion,
              let depots = current["depots"] as? [[String: Any]],
              depots.contains(where: { $0["name"] as? String == "logioptionsplus" && $0["state"] as? String == "PRESENT" }),
              let depot = depots.first(where: { $0["name"] as? String == "logi_plugin_service" }),
              depot["state"] as? String == "PRESENT", let folder = depot["localFolder"] as? String,
              folder.hasPrefix(root.path + "/depots/"), folder.hasSuffix("/logi_plugin_service"),
              URL(fileURLWithPath: folder).resolvingSymlinksInPath().path == folder,
              let manifest = try? Data(contentsOf: URL(fileURLWithPath: folder).appendingPathComponent("manifest.json")),
              hasServiceInstaller(manifest) else { return false }
        return signature(of: parent) != nil && signature(of: service) != nil
    }

    static func hasServiceInstaller(_ data: Data) -> Bool {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let installer = json["installer"] as? [String: Any],
              let steps = installer["launchables"] as? [[String: Any]] else { return false }
        return steps.contains { step in
            guard step["conditionalMask"] as? String == "ANY_INSTALL_UPDATE",
                  let command = step["command"] as? [String: Any] else { return false }
            return command["executable"] as? String == "/usr/sbin/installer" &&
                command["arguments"] as? [String] == ["-pkg", "{depot}/LogiPluginServiceInstaller.pkg", "-target", "/"]
        }
    }

    private static func signature(of app: AppInfo) -> Data? {
        var code: SecStaticCode?
        var info: CFDictionary?
        guard SecStaticCodeCreateWithPath(app.bundlePath as CFURL, [], &code) == errSecSuccess, let code,
              SecStaticCodeCheckValidity(code, SecCSFlags(rawValue: kSecCSCheckAllArchitectures), nil) == errSecSuccess,
              SecCodeCopySigningInformation(code, SecCSFlags(rawValue: kSecCSSigningInformation), &info) == errSecSuccess,
              let values = info as? [String: Any],
              values[kSecCodeInfoIdentifier as String] as? String == app.bundleIdentifier else { return nil }
        return values[kSecCodeInfoUnique as String] as? Data
    }
}
