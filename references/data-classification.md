# 数据分类

备份和还原时，数据分为三类：

## 核心数据（必须备份、必须还原）

| 内容 | 位置 | 说明 |
|------|------|------|
| 主配置 | `openclaw.json` | Gateway 配置 |
| 工作区 | `workspace/` | 记忆、技能、配置文件 |
| 已安装技能 | `~/.agents/skills/` | 所有自定义技能 |
| 身份认证 | `identity/` | Agent 身份信息 |
| API凭证 | `credentials/` | 渠道凭证、API密钥 |
| 定时任务 | `cron/jobs.json` | Cron 任务定义 |
| EvoMap节点 | `workspace/.evomap_node_id` | 节点标识 |

**特点**：跨版本兼容，还原后立即可用。

## 谨慎数据（版本相关，可选还原）

| 内容 | 位置 | 风险 |
|------|------|------|
| 对话历史 | `agents/main/sessions/` | ⚠️ 版本不兼容可能无法读取 |
| 内存数据库 | `memory/main.sqlite` | ⚠️ SQLite 结构可能变化 |
| 配对设备 | `devices/paired.json` | ⚠️ 跨机器可能失效 |
| 子Agent记录 | `subagents/` | ⚠️ 版本相关 |

**特点**：需要 `--include-caution` 参数才会还原。建议版本一致时才还原。

## 排除数据（不备份）

| 内容 | 原因 |
|------|------|
| `extensions/` | 插件版本强相关，需重新安装 |
| `completions/` | 自动生成 |
| `logs/` | 临时日志 |
| `browser/` | 浏览器缓存 |
| `canvas/` | 临时数据 |
| `delivery-queue/` | 消息队列临时数据 |
| ClawdHub技能 | 可通过 `clawhub install` 重新安装 |

**还原后需要**：
- 插件：`openclaw install <plugin>`
- ClawdHub技能：`clawhub install <skill>`