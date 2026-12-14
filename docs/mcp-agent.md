# PoB CN MCP 接入指南

PoB CN 的 MCP 在 Windows 上启动独立的 PoB 实例，通过 stdio 提供构筑查询、规划、计算和比较。客户端执行环境需要能够启动本地 Python 和 PoB 程序。本页的配置面向支持本地 stdio 的 MCP 客户端。

## 注册服务器

准备含 BuildPlanner 的 PoB CN 和 Python 3.10 或更新版本。脚本入口是安装目录下的 `src/Plugins/McpServer.py`。优先使用 `--profile planning`，客户端会发现构筑规划工具；需要检查界面布局或搜索框时，可改用 `--profile all`。

支持 `mcpServers` 配置格式的客户端可以使用以下示例。把示例路径换成实际的安装路径。若客户端找不到 Python，把 `command` 改为 Python 可执行文件的绝对路径。PoB 运行文件布局有变化时，可在 `args` 末尾追加 `--executable` 和 PoB CN 可执行文件的绝对路径。

```json
{
  "mcpServers": {
    "pob-cn": {
      "command": "python",
      "args": ["-B", "C:/Apps/PoB_CN/src/Plugins/McpServer.py", "--profile", "planning"]
    }
  }
}
```

用 Codex CLI 时，可以在 PowerShell 注册：

```powershell
codex mcp add pob-cn -- python -B "C:/Apps/PoB_CN/src/Plugins/McpServer.py" --profile planning
```

也可以在 Codex 的 `config.toml` 中配置。多套候选的试算可能需要更长的调用超时。 [Codex MCP 配置](https://learn.chatgpt.com/docs/extend/mcp)

```toml
[mcp_servers.pob-cn]
command = "python"
args = ["-B", "C:/Apps/PoB_CN/src/Plugins/McpServer.py", "--profile", "planning"]
tool_timeout_sec = 300
```

首次连接时，用 `tools/list` 确认能发现 `store_build`、`calculate_build` 和 `compare_reference_builds`。第一次调用计算相关工具时，PoB 会加载游戏数据。更新插件后重新连接，让客户端刷新工具列表。若启动失败，先检查脚本路径和 Python 版本，再确认 `src/Plugins/Installed.lua` 含 `runtime = "BuildPlanner"`。

## 用本地文件导入私人构筑

在服务器启动参数中追加 `--build-dir "C:/PoB-Analysis"`，路径替换成你创建的专用目录。重新连接后，MCP 会公开 `store_local_build`。把要分析的 PoB XML 或包含 PoB 导出码的 UTF-8 文本复制到该目录，文件名使用英文字母、数字、连字符或下划线，例如 `baseline.xml` 或 `baseline.txt`。目录中的文件应由你管理，避免将共享目录配置为导入目录。

调用 `store_local_build({"filename":"baseline.xml","name":"我的底稿"})`，再把返回的 `build_id` 交给 `calculate_build` 或规划工具。MCP 参数只包括文件名和可选的显示名称。读取操作发生在本机，保留用于计算的装备、技能、天赋和配置。分析快照移除 PoB 账号及角色哈希、导入及装备关联链接和备注，并用本地占位符替换物品原始 ID。原文件保持完整。分享快照之前，检查自定义装备名和方案名等你手动填写的字段。

## Agent 指令

可以把下面这段放进 Agent 的项目指令或构筑分析任务里。

```text
通过 pob-cn MCP 分析构筑。先查看工具列表和参数，从搜索结果取得技能、天赋、装备和配置 ID。
用 store_local_build 导入已提供文件名的私人底稿，用 store_build 导入公开参考构筑，分别保留返回的 build_id。
用 calculate_build 建立底稿数据。报告伤害时同时列出首领类型、等级、召唤数量和关键战斗配置，
并说明凋零、中毒等条件中的手动假设。把未提供的指标标为未知。
用 compare_reference_builds 找出参考玩家与底稿的差异。选出有明确用途的装备、技能连法或天赋，
再作为 packages 移植到底稿上。分别评估单件和配套组合，比较总 DPS 与生存变化。
优先报告属性需求通过的候选。只有用户给出价格和预算时，才据此比较成本。
在用户要求切换方案时调用 apply_build。需要留存结果时用 export_build 导出选中方案。
```

## 常用工具

| 任务 | 推荐调用 |
|---|---|
| 导入私人构筑 | 配置 `--build-dir` 后，用 `store_local_build` 传文件名，拿到本地分析快照 ID。 |
| 导入公开构筑 | `store_build` 接受公开的 `pobb.in` 链接、PoB 导出码或 XML。记下返回的 `build_id`。 |
| 查看伤害和生存 | `calculate_build` 返回总 DPS、伤害明细、生存数值、战斗配置与需求警告。 |
| 对比参考玩家 | 先用 `compare_reference_builds` 查看差异，再传 `packages` 实测装备、同技能的连法，或同天赋树版本和职业下的指定天赋。整套对比统一首领类型和等级，其他配置各自保留。移植试算沿用底稿的战斗配置。 |
| 规划和试算 | `plan_build` 可从空白或已有快照建方案。装备的 `item_text` 接受英文原文，启用汉化时也接受国服简体中文装备文本。用 `compare_build_variants` 比指定方案，或用 `optimize_build` 穷举最多 64 个候选组合。 |
| 规划天赋 | 用 `search_passives` 找节点，再用 `inspect_passive` 核对加点路径、退点影响和专精效果。 |
| 应用、回退和保存 | `apply_build` 切换会话构筑并返回 `previous_build_id`。会话结束前用 `export_build` 导出需要长期保留的 XML。 |

## 自建 MCP 客户端

使用 MCP SDK 启动上述 stdio 命令。自行实现客户端时，先发送 `initialize`，读取协商版本和服务器的 `instructions`，再发送 `notifications/initialized`。用 `tools/list` 读取工具的输入和输出 Schema，然后用 `tools/call` 调用。优先读取 `structuredContent`，并处理工具结果中的 `isError`。 [MCP 初始化规范](https://modelcontextprotocol.io/specification/2025-11-25/basic/lifecycle) · [MCP 工具规范](https://modelcontextprotocol.io/specification/2025-11-25/server/tools)

一次 MCP 连接持有一组构筑快照。`build_id` 只在该会话里使用。`export_build` 返回 XML，由客户端保存成文件后即可重新导入。
