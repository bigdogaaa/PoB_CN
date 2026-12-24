# PoB CN · 流放之路 1

基于 Path of Building 2.69.1，含 BuildPlanner 0.8.6。可以粘贴国服装备文本、用中文查词缀，也可以在[本机构筑对比页](docs/build-comparison.md)同时查看最多五套构筑。

**[下载 Windows 安装包](https://github.com/bigdogaaa/PoB_CN/releases/latest)** · [另一代工具 PoB2_CN](https://github.com/bigdogaaa/PoB2_CN) · [参与贡献](CONTRIBUTING.md)

**[国内网盘下载渠道 · 夸克网盘](https://pan.quark.cn/s/dca1df97709c)**

如果 GitHub 下载较慢，建议使用夸克网盘。点击上方链接或扫描下方二维码，下载文件名以 `-Setup.exe` 结尾的安装包。

<a href="https://pan.quark.cn/s/dca1df97709c"><img src="docs/quark-download.png" width="168" alt="PoB_CN 夸克网盘分享二维码"></a>

在 Releases 的 Assets 中选择 `PoB_CN-2.69.1-cn.1-Setup.exe`。升级前请关闭程序并备份构筑。用 PowerShell 执行 `Get-FileHash ./PoB_CN-2.69.1-cn.1-Setup.exe`，将结果与同名 `.sha256` 文件中的值核对。

安装包已包含 MCP 服务。普通桌面使用无需配置 Python。要连接 AI 客户端，请另装 64 位 Python 3.10+，再按下方示例配置。

安装后每 12 小时检查一次中文版正式更新，也可以按 Ctrl+U 手动检查。确认下载后，请保存构筑并退出程序。升级会保留本地构筑和设置。更新包包含计算引擎、汉化和 MCP。在安装根目录创建空文件 .cn-no-auto 可关闭自动检查。旧版首次升级需手动安装。

## 从源码运行或打包

安装 Git，在 PowerShell 中克隆仓库。以下示例在 `C:/Apps` 下操作，也可以选择其他可写目录。

```powershell
git clone --depth 1 --single-branch --branch main https://github.com/bigdogaaa/PoB_CN.git PoB_CN
cd PoB_CN
```

在资源管理器打开 `runtime`，运行 `Path{space}of{space}Building.exe`。文件名中的 `{space}` 是仓库原名。需要生成安装包时，安装 Python 3.11+ 和 NSIS 3，在项目根目录运行以下命令，按实际位置修改 NSIS 路径。

```powershell
python -B tools/build_windows_installer.py --makensis "C:/Program Files (x86)/NSIS/makensis.exe" --output ../PoB_CN-Setup.exe
```

## 接入 MCP

使用 64 位 Python 3.10+ 和支持 stdio 的客户端。将以下服务加入客户端配置，默认安装位置为 `%LOCALAPPDATA%/PoB_CN`，请将示例中的 C:/Apps/PoB_CN 换成实际的绝对路径。两代服务可以同时注册。

```json
{
  "mcpServers": {
    "pob-cn": {
      "command": "python",
      "args": [
        "-B",
        "C:/Apps/PoB_CN/src/Plugins/McpServer.py",
        "--profile",
        "planning"
      ]
    }
  }
}
```

连接后可以这样提问

> 导入我给的两条 PoB 链接，按第一套的技能和敌人设置计算。把第二套的戒指换到第一套上，告诉我总 DPS、生命和抗性各变化多少。

[MCP 完整接入指南](docs/mcp-agent.md)介绍了客户端配置、本地文件导入和会话快照。

构筑内容会经过你选择的 AI 客户端。使用公开分享链接时，服务会访问分享站点。反馈问题前请移除账号、会话令牌和私人构筑信息。

[上游项目](https://github.com/PathOfBuildingCommunity/PathOfBuilding) · [许可证](LICENSE.md) · [字体许可](src/Plugins/Chinese/Fonts/OFL.txt) · [反馈问题](https://github.com/bigdogaaa/PoB_CN/issues)
[词汇许可](src/Plugins/Chinese/Data/LICENSE-terms.txt)
