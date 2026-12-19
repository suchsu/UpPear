# UpPear 2.1.0

- 通过 Sparkle 更新应用时，仍可升级其他 Homebrew 软件包、打开商店、Steam 或官网。其他 Sparkle 应用可以排队，按 ⌘R 会在队列结束后刷新一次。
- 详情页直接显示构建号、安装路径和可用操作。路径可以选取和复制。
- 可以在「设置 → 通用」隐藏窗口底部的上次检查时间。
- 修复 Homebrew 预发布版本漏检，包括候选版之间的升级和从候选版升级至正式版。
- 首次打开时可选择在终端安装 Homebrew，也可关闭提醒，稍后从「设置 → Homebrew」安装。
- 对于符合条件的单应用 Cask，Sparkle 更新成功后，UpPear 可通过 Homebrew 同步安装记录，减少重复提醒。若版本、归属、安装结构或 Homebrew 接口无法确认，将保留原记录。

支持 macOS 14 或更高版本，兼容 Apple Silicon 和 Intel Mac。Homebrew 安装引导需要 macOS 15 或更高版本。
