# PoB CN

PoB CN 是《流放之路》一代的 Windows 简体中文构筑工具，基于 Path of Building Community。可以用它规划天赋和装备、比较伤害与防御，以及在装备制作和配置页用中文搜索词缀。

## 下载与安装

**[夸克网盘高速下载](https://pan.quark.cn/s/31b41c201314)**，永久有效，无需提取码。也可以从 [GitHub Releases](https://github.com/bigdogaaa/PoB_CN/releases) 下载。

[![扫码打开夸克下载目录](docs/quark-download.png)](https://pan.quark.cn/s/31b41c201314)

1. 下载并运行 `PoB_CN-*-Setup.exe`。同目录的 `.sha256` 文件可用来核对安装包。
2. 安装完成后，从 Windows 开始菜单打开 **PoB CN**。中文界面和词缀查询开箱可用。
3. 升级时可在原安装目录安装新版。迁移到其他目录时，先备份原目录中的 `src/Builds`。

## 使用

- 在制作装备和配置页的词缀浏览器里，可以输入「最大生命」或 `maximum Life` 查询。
- 从游戏粘贴整件装备时，请使用英文原文。构筑可继续用 PoB 原有格式导入和导出。
- 如需切换英文，把安装目录下的 `src/Plugins/Installed.lua` 中的 `language` 设为 `false`，重启 PoB。

## 维护与许可

本仓库维护简体中文界面、中文查询和 Windows 安装包。汉化问题请提交到 [PoB CN Issues](https://github.com/bigdogaaa/PoB_CN/issues)。提交问题前可先看 [反馈说明](CONTRIBUTING.md)。

感谢 Path of Building Community 项目及其贡献者。原程序及第三方组件的声明见 [上游项目](https://github.com/PathOfBuildingCommunity/PathOfBuilding) 和 [LICENSE.md](LICENSE.md)。随包附带的声明见 [词汇许可](src/Plugins/Chinese/Data/LICENSE-terms.txt) 和 [字体许可](src/Plugins/Chinese/Fonts/OFL.txt)。
