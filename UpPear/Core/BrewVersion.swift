// Modified for UpPear on 2026-10-13. Derived from Pearcleaner 5.4.3,
// commit c52695d90c43f60abd5cd10c363f2e122c65f191 by Alin Lupascu / alienator88.
// See LICENSE.md and docs/PROVENANCE.md for license and modification details.
// Extracted from Pearcleaner/Logic/Brew/HomebrewController.swift.
import Foundation

/// Cask metadata is not an ordering key. Keep the original strings on the
/// record and parse only unambiguous release stages, before build sanitizing.
struct CaskVersion: Comparable, Sendable {
    let base: Version
    private let stage: Int
    private let serial: Int
    var isPrerelease: Bool { stage < 3 }

    init(_ raw: String) {
        let prefix = raw.prefix { $0.isLetter || $0.isNumber || $0 == "." }
        let number = prefix.reversed().drop(while: { $0 == "." }).reversed()
        base = Version(versionNumber: String(number), buildNumber: nil)
        let suffix = raw.dropFirst(prefix.count).lowercased()
        if let match = suffix.firstMatch(of: /^-(alpha|beta|rc)(?:\.?([0-9]+))?(?=$|[,+_-])/) {
            stage = match.1 == "alpha" ? 0 : match.1 == "beta" ? 1 : 2
            serial = match.2.flatMap { Int($0) } ?? 0
        } else {
            stage = 3
            serial = 0
        }
    }

    static func < (lhs: Self, rhs: Self) -> Bool {
        if lhs.base.isEmpty || rhs.base.isEmpty { return lhs.base.isEmpty && !rhs.base.isEmpty }
        if lhs.base != rhs.base { return lhs.base < rhs.base }
        return (lhs.stage, lhs.serial) < (rhs.stage, rhs.serial)
    }

    static func == (lhs: Self, rhs: Self) -> Bool {
        if lhs.base.isEmpty || rhs.base.isEmpty { return lhs.base.isEmpty && rhs.base.isEmpty }
        return lhs.base == rhs.base && lhs.stage == rhs.stage && lhs.serial == rhs.serial
    }
}

/// Homebrew-style package version combining version + revision
/// Mimics Homebrew's PkgVersion class for accurate formula outdated detection
/// Examples: "12.2.0_1" → (version: "12.2.0", revision: 1), "12.2.0" → (version: "12.2.0", revision: 0)
struct PkgVersion: Sendable, Comparable {
    let version: String   // Base version: "12.2.0"
    let revision: Int     // Revision: 1 (or 0 if none)

    /// Parse version string with optional revision suffix
    /// Examples: "12.2.0_1" → ("12.2.0", 1), "12.2.0" → ("12.2.0", 0)
    init(_ versionString: String) {
        // Regex pattern matches Homebrew's REGEX but with Swift-compatible anchors
        // Group 1: version (non-greedy), Group 2: optional revision after underscore
        // Use ^ and $ instead of Ruby's \A and \z
        let regex = /^(.+?)(?:_(\d+))?$/
        if let match = versionString.firstMatch(of: regex) {
            self.version = String(match.1)
            self.revision = match.2.map { Int($0) ?? 0 } ?? 0
        } else {
            // Fallback: treat entire string as version with revision 0
            self.version = versionString
            self.revision = 0
        }
    }

    /// Initialize with explicit version and revision
    init(version: String, revision: Int) {
        self.version = version
        self.revision = revision
    }

    /// Compare exactly like Homebrew: version first, then revision
    /// Ruby implementation:
    ///   version_comparison = (version <=> other.version)
    ///   return if version_comparison.nil?
    ///   version_comparison.nonzero? || revision <=> other.revision
    static func < (lhs: PkgVersion, rhs: PkgVersion) -> Bool {
        // Use existing Version struct for semantic comparison
        let lhsVer = Version(versionNumber: lhs.version, buildNumber: nil)
        let rhsVer = Version(versionNumber: rhs.version, buildNumber: nil)

        // If versions differ, use version comparison
        if lhsVer != rhsVer {
            return lhsVer < rhsVer
        }

        // Versions equal, compare revisions
        return lhs.revision < rhs.revision
    }

    static func == (lhs: PkgVersion, rhs: PkgVersion) -> Bool {
        let lhsVer = Version(versionNumber: lhs.version, buildNumber: nil)
        let rhsVer = Version(versionNumber: rhs.version, buildNumber: nil)
        return lhsVer == rhsVer && lhs.revision == rhs.revision
    }
}

