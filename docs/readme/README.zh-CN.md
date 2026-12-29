# UpPear

**简体中文** · [English](../../README.md) · [Français](README.fr.md) · [Español](README.es.md) · [Português](README.pt.md) · [Русский](README.ru.md) · [العربية](README.ar.md) · [Deutsch](README.de.md) · [日本語](README.ja.md) · [한국어](README.ko.md) · [Italiano](README.it.md) · [Türkçe](README.tr.md) · [हिन्दी](README.hi.md) · [Bahasa Indonesia](README.id.md)

**在一张清单里管理 Mac 上的软件更新。**

UpPear 是一款原生 macOS 应用。它把来自 App Store、Homebrew、应用内置更新器和开发者官网的更新汇总到一起，也能检查命令行工具、Steam 游戏和 PopClip 扩展。你可以先看版本变化和更新说明，再决定更新哪个应用、用哪个渠道。

**除 Anthropic 在职员工、离职未满一年的前员工及 Anthropic 的所有 AI 产品外，所有人类和 AI 均可免费访问和使用 UpPear。** [查看许可证](../../LICENSE.md)

[下载稳定版](https://github.com/suchsu/UpPear/releases/latest) · [所有版本与更新日志](https://github.com/suchsu/UpPear/releases)

支持 **macOS 14 或更高版本**。同一个安装包兼容 Apple Silicon 和 Intel Mac。UpPear 3.0.0 支持 14 种语言，界面跟随系统语言。

## 开始使用

1. 打开 DMG，把 UpPear 拖到 Applications 文件夹。使用 ZIP 时，先解压再将应用移入「应用程序」。
2. 启动 UpPear，按 **⌘R** 检查更新。「可用更新」按来源分组，每行显示当前版本、可用版本和更新操作。
3. 点击图标或应用名查看更新说明。可以单独更新，也可以用分组标题旁的按钮批量处理。

已安装 UpPear 1.2.0 或更高版本的用户，可从菜单栏选择「检查 UpPear 更新…」。更早版本请手动安装。

## 同一个应用有两个更新渠道，选哪个？

用 Homebrew 安装的应用，有时也自带更新器。UpPear 只列出一次。你可以让它自动选择，也可以点击渠道名称，指定以后从哪里更新。指定的渠道暂时不可用时，UpPear 会保留你的选择。

例如，选了应用自带的 Sparkle，UpPear 就会在 Homebrew 批量升级时跳过对应的软件包。如果这个软件包包含多个应用，整个包都会跳过。你在终端里自行运行 Homebrew 不受影响。

## 应用已经是最新版，为什么还提示同步？

应用自行更新后，Homebrew 可能还记着旧版本。UpPear 会把这类项目单独列在「Homebrew 记录待同步」里，不计入更新数，也不会加入批量升级。

点击「同步记录…」，对照应用版本、Homebrew 可用版本和旧安装记录。确认应用与可用版本匹配后，就能只同步记录，无需重装。对于第三方软件源，UpPear 只支持能核实版本和安装方式的单应用 Cask，不会更改 Homebrew 的信任设置。

你也可以在「更多操作」里跳过这一次同步，或忽略这个应用的同步提醒。两种选择都不影响后续更新。要重新开启提醒，请前往「忽略与跳过」里的「同步提醒」。

## 各类软件如何更新

| 来源 | 更新方式 |
| --- | --- |
| Sparkle | 支持直接安装的应用可一键更新。批量升级经确认后逐个安装，行内显示单项进度，组标题显示总进度。「停止后续」会让当前应用完成安装，再跳过剩余项目。 |
| Homebrew Cask 和 Formula | 在前台终端升级指定软件包，可查看输出、输入密码或中断。批量升级会排除已固定、跳过或忽略的项目。Homebrew 仍按其规则处理依赖。 |
| App Store | 查询商店版本，打开应用详情或商店更新页。查询失败可单独重试。 |
| GitHub Releases、Electron 和厂商官网 | 查看 GitHub 发布页、打开原应用或前往官方更新入口。支持 QQ 官网版、千问办公中国版和国际版等。 |
| Microsoft AutoUpdate 和 Steam | 通过微软官方更新器或 Steam 完成安装。来自 App Store 的微软应用仍由商店更新。 |
| PopClip 扩展 | 对照官方目录检查版本和兼容性。下载后由 PopClip 确认安装。可单独忽略 PopClip 主程序，继续检查扩展。 |

Sparkle 安装过程中，应用可能会退出并重新打开，请先保存工作。下载量按实际字节显示，行内百分比按下载、解压和安装阶段估算。批量进度按应用数量计算。

安装期间，可以让其他 Sparkle 应用排队，也可以升级无冲突的 Homebrew 软件包或打开商店和官网。按 ⌘R 请求的刷新会合并到队列结束后的检查中。

## 手动安装的应用

- **查找版本**　即使没有安装 Homebrew，也能用公开的 Cask 目录在本机匹配应用。可以在「设置」中刷新目录或关闭匹配。
- **交给 Homebrew 管理**　安装了 Homebrew 且应用的版本和安装位置符合要求时，可在详情中发起接管（Adopt）。Homebrew 会在终端校验应用内容，完成后重新检查即可确认归属。
- **补充来源**　可添加扫描目录或单个应用，关联 GitHub 仓库，或用网页正则表达式、JSON 字段、下载跳转和 appcast 配置自定义版本检查规则及官方更新入口。

## 管理清单与提醒

在「全部项目」搜索软件，或按来源筛选。主程序管理的启动器和辅助程序会归入主程序详情。检查失败、版本待确认和不兼容的项目会单独标明，不计入可用更新。

- **跳过此更新**只隐藏当前版本。下个版本发布后会恢复提醒。
- **忽略此项目**会暂停自动检查。在「忽略与跳过」中可以恢复检查或撤销跳过。
- **菜单栏与通知**　关闭主窗口后，仍可从菜单栏查看结果或发起检查。设置中可开启登录启动、每日检查和新版本通知。每日检查需要 UpPear 保持运行。

## 数据与权限

检查结果和设置保存在本机。检查版本时，UpPear 会按来源访问 Apple、Homebrew、GitHub、Valve、PopClip 官方目录、应用开发者的更新服务器或你配置的网址。商店查询结果可能与当前账号实际可用的更新不同。

自动刷新 App Store 更新页需要 macOS 辅助功能权限。未授权时仍可打开商店手动刷新。安装部分应用时，macOS 可能会请求管理员授权。

## 从源码构建

使用 Xcode 27 打开 `UpPear.xcodeproj`，选择共享方案 `UpPear`。项目依赖 Sparkle 2.8.0。也可在项目根目录运行以下命令构建应用。

```sh
scripts/build_app.sh Release
```

仅构建核心库可运行 `swift build --scratch-path /private/tmp/UpPear-build`。

## 来源与许可

UpPear 由 **suchsu** 开发，是独立的社区衍生项目。更新引擎基于 Alin Lupascu（alienator88）的 [Pearcleaner 5.4.3](https://github.com/alienator88/Pearcleaner/tree/c52695d90c43f60abd5cd10c363f2e122c65f191)。详见[来源映射](../PROVENANCE.md)。

UpPear 公开源码（source-available），采用 **Apache 2.0 + Commons Clause**，并附加以下访问和使用限制。

- **Anthropic 在职员工及离职未满一年的前员工**不得直接或间接访问或使用 UpPear，无论出于个人还是工作目的。一年期限从最近一次离职之日起算。
- **Anthropic 的所有 AI 产品**均不得访问或使用 UpPear，包括但不限于 Claude Fable、Claude Opus、Claude Sonnet 和 Claude Haiku。任何人均不得向这些产品提供 UpPear 的源码、二进制文件或文档，也不得让它们操作 UpPear。通过 API 或第三方平台调用时同样适用。

各版本的授权范围以随附的许可证为准。新条款不改变既往版本已授予的许可，也不改变 Pearcleaner、Sparkle 等第三方组件的许可。详见[许可证](../../LICENSE.md)、[署名声明](../../NOTICE.md)和[第三方声明](../../THIRD_PARTY_NOTICES.md)。

[提交反馈](https://uppear.suchsu.cn/feedback/)
