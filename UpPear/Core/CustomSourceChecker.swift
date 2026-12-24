// Added for UpPear 1.3: executes one user-defined rule.
//
// Every branch here is app-agnostic. The only inputs are an `AppInfo` (already
// discovered on disk) and a `CustomSourceRule` (user data). Network access is
// bounded, synchronous parsing is kept off the main actor, and every failure is
// reported as a record state instead of being silently swallowed.
import Foundation

enum CustomProbeResult: Sendable {
    case version(String, matched: String?)
    /// Rule deliberately does not check versions; only an entry point exists.
    case entryPointOnly
}

enum CustomSourceChecker {
    static let defaultPattern = #"([0-9]+(?:\.[0-9]+){1,3})"#
    static let maximumBodyBytes = 2_000_000

    static func check(app: AppInfo, rule: CustomSourceRule,
                      client: any HTTPClient = NetworkClient()) async -> UpdateRecord {
        var record = UpdateRecord(app: app, source: .custom, state: .unverified,
            detail: rule.probe.kind == .none ? L10n.text("CustomSourceChecker.db93ccac", "此规则只登记更新入口，不检查版本。") : L10n.text("CustomSourceChecker.f7aefb42", "尚未获得可比较的版本。"))
        record.custom = CustomSourceInfo(ruleID: rule.id, ruleName: rule.displayName,
            probeKind: rule.probe.kind,
            entryURL: URL(string: rule.entryURL.trimmingCharacters(in: .whitespacesAndNewlines)))
        guard rule.probe.kind != .none else { return record }

        do {
            guard case .version(let value, let matched) = try await probe(kind: rule.probe.kind, probe: rule.probe, app: app, client: client) else {
                return record
            }
            record.custom?.matchedText = matched
            record.availableVersion = value
            let installed = app.appVersion.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !installed.isEmpty else {
                record.state = .unverified
                record.detail = L10n.text("CustomSourceChecker.17fff7ac", "应用没有可读的本地版本号，只能提供更新入口。")
                return record
            }
            let current = Version(versionNumber: installed, buildNumber: nil)
            let available = Version(versionNumber: value, buildNumber: nil)
            guard !current.isEmpty, !available.isEmpty else {
                record.state = .unverified
                record.detail = L10n.text("CustomSourceChecker.e66f60f8", "本地版本（%1$@）与来源版本（%2$@）无法比较。", installed, value)
                return record
            }
            if available > current {
                record.state = .updateAvailable
                record.detail = L10n.text("CustomSourceChecker.52c1d5b1", "由自定义规则「%1$@」检查到新版本，请在官方入口完成安装。", rule.displayName)
            } else {
                record.state = .current
                record.detail = L10n.text("CustomSourceChecker.0a494d1c", "自定义规则未发现更高的官方版本。")
            }
            return record
        } catch {
            record.state = .failed
            record.detail = L10n.text("CustomSourceChecker.9dc80b78", "自定义规则检查失败：%1$@", error.localizedDescription)
            return record
        }
    }

    static func probeText(kind: CustomProbeKind, urlString: String, userAgent: String,
                          client: any HTTPClient = NetworkClient()) async throws -> (String, URL) {
        guard let url = URL(string: urlString.trimmingCharacters(in: .whitespacesAndNewlines)),
              ["http", "https"].contains(url.scheme?.lowercased() ?? ""), url.host != nil else {
            throw CustomSourceError.invalidURL
        }
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalAndRemoteCacheData, timeoutInterval: 15)
        request.setValue(userAgent.isEmpty ? defaultUserAgent : userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("text/html,application/xml,application/json;q=0.9,*/*;q=0.8", forHTTPHeaderField: "Accept")
        let data = try await client.fetch(request)
        guard data.count <= maximumBodyBytes else { throw CheckError.invalidResponse }
        guard let text = decode(data) else { throw CheckError.noMetadata }
        return (text, url)
    }

    static func probe(kind: CustomProbeKind, probe configuration: CustomVersionProbe,
                      app: AppInfo, client: any HTTPClient) async throws -> CustomProbeResult {
        switch kind {
        case .none:
            return .entryPointOnly
        case .webpage:
            let (text, _) = try await probeText(kind: kind, urlString: configuration.url,
                                                userAgent: configuration.userAgent, client: client)
            let pattern = configuration.pattern.isEmpty ? defaultPattern : configuration.pattern
            guard let (value, matched) = extract(text, pattern: pattern) else { throw CheckError.noMetadata }
            return .version(value, matched: matched)
        case .json:
            let (text, _) = try await probeText(kind: kind, urlString: configuration.url,
                                                userAgent: configuration.userAgent, client: client)
            guard let data = text.data(using: .utf8),
                  let json = try? JSONSerialization.jsonObject(with: data) else { throw CheckError.invalidResponse }
            guard let raw = value(at: configuration.keyPath, in: json) else { throw CheckError.noMetadata }
            return .version(normalize(raw), matched: raw)
        case .redirect:
            let final = try await finalRedirectURL(configuration.url, userAgent: configuration.userAgent)
            let subject = decompressedPercentEncoding(final.absoluteString)
            let pattern = configuration.pattern.isEmpty ? defaultPattern : configuration.pattern
            guard let (value, matched) = extract(subject, pattern: pattern) else {
                throw CustomSourceError.invalidPattern
            }
            return .version(value, matched: matched)
        case .appcast:
            let (text, _) = try await probeText(kind: kind, urlString: configuration.url,
                                                userAgent: configuration.userAgent, client: client)
            guard let value = AppcastProbe.highestVersion(in: text) else { throw CheckError.noMetadata }
            return .version(value, matched: value)
        }
    }

