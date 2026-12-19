# UpPear

**在一张清单里管理 Mac 上的软件更新。**

UpPear 是一款原生 macOS 应用。它把来自 App Store、Homebrew、应用内置更新器和开发者官网的更新汇总到一起，也能检查命令行工具、Steam 游戏和 PopClip 扩展。你可以先看版本变化和更新说明，再决定更新哪个应用、用哪个渠道。

**除 Anthropic 在职员工、离职未满一年的前员工及 Anthropic 的所有 AI 产品外，所有人类和 AI 均可免费访问和使用 UpPear。** [查看许可证](LICENSE.md)

[下载稳定版 UpPear 2.1.0（DMG）](https://github.com/suchsu/UpPear/releases/download/uppear-v2.1.0/UpPear-2.1.0-macOS-universal.dmg) · [下载 ZIP](https://github.com/suchsu/UpPear/releases/download/uppear-v2.1.0/UpPear-2.1.0-macOS-universal.zip) · [所有版本与更新日志](https://github.com/suchsu/UpPear/releases)

支持 **macOS 14 或更高版本**。同一个安装包兼容 Apple Silicon 和 Intel Mac。

## 开始使用

1. 打开 DMG，把 UpPear 拖到 Applications 文件夹。使用 ZIP 时，先解压再将应用移入「应用程序」。
2. 启动 UpPear，按 **⌘R** 检查更新。「可用更新」按来源分组，每行显示当前版本、可用版本和更新操作。
3. 点击图标或应用名查看更新说明。可以单独更新，也可以用分组标题旁的按钮批量处理。

已安装 UpPear 1.2.0 或更高版本的用户，可从菜单栏选择「检查 UpPear 更新…」。更早版本请手动安装。

## 2.1 新功能

- 在「设置 → 通用」中可以隐藏窗口底部的上次检查时间。检查进度和结果仍会显示。
- 打开「查看详情」即可看到构建号和安装路径，也能直接跳过更新、忽略项目或在 Finder 中定位。
- 在「设置 → Homebrew」查看安装状态。首次打开时，如未安装 Homebrew，可选择在终端交互安装，也可跳过或关闭提醒。安装完成后不会自动接管现有应用。

## 选择更新渠道

同一应用有多个来源时，清单里只显示一次。点击渠道名称或从「更多操作」进入「更新渠道」，即可查看可用来源和支持的配置选项。UpPear 会记住选择。指定的来源暂时不可用时，偏好仍会保留，你可以稍后重试或切回「自动选择」。

例如，用 Homebrew 安装的应用也可能自带 Sparkle。选用 Sparkle 后，UpPear 会把对应的 Cask 从 Homebrew 批量升级名单中排除。若一个 Cask 包含多个应用，整个 Cask 都会被排除。这项选择只影响 UpPear 发起的升级。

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

Sparkle 安装成功后，UpPear 会为部分由 Homebrew 管理的应用核对安装记录。只有签名、版本、安装位置、归属和关联命令都能确认时，才会通过 Homebrew 更新记录。此功能依赖 Homebrew 的内部接口，暂限于单个应用和直接指向应用内部的命令链接。若 Tap 暂未发布相同版本，UpPear 会在后续检查时重试核对。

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

UpPear 由 **suchsu** 开发，是独立的社区衍生项目。更新引擎基于 Alin Lupascu（alienator88）的 [Pearcleaner 5.4.3](https://github.com/alienator88/Pearcleaner/tree/c52695d90c43f60abd5cd10c363f2e122c65f191)。详见[来源映射](docs/PROVENANCE.md)。

UpPear 公开源码（source-available），采用 **Apache 2.0 + Commons Clause**，并附加以下访问和使用限制。

- **Anthropic 在职员工及离职未满一年的前员工**不得直接或间接访问或使用 UpPear，无论出于个人还是工作目的。一年期限从最近一次离职之日起算。
- **Anthropic 的所有 AI 产品**均不得访问或使用 UpPear，包括但不限于 Claude Fable、Claude Opus、Claude Sonnet 和 Claude Haiku。任何人均不得向这些产品提供 UpPear 的源码、二进制文件或文档，也不得让它们操作 UpPear。通过 API 或第三方平台调用时同样适用。

各版本的授权范围以随附的许可证为准。新条款不改变既往版本已授予的许可，也不改变 Pearcleaner、Sparkle 等第三方组件的许可。详见[许可证](LICENSE.md)、[署名声明](NOTICE.md)和[第三方声明](THIRD_PARTY_NOTICES.md)。
