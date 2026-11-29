# PoB CN

PoB CN 是 **Path of Building Community 的简体中文版**，适用于 Windows 上的《流放之路 1》（Path of Exile 1，PoE 1）。可以用它规划 BD、模拟天赋加点和装备搭配、计算 DPS 与生存能力，也可以通过 MCP 让 AI Agent 对比、移植和试算玩家分享的构筑。

PoB CN is a Simplified Chinese Path of Building fork for Path of Exile 1, with Chinese item import and MCP build planning.

**[Windows 安装包（GitHub Releases）](https://github.com/bigdogaaa/PoB_CN/releases/latest)** · **[夸克网盘高速下载](https://pan.quark.cn/s/31b41c201314)** · **[MCP 接入指南](docs/mcp-agent.md)**

[![扫码打开夸克下载目录](docs/quark-download.png)](https://pan.quark.cn/s/31b41c201314)

## 与原版的区别

| | 原版 PoB 提供的基础 | PoB CN 增加的功能 |
|---|---|---|
| 构筑与伤害计算 | 技能、天赋、装备、战斗配置和伤害计算 | 复用同一套 PoB 计算引擎，支持通过 MCP 批量试算 |
| 界面与查询 | 装备制作、天赋树和词缀浏览器 | 简体中文菜单、下拉选项和悬浮提示。支持中文查询和粘贴国服装备原文 |
| 玩家构筑对比 | 在 PoB 中导入、编辑和比较构筑 | Agent 可以导入玩家公开的 PoB，找出装备、天赋和连法差异，再把指定部件移植到底稿上复算 |
| 构筑管理 | 沿用 PoB 的导入、导出和存档方式 | Agent 可以保存会话快照、试算多个方案，并应用、回退或导出选中的方案 |

## 安装和使用

1. 下载并运行 `PoB_CN-*-Setup.exe`。可用同目录的 `.sha256` 文件核对安装包。
2. 从 Windows 开始菜单打开 **PoB CN**。在装备制作和配置页的词缀浏览器可搜「最大生命」或 `maximum Life`。在装备页可粘贴完整的国服简体中文或英文装备文本。遇到无法可靠识别的词条，PoB CN 会提示原文。
3. 升级时先关闭 PoB CN，再运行新版安装包。迁移前请备份自己的构筑。需要切回英文时，将安装目录下 `src/Plugins/Installed.lua` 的 `language` 设为 `false`，然后重启 PoB。

## 让 AI Agent 使用 PoB

使用含 BuildPlanner 的 PoB CN、Python 3.10+ 和支持本地 **stdio** 的 MCP 客户端。把下面的命令注册到客户端，路径换成实际安装位置。已有版本可以先用同一脚本执行 `--version` 检查插件。

```powershell
python -B "C:/Apps/PoB_CN/src/Plugins/McpServer.py" --profile planning
```

注册后，可以直接对 Agent 说：

> 用 PoB CN 分析我提供的两条 PoB 分享链接。第一条作为底稿，第二条作为参考。先算底稿的总 DPS、击中和持续伤害、生命及有效生命池；找出参考构筑里值得借鉴的装备和连法。把候选移植到底稿，在相同首领和战斗条件下报告变化。保留原构筑，给出候选方案 ID。

客户端通过 `tools/list` 获取工具和参数，服务器会在初始化时返回 Agent 操作指引。首次调用需要 PoB 的工具时，会启动独立的本地 PoB 会话。需要留存结果时，导出选中快照的 PoB XML。 [通用客户端配置、Codex 示例和 Agent 工作流](docs/mcp-agent.md)

## 问题反馈与许可

简体中文显示、查询、MCP 和安装问题请在 PoB CN 仓库反馈。 [问题反馈](https://github.com/bigdogaaa/PoB_CN/issues) · [反馈说明](CONTRIBUTING.md)

上游项目为 Path of Building Community。PoB CN 保留上游和随附组件的版权及许可声明。 [原版项目](https://github.com/PathOfBuildingCommunity/PathOfBuilding) · [项目许可](LICENSE.md) · [词汇许可](src/Plugins/Chinese/Data/LICENSE-terms.txt) · [字体许可](src/Plugins/Chinese/Fonts/OFL.txt)