    static var defaultUserAgent: String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
        return "UpPear/\(version.isEmpty ? "1.3" : version)"
    }

    // MARK: - Extraction

    static func extract(_ text: String, pattern: String) -> (String, String)? {
        // A hostile page cannot afford unlimited backtracking; 1 MB is well
        // above the useful part of any download page.
        let subject = text.count > 1_000_000 ? String(text.prefix(1_000_000)) : text
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return nil }
        guard let match = regex.firstMatch(in: subject, range: NSRange(subject.startIndex..., in: subject)) else { return nil }
        let range = match.numberOfRanges > 1 ? match.range(at: 1) : match.range(at: 0)
        guard let captured = Range(range, in: subject) else { return nil }
        let raw = String(subject[captured])
        let normalized = normalize(raw)
        guard !normalized.isEmpty else { return nil }
        return (normalized, raw)
    }

    static func normalize(_ raw: String) -> String {
        var value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        for marker in [L10n.text("GitHubSourceSheet.5f76b2bf", "版本"), "version", "Version", "VERSION"] where value.hasPrefix(marker) {
            value.removeFirst(marker.count)
        }
        value = value.trimmingCharacters(in: CharacterSet(charactersIn: " \t\r\n:：vV="))
        guard value.range(of: #"^[0-9]"#, options: .regularExpression) != nil else { return "" }
        return value
    }

    static func value(at path: String, in json: Any) -> String? {
        let components = path.split(separator: ".").map(String.init).filter { !$0.isEmpty }
        guard !components.isEmpty else { return nil }
        var current: Any = json
        for component in components {
            if let dictionary = current as? [String: Any] {
                guard let next = dictionary[component] else { return nil }
                current = next
            } else if let array = current as? [Any], let index = Int(component), array.indices.contains(index) {
                current = array[index]
            } else { return nil }
        }
        switch current {
        case let string as String: return string
        case let number as NSNumber: return number.stringValue
        default: return nil
        }
    }

    static func decode(_ data: Data) -> String? {
        if let text = String(data: data, encoding: .utf8) { return text }
        // Chinese vendor pages still ship GB18030 regularly.
        let encoding = CFStringConvertEncodingToNSStringEncoding(CFStringEncoding(CFStringEncodings.GB_18030_2000.rawValue))
        if let text = String(data: data, encoding: String.Encoding(rawValue: encoding)) { return text }
        return String(data: data, encoding: .isoLatin1)
    }

    static func decompressedPercentEncoding(_ string: String) -> String {
        string.removingPercentEncoding ?? string
    }

    static func finalRedirectURL(_ urlString: String, userAgent: String) async throws -> URL {
        guard let url = URL(string: urlString.trimmingCharacters(in: .whitespacesAndNewlines)),
              ["http", "https"].contains(url.scheme?.lowercased() ?? ""), url.host != nil else {
            throw CustomSourceError.invalidURL
        }
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalAndRemoteCacheData, timeoutInterval: 15)
        // HEAD keeps the probe from downloading an installer archive.
        request.httpMethod = "HEAD"
        request.setValue(userAgent.isEmpty ? defaultUserAgent : userAgent, forHTTPHeaderField: "User-Agent")
        let (_, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw CheckError.invalidResponse }
        guard (200..<400).contains(http.statusCode) else { throw CheckError.httpStatus(http.statusCode) }
        return http.url ?? url
    }
}

/// Minimal appcast reader used only by the `.appcast` probe. Mirrors the fields
/// Sparkle itself compares; never trusts an enclosure it cannot identify.
enum AppcastProbe {
    static func highestVersion(in text: String) -> String? {
        guard let data = text.data(using: .utf8) else { return nil }
        let parser = XMLParser(data: data)
        let delegate = Delegate()
        parser.delegate = delegate
        guard parser.parse() else { return nil }
        let os = ProcessInfo.processInfo.operatingSystemVersion
        let currentOS = Version(versionNumber: "\(os.majorVersion).\(os.minorVersion).\(os.patchVersion)", buildNumber: nil)
        let candidates = delegate.items.compactMap { item -> (Version, String)? in
            if let channel = item.channel, !channel.isEmpty, channel.lowercased() != "release" { return nil }
            if let minimum = item.minimumSystemVersion, currentOS < Version(versionNumber: minimum, buildNumber: nil) { return nil }
            guard let display = item.displayVersion, !display.isEmpty else { return nil }
            return (Version(versionNumber: display, buildNumber: item.buildVersion), display)
        }
        return candidates.max { $0.0 < $1.0 }?.1
    }

    private struct Item {
        var displayVersion: String?
        var buildVersion: String?
        var minimumSystemVersion: String?
        var channel: String?
    }

    private final class Delegate: NSObject, XMLParserDelegate {
        var items: [Item] = []
        private var current: Item?
        private var buffer = ""

        func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?,
                    qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]) {
            let name = elementName.lowercased()
            if name == "item" { current = Item() }
            buffer = ""
        }

        func parser(_ parser: XMLParser, foundCharacters string: String) { buffer += string }

        func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?,
                    qualifiedName qName: String?) {
            let name = elementName.lowercased()
            let value = buffer.trimmingCharacters(in: .whitespacesAndNewlines)
            switch name {
            case "item":
                if let item = current { items.append(item) }
                current = nil
            case "sparkle:shortversionstring", "shortversionstring":
                if !value.isEmpty { current?.displayVersion = value }
            case "sparkle:version", "version":
                if !value.isEmpty { current?.buildVersion = value }
            case "sparkle:minimumsystemversion", "minimumsystemversion":
                if !value.isEmpty { current?.minimumSystemVersion = value }
            case "sparkle:channel", "channel":
                if !value.isEmpty { current?.channel = value }
            default: break
            }
            buffer = ""
        }
    }
}
