# 还原指南

## 快速还原

```bash
# 1. 列出可用备份
~/.openclaw/workspace/skills/oc-self-backup/scripts/restore.sh --list

# 2. 还原核心数据（配置、记忆、技能）
~/.openclaw/workspace/skills/oc-self-backup/scripts/restore.sh <备份文件>

# 3. 如需还原对话历史，添加 --include-caution
~/.openclaw/workspace/skills/oc-self-backup/scripts/restore.sh --include-caution <备份文件>
```

## 全新环境还原步骤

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

### 3. 复制备份文件

将备份 zip 文件复制到：
```
~/backup/openclaw_bak/
```

### 4. 执行还原

```bash
# 还原核心数据
restore.sh <备份文件>

# 如需对话历史
restore.sh --include-caution <备份文件>
```

### 5. 重新安装插件和 ClawdHub 技能

```bash
# 插件
openclaw install <plugin-name>

# ClawdHub 技能
clawhub install <skill-name>
```

### 6. 验证还原

```bash
openclaw status
cat ~/.openclaw/workspace/MEMORY.md
ls ~/.agents/skills/
```

## 版本不兼容处理

如果备份版本与当前版本不一致：

1. 尝试还原核心数据（通常兼容）
2. 谨慎数据可能无法读取，建议不还原
3. 检查日志确认是否有错误

## 故障排除

| 问题 | 解决方案 |
|------|----------|
| 对话历史无法读取 | 检查版本是否一致，检查目录权限 |
| 技能无法加载 | 确认目录权限，重新安装依赖 |
| Gateway 无法启动 | 运行 `openclaw doctor --fix`，检查端口 |