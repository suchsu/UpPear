# UpPear

[简体中文](docs/readme/README.zh-CN.md) · **English** · [Français](docs/readme/README.fr.md) · [Español](docs/readme/README.es.md) · [Português](docs/readme/README.pt.md) · [Русский](docs/readme/README.ru.md) · [العربية](docs/readme/README.ar.md) · [Deutsch](docs/readme/README.de.md) · [日本語](docs/readme/README.ja.md) · [한국어](docs/readme/README.ko.md) · [Italiano](docs/readme/README.it.md) · [Türkçe](docs/readme/README.tr.md) · [हिन्दी](docs/readme/README.hi.md) · [Bahasa Indonesia](docs/readme/README.id.md)

**Manage Mac app updates in one place.**

Check the Mac App Store, Homebrew, Sparkle and GitHub Releases. Choose how each app updates. If an app updates itself, you can sync a verified Homebrew record without reinstalling the app.

**[Download for Mac (DMG)](https://uppear.suchsu.cn/download)** · [Website](https://uppear.suchsu.cn/?lang=en) · [Release notes and ZIP](https://github.com/suchsu/UpPear/releases/latest)

macOS 14 or later · Apple Silicon and Intel · 14 languages · [License and eligibility](LICENSE.md)

![Available updates grouped by source with a separate Homebrew record reminder](docs/screens/initial.png)

*UpPear 3.0 screenshots use sample data. Versions shown are illustrative.*

**All humans and AIs may access and use UpPear for free, except current Anthropic employees, former employees who left less than one year ago, and all Anthropic AI products.** [View license](LICENSE.md)

## Getting started

1. Open the DMG and drag UpPear to the Applications folder. If you use the ZIP, extract it first, then move the app to Applications.
2. Launch UpPear and press **⌘R** to check for updates. “Available Updates” is grouped by source, with each row showing the current version, available version, and update action.
3. Click the icon or app name to view release notes. You can update apps individually or use the button next to a group header to update the whole group.

If you have UpPear 1.2.0 or later installed, choose “Check for UpPear Updates…” from the menu bar. For earlier versions, install manually.

![Confirm a batch of Sparkle updates](docs/screens/confirm.png)

## Which channel should I use if an app has two?

An app installed with Homebrew may also have its own updater. UpPear lists it once. Leave the choice on automatic or click the channel name to pick a source. UpPear remembers your choice even if the source is temporarily unavailable.

If you choose the app’s built-in Sparkle updater, UpPear skips the corresponding Cask during batch upgrades. If the Cask contains multiple apps, it skips the entire Cask. This leaves Homebrew commands you run yourself unaffected.

![After selecting Sparkle for Adguard, the app moves to the Sparkle group](docs/screens/selected.png)

## Why does an up-to-date app need a record sync?

When an app updates itself, Homebrew may still have the old version on file. UpPear lists these reminders separately and excludes them from the update count and batch upgrades.

Choose **Sync Record** to compare the installed app, the available Cask and the old record. Once you confirm the versions match, UpPear can sync the record without reinstalling the app. For third-party taps, it supports only single-app Casks whose version and installation method it can verify. Your Homebrew trust settings stay unchanged.

You can skip a single sync or mute reminders for the app from the row menu. You’ll still receive app updates. Restore sync reminders under Ignored & Skipped.

![Review Homebrew and installed versions before syncing](docs/screens/detail.png)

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
