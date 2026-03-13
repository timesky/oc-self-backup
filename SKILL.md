---
name: oc-self-backup
version: 1.0.0
description: "OpenClaw 自我备份技能 - 完整备份和还原 OpenClaw 配置、对话、记忆、技能。触发词：备份、还原、backup、restore、自我备份。确保全新环境恢复不丢失对话、记忆、技能。"
author: Luna
---

# OpenClaw Self Backup

完整备份和还原 OpenClaw 实例，确保全新环境恢复时不丢失：
- **对话历史** - 所有会话记录
- **记忆系统** - 长期记忆、每日笔记、内存数据库
- **技能** - 自定义技能和已安装技能
- **配置** - 身份认证、API凭证、定时任务

## 使用方式

### 主动备份
对 Luna 说：
- 「执行备份」
- 「自我备份」
- 「备份一下」

### 还原备份
```bash
# 列出可用备份
~/.openclaw/workspace/skills/oc-self-backup/scripts/restore.sh --list

# 还原备份（仅核心数据）
~/.openclaw/workspace/skills/oc-self-backup/scripts/restore.sh <备份文件>

# 还原备份（包含谨慎数据：对话历史等）
~/.openclaw/workspace/skills/oc-self-backup/scripts/restore.sh --include-caution <备份文件>
```

## 备份内容

### 核心数据（必须备份、必须还原）
| 内容 | 位置 | 说明 |
|------|------|------|
| 主配置 | `openclaw.json` | Gateway 配置 |
| 工作区 | `workspace/` | 记忆、技能、配置文件 |
| 已安装技能 | `~/.agents/skills/` | 所有自定义技能 |
| 身份认证 | `identity/` | Agent 身份信息 |
| API凭证 | `credentials/` | 渠道凭证、API密钥 |
| 定时任务 | `cron/jobs.json` | Cron 任务定义 |
| EvoMap节点 | `workspace/.evomap_node_id` | 节点标识 |

### 谨慎数据（版本相关，可选还原）
| 内容 | 位置 | 风险 |
|------|------|------|
| 对话历史 | `agents/main/sessions/` | ⚠️ 版本不兼容可能无法读取 |
| 内存数据库 | `memory/main.sqlite` | ⚠️ SQLite 结构可能变化 |
| 配对设备 | `devices/paired.json` | ⚠️ 跨机器可能失效 |
| 子Agent记录 | `subagents/` | ⚠️ 版本相关 |

### 排除数据（不备份）
| 内容 | 原因 |
|------|------|
| `extensions/` | 插件版本强相关，需重新安装 |
| `completions/` | 自动生成 |
| `logs/` | 临时日志 |
| `browser/` | 浏览器缓存 |
| `canvas/` | 临时数据 |
| `delivery-queue/` | 消息队列临时数据 |
| ClawdHub技能 | 可通过 `clawhub install` 重新安装 |

## 备份位置

`~/backup/openclaw_bak/<Agent昵称>_<时间戳>_<版本号>.zip`

## 保留策略

- **同版本**: 保留最近 36 小时
- **跨版本**: 保留每个版本的最后一个备份
- **同小时内**: 新备份覆盖旧备份

## 系统事件

当收到 `backup:auto` 系统事件时，自动执行备份。

## 注意事项

1. **版本匹配**: 优先还原与当前版本一致的备份
2. **对话恢复**: 需要使用 `--include-caution` 参数
3. **插件**: 需要重新安装 (`openclaw install <plugin>`)
4. **ClawdHub技能**: 需要重新安装 (`clawhub install <skill>`)