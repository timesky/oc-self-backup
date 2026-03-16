# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.2.0] - 2026-03-16

### Added

- **备份路径配置功能** (`scripts/setup.sh`)
  - 首次安装时引导配置备份路径
  - 支持交互式和非交互式两种配置方式
  - 环境变量 `OPENCLAW_BACKUP_PATH` 持久化到 shell 配置文件
  - `--show` 查看当前配置
  - `--reconfigure` 修改配置
  - `--path <路径>` 非交互式设置

### Changed

- `backup.sh` 优先读取环境变量 `OPENCLAW_BACKUP_PATH`
- `restore.sh` 同样支持环境变量配置
- 备份日志输出增加备份路径显示
- 修复 PATH 环境变量覆盖问题（改为追加而非覆盖）

### Fixed

- 版本检测在某些环境下失败的问题
- 基本命令（dirname, mkdir 等）找不到的问题

## [1.1.0] - 2026-03-15

### Changed

- 使用 skill-creator 最佳实践重构技能结构
- 分离数据分类说明到 `references/data-classification.md`
- 优化备份日志输出格式
- 增加备份文件完整性验证

### Added

- 支持 ClawdHub 技能识别和跳过
- 备份元数据文件 `BACKUP_INFO.json`
- 自动清理旧备份功能

## [1.0.0] - 2026-03-13

### Added

- 完整备份 OpenClaw 实例
  - 核心数据：配置、记忆、技能、凭证
  - 谨慎数据：对话历史、内存数据库、设备配对
- 选择性还原功能
  - 核心数据默认还原
  - 谨慎数据需要 `--include-caution` 参数
- 备份列表查看 (`--list`, `--list-all`)
- 备份保留策略
  - 同版本保留 36 小时
  - 跨版本保留最后一个
- JSON 文件完整性验证
- 版本匹配检查