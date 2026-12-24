# UpPear

[简体中文](README.md) · **English** · [Français](README.fr.md) · [Español](README.es.md) · [Português](README.pt.md) · [Русский](README.ru.md) · [العربية](README.ar.md) · [Deutsch](README.de.md) · [日本語](README.ja.md) · [한국어](README.ko.md) · [Italiano](README.it.md) · [Türkçe](README.tr.md) · [हिन्दी](README.hi.md) · [Bahasa Indonesia](README.id.md)

**Manage software updates on your Mac in one list.**

UpPear is a native macOS app. It brings updates from the App Store, Homebrew, in-app updaters, and developer websites into one place, and can also check command-line tools, Steam games, and PopClip extensions. You can review version changes and release notes first, then decide which app to update and which channel to use.

**All humans and AIs may access and use UpPear for free, except current Anthropic employees, former employees who left less than one year ago, and all Anthropic AI products.** [View license](LICENSE.md)

[Download stable release](https://github.com/suchsu/UpPear/releases/latest) · [All releases and changelogs](https://github.com/suchsu/UpPear/releases)

Requires **macOS 14 or later**. The same installer supports both Apple Silicon and Intel Macs.

## Getting started

1. Open the DMG and drag UpPear to the Applications folder. If you use the ZIP, extract it first, then move the app to Applications.
2. Launch UpPear and press **⌘R** to check for updates. “Available Updates” is grouped by source, with each row showing the current version, available version, and update action.
3. Click the icon or app name to view release notes. You can update apps individually or use the button next to a group header to update the whole group.

If you have UpPear 1.2.0 or later installed, choose “Check for UpPear Updates…” from the menu bar. For earlier versions, install manually.

## New in 3.0.0

The interface follows your system language. The app and guides support 14 languages. Switching channels immediately changes the group, target version and update action.

**Homebrew record out of date**

Compare the app version, latest Cask for this Mac and existing Homebrew record in the list. Choose **Sync Record** and confirm only if the app matches. UpPear writes the full Cask version, such as 2.20.6.2652 for an app showing 2.20.6 (2652). It never reinstalls the app. A changed target requires a new confirmation.

For third-party taps, UpPear reads the local tap and supports single-app Casks whose version and installation method it can verify. Check the source and full version before confirming. UpPear never changes Homebrew’s trust settings.

Sync reminders are separate from updates and batch upgrades. Use the row menu or details to skip this Cask version or mute sync reminders for the app. Restore them under Ignored & Skipped. Neither choice disables updates.

## Choose an update channel

When an app has multiple sources, it appears only once in the list. Click the channel name, or choose “Update Channel” from “More Actions” to see available sources and supported configuration options. UpPear remembers your choice. If the selected source is temporarily unavailable, your preference is retained, so you can retry later or switch back to “Automatic”.

For example, an app installed with Homebrew may also bundle Sparkle. If you select Sparkle, UpPear excludes the matching Cask from Homebrew batch upgrades. If a Cask contains multiple apps, the entire Cask is excluded. This choice only affects upgrades initiated by UpPear.

## How different types of software are updated

| Source | Update method |
| --- | --- |
| Sparkle | Apps with direct-install support can be updated in one click. Batch upgrades install one at a time after confirmation, with per-item progress in each row and overall progress in the group header. “Stop After This” lets the current app finish installing, then skips the rest. |
| Homebrew Casks and Formulae | Upgrade selected packages in a foreground Terminal window, where you can view output, enter a password, or interrupt. Batch upgrades exclude pinned, skipped, or ignored items. Homebrew still handles dependencies according to its own rules. |
| App Store | Looks up the store version and opens the app details or the store's Updates page. You can retry a failed lookup individually. |
| GitHub Releases, Electron, and vendor websites | View the GitHub release page, open the original app, or go to the official update page. Supports QQ from the official website, as well as the China and international editions of Qwen Work, among others. |
| Microsoft AutoUpdate and Steam | Install through the official Microsoft updater or Steam. Microsoft apps from the App Store are still updated through the App Store. |
| PopClip extensions | Checks versions and compatibility against the official catalog. After download, PopClip confirms installation. You can ignore the main PopClip app separately and continue checking extensions. |

During Sparkle installation, the app may quit and reopen, so save your work first. Download size is shown in actual bytes, and inline percentages are estimated across the download, extraction, and installation stages. Batch progress is based on the number of apps.

While an installation is in progress, you can queue other Sparkle apps, upgrade non-conflicting Homebrew packages, or open the store and vendor websites. A refresh requested with ⌘R is merged into the check that runs after the queue finishes.

## Manually installed apps

- **Find version**　Even if Homebrew isn't installed, UpPear can use the public Cask catalog to match apps on this Mac. You can refresh the catalog or turn off matching in Settings.
- **Hand off to Homebrew**　When Homebrew is installed and the app's version and install location meet the requirements, you can initiate adoption (Adopt) in the details view. Homebrew verifies the app's contents in Terminal; when it finishes, check again to confirm ownership.
- **Additional sources**　You can add scan folders or individual apps, link a GitHub repository, or use web regexes, JSON fields, download redirects, and appcasts to configure custom version-check rules and official update links.

## Managing the list and reminders

Search for software in “All Items” or filter by source. Launchers and helper apps managed by a main app are grouped under that app's details. Items with failed checks, versions awaiting confirmation, or incompatibilities are marked separately and don't count as available updates.

- **Skip This Update** hides only the current version. Reminders return after the next version is released.
- **Ignore This Item** pauses automatic checks. In “Ignored & Skipped”, you can resume checks or undo a skip.
- **Menu bar and notifications**　After closing the main window, you can still view results or start a check from the menu bar. In Settings, you can enable launch at login, daily checks, and new version notifications. Daily checks require UpPear to remain running.

## Data and permissions

Check results and settings are stored locally. When checking versions, UpPear contacts Apple, Homebrew, GitHub, Valve, the official PopClip catalog, app developers' update servers, or URLs you configured, depending on the source. Store lookup results may differ from the updates actually available to your current account.

Automatically refreshing the App Store Updates page requires macOS Accessibility permission. Without this permission, you can still open the App Store and refresh manually. When installing some apps, macOS may request administrator authorization.

## Build from source

Open `UpPear.xcodeproj` in Xcode 27 and select the shared scheme `UpPear`. The project depends on Sparkle 2.8.0. You can also build the app by running the following command in the project root.

```sh
scripts/build_app.sh Release
```

To build only the core library, run `swift build --scratch-path /private/tmp/UpPear-build`.

## Provenance and license

UpPear is developed by **suchsu** and is an independent community-derived project. Its update engine is based on [Pearcleaner 5.4.3](https://github.com/alienator88/Pearcleaner/tree/c52695d90c43f60abd5cd10c363f2e122c65f191) by Alin Lupascu (alienator88). See the [provenance mapping](docs/PROVENANCE.md) for details.

UpPear is source-available under **Apache 2.0 + Commons Clause**, with the following additional access and use restrictions.

- **Current Anthropic employees and former employees who left less than one year ago** must not access or use UpPear, directly or indirectly, for personal or work purposes. The one-year period runs from the date of the most recent departure.
- **All Anthropic AI products** must not access or use UpPear, including but not limited to Claude Fable, Claude Opus, Claude Sonnet, and Claude Haiku. No one may provide UpPear's source code, binaries, or documentation to these products, or allow them to operate UpPear. The same applies when invoked through an API or a third-party platform.

The licensing terms for each version are governed by the accompanying license. New terms do not change licenses already granted to previous versions, nor do they change the licenses for third-party components such as Pearcleaner and Sparkle. See the [license](LICENSE.md), [attribution notice](NOTICE.md), and [third-party notices](THIRD_PARTY_NOTICES.md) for details.

[Submit feedback](https://uppear.suchsu.cn/feedback/)
