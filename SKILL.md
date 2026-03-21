---
name: oc-self-backup
version: 1.3.1
description: "OpenClaw instance backup and restore. Use when user mentions backup, restore, 备份, 还原, migration, 迁移, or wants to preserve their OpenClaw data including conversations, memory, skills, and credentials before updates, reinstalls, or moving to a new machine. Also triggers on '自我备份', '备份一下', '执行备份'."
---

# OpenClaw Self Backup

完整备份和还原 OpenClaw 实例，确保全新环境恢复时不丢失对话、记忆、配置。

## 初次安装

首次使用需要配置备份路径：

```bash
~/.openclaw/workspace/skills/oc-self-backup/scripts/setup.sh
```

会引导设置备份路径，并写入环境变量 `OPENCLAW_BACKUP_PATH`。

**已配置用户**：当前备份路径为 `/Users/timesky/backup/openclaw_bak`

## 快速使用

### 执行备份
```
~/.openclaw/workspace/skills/oc-self-backup/scripts/backup.sh
```

### 列出备份
```
~/.openclaw/workspace/skills/oc-self-backup/scripts/restore.sh --list
```

### 还原备份
```bash
# 核心数据（配置、记忆）
restore.sh <备份文件>

# 包含对话历史
restore.sh --include-caution <备份文件>
```

### 恢复技能
```bash
# 从清单恢复技能
restore-skills.sh SKILLS_MANIFEST.json

# 预览模式
restore-skills.sh --dry-run SKILLS_MANIFEST.json
```

### 修改备份路径
```bash
setup.sh --reconfigure
```

## 备份路径配置

备份路径通过环境变量 `OPENCLAW_BACKUP_PATH` 控制：

- **已配置**：使用环境变量指定的路径
- **未配置**：使用默认路径 `~/backup/openclaw_bak`

配置保存在 `~/.zshrc`（或 `~/.bashrc`），新终端自动生效。

## 触发场景

- 用户说「备份」「备份一下」「执行备份」「自我备份」
- 用户说「还原」「还原备份」
- 用户要换电脑、重装系统、迁移数据
- 收到 `backup:auto` 系统事件（自动备份）

## 备份内容

数据分三类，详见 `references/data-classification.md`：

- **核心数据**：配置、记忆、凭证 → 默认备份/还原
- **谨慎数据**：对话历史、设备配对 → 需要 `--include-caution`
- **排除数据**：插件、技能文件 → 使用清单恢复

### 技能备份策略

**v1.3.0 起**：技能不再硬 copy，改为备份技能清单：

| 技能类型 | 备份内容 | 恢复方式 |
|---------|---------|---------|
| ClawHub 技能 | slug + version | 从下载 API 获取 zip |
| 本地技能 | 名称 + 路径 | 提示手动恢复 |

**清单格式** (`SKILLS_MANIFEST.json`)：
```json
{
  "clawhub": [
    { "slug": "weather", "version": "1.0.0", "downloadUrl": "..." }
  ],
  "localWorkspace": [
    { "name": "my-skill", "source": "local", "path": "workspace/skills/my-skill" }
  ],
  "localAgents": [
    { "name": "custom-skill", "source": "local", "path": ".agents/skills/custom-skill" }
  ]
}
```

**优势**：
- 备份文件更小
- 绕过 ClawHub CLI 限流
- 版本可追溯

## 备份位置

```
$OPENCLAW_BACKUP_PATH/<Agent昵称>_<时间戳>_<版本号>.zip
```

## 保留策略

- 同版本：保留最近 36 小时
- 跨版本：保留每个版本最后一个备份
- 同小时内：新备份覆盖旧备份

## 系统事件处理

当收到 `backup:auto` 事件时：

```bash
~/.openclaw/workspace/skills/oc-self-backup/scripts/backup.sh
```

执行后汇报结果。

## 全新环境还原流程

1. 安装 OpenClaw：`npm install -g openclaw`
2. 复制备份文件到机器
3. 解压备份：`unzip <备份文件>`
4. 运行配置：复制 `openclaw.json` 到 `~/.openclaw/`
5. 恢复技能：`restore-skills.sh SKILLS_MANIFEST.json`
6. 重装插件：`openclaw install <plugin>`

详细步骤见 `references/restore.md`。

## 注意事项

1. **版本匹配**：优先还原与当前版本一致的备份
2. **对话恢复**：需要 `--include-caution` 参数
3. **技能恢复**：使用 `restore-skills.sh` 从清单恢复
4. **本地技能**：需要从其他来源手动恢复