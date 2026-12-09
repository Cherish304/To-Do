# To-Do

简体中文 · [English (US)](README.en-US.md)

把待办、笔记和临时文件放在 Mac 刘海里。鼠标移到刘海即可展开，也可以从菜单栏打开。To-Do 使用 SwiftUI 和 AppKit，数据保存在本机。

**macOS 26+ · MIT**

[下载 macOS 安装包](https://github.com/Cherish304/To-Do/releases/download/v0.3.1/To-Do-0.3.1-macOS-universal.dmg) · [产品介绍](docs/product.md)

<img src="docs/screenshots/tasks.png" alt="To-Do 展开的待办面板，展示主任务、子任务和折叠的已完成分区" width="560">

## 能做什么

| 功能 | 用法 |
| --- | --- |
| **待办** | 添加任务和一级子任务，记住每个主任务的展开状态。误点完成时可撤回。 |
| **完成日历** | 按本地日期查看完成记录。浅蓝到深蓝表示完成量，点击日期查看明细。 |
| **自动归档** | 默认完成满 14 天后移出看板。期限可修改，归档的任务仍可查看或重新打开。 |
| **笔记与暂存** | 在刘海中编辑 Markdown 笔记，或把文件拖进去暂存，再拖到需要的地方。 |
| **休息提醒** | 连续活动约 20 分钟后提醒远眺。根据系统输入空闲时长判断是否完成休息。 |
| **命令行** | Codex、Claude Code 或本地脚本可通过 `todo` 写入任务和子任务。 |

## 产品截图

### 完成日历

<img src="docs/screenshots/activity.png" alt="按日期着色的完成日历，右侧列出选中日期的任务" width="560">

### 休息看板

<img src="docs/screenshots/rest.png" alt="休息看板显示今日完成休息次数、提醒次数和当前状态" width="560">

### 设置

<img src="docs/screenshots/settings.png" alt="设置页的语言切换、归档期限和 GitHub 项目入口" width="560">

截图使用示例数据。

## 下载安装

从 [GitHub Releases](https://github.com/Cherish304/To-Do/releases/tag/v0.3.1) 下载 `.dmg`，打开后把 **To-Do** 拖到 **应用程序** 文件夹，再从那里启动。安装包包含 Apple Silicon 和 Intel 两种架构，要求 macOS 26 或更新版本。安装无需 Xcode 或 Swift 工具链。

该安装包使用临时签名，尚未经过 Apple 公证，首次打开时 macOS 可能提示无法验证开发者。[Apple 支持说明](https://support.apple.com/zh-cn/102445)

## 从源码运行

需要 macOS 26 或更新版本，以及 Swift 6.2 或更新版本。

```sh
git clone https://github.com/Cherish304/To-Do.git
cd To-Do
./Scripts/bundle.sh
open build/To-Do.app
```

脚本生成使用临时签名的本机 App。更新正在运行的版本时，先从菜单栏退出 To-Do，再构建并打开新版。运行项目测试使用 `swift test`。

有实体刘海时，收起状态贴合硬件刘海。没有刘海的屏幕会显示一条模拟刘海。菜单栏也可以打开面板、选择纯色、渐变或 Liquid Glass，并进入**设置**。

## 任务与命令行

点击主任务右侧的 **+** 添加子任务，点击进度计数展开或收起。首次默认折叠。误点完成后，可用标题旁的 **撤回** 恢复本次操作。也可以在「已完成」里重新打开任务。

完成记录可在**设置 → 完成日历**中查看。自动归档支持 7、14、30、60、90 天，也可以关闭。打开待办或设置时会补齐到期任务。

菜单栏的 **复制 Codex / Claude Code 提示词** 会带上当前安装包中 CLI 的路径。也可以直接使用：

```sh
build/To-Do.app/Contents/MacOS/todo add "准备周报"
build/To-Do.app/Contents/MacOS/todo list
build/To-Do.app/Contents/MacOS/todo add --parent '<主任务 UUID>' "收集进展"
```

命令返回 JSON 数组。用返回的 UUID 调用 `complete <UUID>` 或 `reopen <UUID>`。待办默认保存在 `~/Library/Application Support/To-Do/Tasks`。脚本可设置 `TO_DO_DATA_DIR` 使用独立数据目录。

## 本地数据

待办和笔记存于本机。休息提醒仅读取 macOS 提供的输入空闲时长，不读取输入内容。设置中的项目链接会在浏览器打开 GitHub。开发者头像来自 [Cherish304 的 GitHub 主页](https://github.com/Cherish304)，随 App 一同打包。

## 许可

To-Do 基于 [techuila/top-notch](https://github.com/techuila/top-notch) 开发。项目采用 [MIT License](LICENSE)，保留上游版权声明。
