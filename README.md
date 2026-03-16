# OpenClaw Self Backup

完整备份和还原 OpenClaw 实例，确保全新环境恢复时不丢失对话、记忆、技能、配置。

## 功能特性

- **完整备份**：配置、对话、记忆、技能、凭证一键备份
- **选择性还原**：核心数据默认还原，谨慎数据可选还原
- **路径配置**：支持自定义备份路径，环境变量持久化
- **版本管理**：保留策略自动清理旧备份
- **完整性验证**：备份文件自动验证，确保可恢复

## 安装

```bash
# 克隆到 OpenClaw 技能目录
git clone https://github.com/timesky/oc-self-backup.git ~/.openclaw/workspace/skills/oc-self-backup
```

## 快速开始

### 1. 配置备份路径（首次使用）

```bash
~/.openclaw/workspace/skills/oc-self-backup/scripts/setup.sh
```

会引导设置备份路径，写入环境变量 `OPENCLAW_BACKUP_PATH`。

### 2. 执行备份

```bash
~/.openclaw/workspace/skills/oc-self-backup/scripts/backup.sh
```

### 3. 列出备份

```bash
~/.openclaw/workspace/skills/oc-self-backup/scripts/restore.sh --list
```

### 4. 还原备份

```bash
# 仅核心数据
~/.openclaw/workspace/skills/oc-self-backup/scripts/restore.sh <备份文件>

# 包含对话历史
~/.openclaw/workspace/skills/oc-self-backup/scripts/restore.sh --include-caution <备份文件>
```

## 备份内容

### 核心数据（默认备份/还原）

| 内容 | 位置 | 说明 |
|------|------|------|
| 主配置 | `openclaw.json` | Gateway 配置 |
| 工作区 | `workspace/` | 记忆、技能、配置文件 |
| 已安装技能 | `~/.agents/skills/` | 所有自定义技能 |
| 身份认证 | `identity/` | Agent 身份信息 |
| API凭证 | `credentials/` | 渠道凭证、API密钥 |
| 定时任务 | `cron/jobs.json` | Cron 任务定义 |

### 谨慎数据（需要 `--include-caution`）

| 内容 | 位置 | 风险 |
|------|------|------|
| 对话历史 | `agents/main/sessions/` | 版本不兼容可能无法读取 |
| 内存数据库 | `memory/main.sqlite` | SQLite 结构可能变化 |
| 配对设备 | `devices/paired.json` | 跨机器可能失效 |

### 排除数据（不备份）

- `extensions/` - 插件，需重新安装
- ClawdHub 技能 - 需通过 `clawhub install` 重新安装

## 备份路径配置

通过环境变量 `OPENCLAW_BACKUP_PATH` 控制：

```bash
# 查看当前配置
setup.sh --show

# 交互式配置
setup.sh

# 非交互式配置
setup.sh --path /your/custom/path

# 修改配置
setup.sh --reconfigure
```

配置保存在 `~/.zshrc`（或 `~/.bashrc`），新终端自动生效。

## 保留策略

- 同版本：保留最近 36 小时
- 跨版本：保留每个版本最后一个备份
- 同小时内：新备份覆盖旧备份

## 全新环境还原流程

1. 安装 OpenClaw：`npm install -g openclaw`
2. 安装此技能：克隆到 `~/.openclaw/workspace/skills/oc-self-backup/`
3. 运行配置：`scripts/setup.sh` 设置备份路径
4. 复制备份文件到配置的备份路径
5. 执行还原：`scripts/restore.sh <备份文件>`
6. 重装插件和 ClawdHub 技能

## 自动备份

配置 OpenClaw 定时任务实现自动备份：

```bash
# 每小时执行备份
openclaw cron add "0 * * * *" backup:auto
```

收到 `backup:auto` 事件时，技能自动执行备份。

## 目录结构

```
oc-self-backup/
├── SKILL.md              # 技能定义文件
├── scripts/
│   ├── setup.sh          # 备份路径配置
│   ├── backup.sh         # 备份脚本
│   └── restore.sh        # 还原脚本
├── references/
│   └── data-classification.md  # 数据分类说明
└── evals/                # 测试评估
```

## 版本历史

见 [CHANGELOG.md](./CHANGELOG.md)

## License

MIT