#!/bin/zsh
# OpenClaw Self Backup Setup Script v1.1.0
# 初次安装时配置备份路径
#
# 功能：
# - 检查是否已设置 OPENCLAW_BACKUP_PATH
# - 询问用户备份路径
# - 写入 shell 配置文件 (~/.zshrc 或 ~/.bashrc)

# 确保 PATH 包含基本命令（追加而非覆盖）
export PATH="$PATH:/usr/bin:/bin:/usr/local/bin"

set -e

# 默认备份路径
DEFAULT_BACKUP_PATH="$HOME/backup/openclaw_bak"

# 日志
log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1"
}

# 检测当前使用的 shell 配置文件
get_shell_config() {
    local shell_name=$(basename "$SHELL")
    case "$shell_name" in
        zsh)
            echo "$HOME/.zshrc"
            ;;
        bash)
            echo "$HOME/.bashrc"
            ;;
        *)
            echo "$HOME/.profile"
            ;;
    esac
}

# 检查环境变量是否已设置
check_env_var() {
    if [ -n "$OPENCLAW_BACKUP_PATH" ]; then
        return 0
    fi
    return 1
}

# 检查 shell 配置文件中是否有设置
check_in_shell_config() {
    local config_file="$1"
    if [ -f "$config_file" ] && grep -q "OPENCLAW_BACKUP_PATH" "$config_file" 2>/dev/null; then
        return 0
    fi
    return 1
}

# 从 shell 配置文件中提取路径
extract_path_from_config() {
    local config_file="$1"
    if [ -f "$config_file" ]; then
        grep "export OPENCLAW_BACKUP_PATH=" "$config_file" 2>/dev/null | head -1 | sed 's/.*="\?\(.*\)"\?$/\1/' | tr -d '"'
    fi
}

# 写入环境变量到 shell 配置
write_to_config() {
    local config_file="$1"
    local backup_path="$2"
    
    # 移除旧的设置（如果存在）
    if [ -f "$config_file" ]; then
        grep -v "OPENCLAW_BACKUP_PATH" "$config_file" > "${config_file}.tmp" 2>/dev/null || true
        mv "${config_file}.tmp" "$config_file" 2>/dev/null || true
    fi
    
    # 添加新的设置
    echo "" >> "$config_file"
    echo "# OpenClaw Backup Path (configured by oc-self-backup skill)" >> "$config_file"
    echo "export OPENCLAW_BACKUP_PATH=\"$backup_path\"" >> "$config_file"
    
    log "已写入配置到: $config_file"
}

# 验证路径
validate_path() {
    local path="$1"
    
    # 展开路径
    path=$(eval echo "$path")
    
    # 检查父目录是否存在
    local parent_dir
    parent_dir=$(/usr/bin/dirname "$path")
    if [ ! -d "$parent_dir" ]; then
        log "父目录不存在，将创建: $parent_dir"
        /bin/mkdir -p "$parent_dir"
    fi
    
    # 创建备份目录
    if [ ! -d "$path" ]; then
        /bin/mkdir -p "$path"
        log "已创建备份目录: $path"
    fi
    
    # 测试写入权限
    if ! /usr/bin/touch "$path/.test_write" 2>/dev/null; then
        return 1
    fi
    /bin/rm -f "$path/.test_write"
    
    echo "$path"
    return 0
}

# 主函数
main() {
    echo ""
    echo "════════════════════════════════════════════════════════════"
    echo "  OpenClaw Self Backup Setup v1.1.0"
    echo "  配置备份路径"
    echo "════════════════════════════════════════════════════════════"
    echo ""
    
    local shell_config=$(get_shell_config)
    
    # 检查是否已配置
    if check_env_var; then
        log "✓ 已设置 OPENCLAW_BACKUP_PATH=$OPENCLAW_BACKUP_PATH"
        log "  当前终端可直接使用，无需重新配置。"
        echo ""
        echo "备份路径: $OPENCLAW_BACKUP_PATH"
        echo ""
        echo "如需修改，请运行: ~/.openclaw/workspace/skills/oc-self-backup/scripts/setup.sh --reconfigure"
        return 0
    fi
    
    # 检查 shell 配置文件中是否有设置
    if check_in_shell_config "$shell_config"; then
        local existing_path=$(extract_path_from_config "$shell_config")
        log "检测到 $shell_config 中已有配置: $existing_path"
        echo ""
        echo "请在新的终端中运行，或执行: source $shell_config"
        echo ""
        echo "当前备份路径: $existing_path"
        return 0
    fi
    
    # 需要配置
    log "未检测到备份路径配置，开始配置向导..."
    echo ""
    echo "默认备份路径: $DEFAULT_BACKUP_PATH"
    echo ""
    echo "请输入备份路径（直接回车使用默认路径）："
    read -p "> " user_path
    
    # 使用默认或用户输入
    local backup_path="${user_path:-$DEFAULT_BACKUP_PATH}"
    
    # 展开路径中的 ~ 和环境变量
    backup_path=$(eval echo "$backup_path")
    
    echo ""
    log "配置路径: $backup_path"
    
    # 验证路径
    if ! validated_path=$(validate_path "$backup_path"); then
        log "❌ 路径验证失败，无法写入"
        echo ""
        echo "请检查权限或选择其他路径"
        exit 1
    fi
    
    backup_path="$validated_path"
    
    # 写入配置
    write_to_config "$shell_config" "$backup_path"
    
    # 导出当前会话的环境变量
    export OPENCLAW_BACKUP_PATH="$backup_path"
    
    echo ""
    echo "════════════════════════════════════════════════════════════"
    log "✅ 配置完成！"
    echo ""
    echo "  备份路径: $backup_path"
    echo "  环境变量: OPENCLAW_BACKUP_PATH"
    echo ""
    echo "  新终端自动生效，当前终端请执行: source $shell_config"
    echo ""
    echo "  执行备份: ~/.openclaw/workspace/skills/oc-self-backup/scripts/backup.sh"
    echo "════════════════════════════════════════════════════════════"
}

