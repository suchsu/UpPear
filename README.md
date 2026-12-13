# UpPear

UpPear — Keep your Mac apps up to date.

UpPear 是一款原生 macOS 更新管理器，可统一查看应用、软件包和 PopClip 扩展的更新。作者：**suchsu**。

**UpPear 2.0.0 开发版。** 支持 macOS 14 或更高版本，兼容 Apple Silicon 和 Intel Mac。

[下载已发布版本](https://github.com/suchsu/UpPear/releases/latest) · [查看 1.4.0 更新日志](releases/1.4.0/RELEASE_NOTES.md)

## 2.0 开发分支（尚未发布）

- 主窗口按更新来源分组。可在行内直接操作，点名称查看详情。全部项目在宽窗口中按列显示，窄窗口会自动合并版本信息。
- 在应用行或详情的「更新渠道」中选择已核实的来源，或按需配置 GitHub 和自定义规则。可恢复自动选择。指定的渠道失败或消失时保留偏好，等待用户处理。
- Sparkle 单项点击「更新」即可开始安装。请先保存工作，安装时应用可能退出并重新打开。批量升级仍需确认。
- Sparkle 在应用行内显示等待、安装进度和结果。下载量按实际字节显示，行内百分比按下载、解压和安装阶段估算。批量更新时，分组标题按应用等权显示总进度。点击「停止后续」会完成当前应用并跳过其余项目。更新结束后可在状态栏查看结果。
- Homebrew 批量升级按 Formula 和 Cask 分别指定目标。改选其他来源、已跳过、已忽略或已固定的项目不作为批量升级目标。一个 Cask 安装多个应用时，只要其中一个已选其他渠道，整包就从批量名单中排除。Homebrew 仍按自身规则处理依赖关系。

## 1.4.0 更新内容

- **应用归属识别**　由主程序管理的启动器和辅助程序会折叠到主程序详情中，不再重复出现在「手动检查」里。
- **手动安装的应用也能检查更新**　即使没有安装 Homebrew，UpPear 也能参考公开的 Cask 目录检查版本。匹配在本机完成。目录会定期刷新，也可在「设置 → 来源」中立即刷新或关闭匹配。关闭后会清除目录缓存。
- **交给 Homebrew 管理（Adopt）**　对于匹配成功、版本和安装位置符合要求的应用，可在详情中选择接管。Homebrew 会在终端中校验应用内容，完成后重新检查即可确认归属。
- **单项升级直接在终端执行**　点击「更新」即可在前台终端升级所选 Cask 或 Formula，无需复制命令或再次确认。可以随时查看进度、输入密码或按 Control-C 中止。

## 1.3.0 更新内容

- **自定义更新来源**：可在设置中登记「扫描位置」与「自定义来源规则」，用网页正则、JSON 字段、下载跳转或 appcast 取值判断版本，并指定官方更新入口。
- **按来源分组的批量升级**：「可用更新」按来源分组，App Store、Homebrew 和 Sparkle 分组提供批量操作。
  - Homebrew：在**前台可见的终端窗口**执行 `brew upgrade`，可以看到进度、可以中断、可以输入密码。
  - Sparkle：使用各应用的 Sparkle 更新源逐个安装，显示下载、解压和安装进度；正在运行的应用可能会退出并重新打开。
  - App Store：打开 App Store 的更新页面并尝试模拟下拉刷新（需要辅助功能权限）。
- **界面优化**：精简更新列表、应用详情和设置页面，常用操作更容易找到。

## 1.2.2 更新内容

- 改善 App Store 版本查询，修复查询失败被误判为兼容性待确认的问题。
- 支持单独重试失败的商店查询，保留当前选择和操作。

1.1.0 及更早版本需手动安装新版；1.2.0 及更高版本可通过 UpPear 自身更新功能获取。

## 支持的更新来源

- **App Store**：默认中国区，支持地区回退，打开对应的官方商店页面安装更新。
- **Homebrew Cask / Formula**：结合安装记录、本机应用版本和当前系统平台检查。单项升级会在终端中指定所选包，已固定的版本保持固定。
- **Sparkle**：通过应用的更新源检查兼容版本。2.0 开发分支支持单项直接安装，仅提供说明的更新仍由原应用处理。
- **Microsoft AutoUpdate**：使用本机官方更新器检查微软应用，沿用当前更新频道；App Store 版本继续通过商店更新。
- **Steam 游戏**：Steam 游戏现由 UpPear 检查更新，安装更新交给 Steam。
- **PopClip 扩展**：按唯一标识符匹配官方目录，检查扩展发布版本及兼容要求。下载后由 PopClip 确认安装；可单独忽略 PopClip 主程序，继续检查扩展。
- **厂商官网**支持检测 QQ 官网版、千问办公中国版（QwenWorkCN）及 QwenWork 国际版的更新，并打开各自的官方更新入口。
- **自定义来源**：由用户配置规则（身份匹配 + 版本探测方式 + 官方更新入口），覆盖上面没有列到的软件。

同一应用的多个更新来源会合并显示。检查失败、版本待确认和不兼容的项目会单独标明，不计入可用更新数量。

## 使用

1. 打开 DMG，将 UpPear 拖入 Applications；或解压 ZIP 后将应用移入 Applications。
2. 打开 UpPear，点击“检查更新”，在详情中查看版本和官方更新入口。
3. 选择“跳过此更新”可暂时隐藏当前版本，后续新版会恢复提醒；选择“忽略此项目”可停止自动检查，直到手动恢复。
4. 在“忽略与跳过”入口中，分别管理“已忽略”和“已跳过”的项目。

关闭主窗口后，可通过菜单栏查看结果和重新检查。每日检查需要 App 保持运行，通知和登录启动可在设置中开启。

## 构建

使用 Xcode 27 打开 `UpPear.xcodeproj`，选择共享 scheme `UpPear`。依赖固定为 Sparkle 2.8.0。

```sh
scripts/build_app.sh Release
```

核心库也可独立构建：

```sh
swift build --scratch-path /private/tmp/UpPear-build
```

## 检测与隐私

检查结果和设置保存在本机。版本查询会访问 Apple、Homebrew、PopClip 官方目录及对应应用的更新服务器；Steam 游戏检查直接查询 Valve 官方服务，Microsoft 检查使用本机 Microsoft AutoUpdate。

PopClip 官方目录数据通常缓存一小时；网络不可用时保留已有信息并显示数据时间，重新核实前关闭扩展下载入口。UpPear 不直接覆盖已安装的扩展，也不修改 PopClip 的配置、签名或授权。

自定义 Homebrew tap 的静态定义需要自行刷新；`latest`、`HEAD` 等无法可靠比较的版本会明确标明。商店元数据与账号实际可更新时间可能存在差异。

## 来源与许可

UpPear 基于 [Pearcleaner 5.4.3](https://github.com/alienator88/Pearcleaner/tree/c52695d90c43f60abd5cd10c363f2e122c65f191) 的更新功能开发，灵感和更新引擎来自 Alin Lupascu / alienator88 的 Pearcleaner。来源映射见 [PROVENANCE.md](docs/PROVENANCE.md)。

UpPear 免费、公开源码（source-available），保留 **Apache 2.0 + Commons Clause**。完整条款见 [LICENSE.md](LICENSE.md)，署名见 [NOTICE.md](NOTICE.md)，第三方声明见 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)。完整许可随应用分发。
