# 迁移 OpenClaw 到新电脑指南

换新电脑时，可以通过以下步骤完整迁移你的 OpenClaw 配置：

## 第一步：在旧电脑上执行备份

运行备份脚本：

```bash
~/.openclaw/workspace/skills/oc-self-backup/scripts/backup.sh
```

备份文件会生成在：
```
~/backup/openclaw_bak/<Agent昵称>_<时间戳>_<版本号>.zip
```

## 第二步：将备份文件复制到新电脑

将生成的 `.zip` 备份文件复制到新电脑的 `~/backup/openclaw_bak/` 目录。

## 第三步：在新电脑上还原

### 1. 安装 OpenClaw
```bash
npm install -g openclaw
```

### 2. 安装 oc-self-backup 技能
```bash
# 方式1：从 ClawdHub 安装
clawhub install oc-self-backup

# 方式2：手动复制技能目录到
~/.openclaw/workspace/skills/oc-self-backup/
```

### 3. 还原核心数据
```bash
# 还原配置、记忆、技能、凭证等核心数据
~/.openclaw/workspace/skills/oc-self-backup/scripts/restore.sh <备份文件>

# 如需还原对话历史（需版本一致），添加 --include-caution
~/.openclaw/workspace/skills/oc-self-backup/scripts/restore.sh --include-caution <备份文件>
```

## 第四步：重新安装插件和 ClawdHub 技能

⚠️ **重要**：以下内容不会自动备份，需要重新安装：

- **插件**：运行 `openclaw install <plugin-name>`
- **ClawdHub 技能**：运行 `clawhub install <skill-name>`

## 备份内容说明

| 数据类型 | 是否备份 | 说明 |
|---------|---------|------|
| 配置文件 | ✅ | Gateway 配置、身份信息 |
| 记忆文件 | ✅ | MEMORY.md、daily notes |
| 自定义技能 | ✅ | `~/.agents/skills/` |
| API凭证 | ✅ | 渠道凭证、API密钥 |
| 定时任务 | ✅ | Cron 任务定义 |
| 对话历史 | ⚠️ | 需要 `--include-caution` 参数 |
| 插件 | ❌ | 需重新安装 |
| ClawdHub技能 | ❌ | 需重新安装 |

## 版本注意事项

- 如果备份版本与新电脑 OpenClaw 版本一致，可以完整还原（包括对话历史）
- 如果版本不一致，建议只还原核心数据，不使用 `--include-caution`

---

如有问题，可以运行 `openclaw doctor --fix` 进行诊断修复。