# 重新配置模式
reconfigure() {
    echo ""
    echo "════════════════════════════════════════════════════════════"
    echo "  OpenClaw Self Backup Setup v1.1.0"
    echo "  重新配置备份路径"
    echo "════════════════════════════════════════════════════════════"
    echo ""
    
    local shell_config=$(get_shell_config)
    local current_path="${OPENCLAW_BACKUP_PATH:-$DEFAULT_BACKUP_PATH}"
    
    # 尝试从配置文件提取
    if [ -z "$OPENCLAW_BACKUP_PATH" ] && check_in_shell_config "$shell_config"; then
        current_path=$(extract_path_from_config "$shell_config")
    fi
    
    log "当前备份路径: $current_path"
    echo ""
    echo "请输入新的备份路径（直接回车保持不变）："
    read -p "> " user_path
    
    if [ -z "$user_path" ]; then
        log "已取消修改"
        return 0
    fi
    
    # 展开路径
    local backup_path=$(eval echo "$user_path")
    
    echo ""
    log "新路径: $backup_path"
    
    # 验证路径
    if ! validated_path=$(validate_path "$backup_path"); then
        log "❌ 路径验证失败"
        exit 1
    fi
    
    backup_path="$validated_path"
    
    # 写入配置
    write_to_config "$shell_config" "$backup_path"
    export OPENCLAW_BACKUP_PATH="$backup_path"
    
    echo ""
    echo "════════════════════════════════════════════════════════════"
    log "✅ 已更新备份路径: $backup_path"
    echo "════════════════════════════════════════════════════════════"
}

# 显示帮助
show_help() {
    cat << EOF
OpenClaw Self Backup Setup v1.1.0

用法: setup.sh [选项]

选项:
  --reconfigure    重新配置备份路径
  --path <路径>    非交互式设置备份路径
  --show           显示当前配置的备份路径
  --help           显示帮助信息

说明:
  首次运行会引导配置备份路径，并写入环境变量 OPENCLAW_BACKUP_PATH。
  后续备份和还原操作会自动使用此路径。

环境变量:
  OPENCLAW_BACKUP_PATH   备份文件存储路径

示例:
  setup.sh                    # 首次配置（交互式）
  setup.sh --path /path/to/backup  # 非交互式设置
  setup.sh --reconfigure      # 修改备份路径
  setup.sh --show             # 查看当前配置
EOF
}

# 显示当前配置
show_config() {
    local shell_config=$(get_shell_config)
    
    echo ""
    echo "当前配置:"
    echo ""
    
    if [ -n "$OPENCLAW_BACKUP_PATH" ]; then
        echo "  环境变量: $OPENCLAW_BACKUP_PATH"
    else
        echo "  环境变量: 未设置"
    fi
    
    if check_in_shell_config "$shell_config"; then
        local config_path=$(extract_path_from_config "$shell_config")
        echo "  配置文件: $config_path"
        echo "  配置位置: $shell_config"
    else
        echo "  配置文件: 未配置"
    fi
    
    echo ""
}

# 非交互式设置路径
set_path() {
    local backup_path="$1"
    
    echo ""
    echo "════════════════════════════════════════════════════════════"
    echo "  OpenClaw Self Backup Setup v1.1.0"
    echo "  设置备份路径"
    echo "════════════════════════════════════════════════════════════"
    echo ""
    
    local shell_config=$(get_shell_config)
    
    # 展开路径
    backup_path=$(eval echo "$backup_path")
    
    log "配置路径: $backup_path"
    
    # 验证路径
    if ! validated_path=$(validate_path "$backup_path"); then
        log "❌ 路径验证失败，无法写入"
        exit 1
    fi
    
    backup_path="$validated_path"
    
    # 写入配置
    write_to_config "$shell_config" "$backup_path"
    export OPENCLAW_BACKUP_PATH="$backup_path"
    
    echo ""
    echo "════════════════════════════════════════════════════════════"
    log "✅ 配置完成！"
    echo ""
    echo "  备份路径: $backup_path"
    echo "  环境变量: OPENCLAW_BACKUP_PATH"
    echo ""
    echo "  新终端自动生效，当前终端请执行: source $shell_config"
    echo "════════════════════════════════════════════════════════════"
}

# 解析参数
case "${1:-}" in
    --reconfigure|-r)
        reconfigure
        ;;
    --path|-p)
        if [ -z "${2:-}" ]; then
            echo "错误: --path 需要指定路径"
            exit 1
        fi
        set_path "$2"
        ;;
    --show|-s)
        show_config
        ;;
    --help|-h)
        show_help
        ;;
    "")
        main
        ;;
    *)
        echo "未知参数: $1"
        show_help
        exit 1
        ;;
esac