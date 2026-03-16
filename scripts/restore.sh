#!/bin/zsh
# OpenClaw Self Restore Script v1.1.0
# 还原 OpenClaw 备份
#
# 还原策略：
# - 核心数据：直接还原（配置、记忆、技能）
# - 谨慎数据：需 --include-caution 参数（对话历史、设备配对等）
#
# 备份路径通过环境变量 OPENCLAW_BACKUP_PATH 配置

# 确保 PATH 包含基本命令（追加而非覆盖）
export PATH="$PATH:/usr/bin:/bin:/usr/local/bin"

set -e

# ==================== 配置 ====================
OPENCLAW_DIR="$HOME/.openclaw"
AGENTS_SKILLS_DIR="$HOME/.agents/skills"
# 优先使用环境变量，否则使用默认路径
BACKUP_BASE="${OPENCLAW_BACKUP_PATH:-$HOME/backup/openclaw_bak}"
TEMP_DIR=""

# 获取当前 OpenClaw 版本
get_openclaw_version() {
    openclaw --version 2>/dev/null | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1 || echo "unknown"
}

# 日志
log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1"
}

error() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] ❌ 错误: $1" >&2
}

warn() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] ⚠️  警告: $1" >&2
}

# 清理
cleanup() {
    if [ -n "$TEMP_DIR" ] && [ -d "$TEMP_DIR" ]; then
        rm -rf "$TEMP_DIR"
    fi
}

# 使用说明
usage() {
    cat << EOF
OpenClaw Self Restore v1.1.0

用法: restore.sh [选项] [备份文件]

选项:
  --list              列出可用备份（当前版本）
  --list-all          列出所有版本的备份
  --include-caution   还原谨慎数据（对话历史、设备配对等）
  --help              显示帮助信息

示例:
  restore.sh --list                          # 列出当前版本的可用备份
  restore.sh --list-all                      # 列出所有版本的备份
  restore.sh OpenClaw_2026031311_2026.3.2.zip    # 还原核心数据
  restore.sh --include-caution OpenClaw_xxx.zip  # 还原核心数据 + 对话历史

备份路径:
  使用环境变量 OPENCLAW_BACKUP_PATH 指定
  运行 scripts/setup.sh 进行配置

还原内容:
  核心数据（默认还原）:
    - 配置文件 (openclaw.json)
    - 记忆系统 (workspace/memory/, MEMORY.md)
    - 技能 (workspace/skills/, ~/.agents/skills/)
    - 身份认证 (identity/)
    - API凭证 (credentials/)
    - 定时任务 (cron/)

  谨慎数据（需要 --include-caution）:
    - 对话历史 (agents/main/sessions/)
    - 内存数据库 (memory/main.sqlite)
    - 设备配对 (devices/paired.json)
EOF
}

# 列出备份
list_backups() {
    local show_all="$1"
    local current_version=$(get_openclaw_version)
    
    echo ""
    log "当前 OpenClaw 版本: $current_version"
    echo ""
    
    if [ ! -d "$BACKUP_BASE" ] || [ -z "$(ls -A $BACKUP_BASE/*.zip 2>/dev/null)" ]; then
        echo "没有找到备份文件"
        return 0
    fi
    
    printf "%-45s %-12s %-8s %-16s\n" "文件名" "版本" "大小" "创建时间"
    printf "%-45s %-12s %-8s %-16s\n" "─────" "────" "────" "────────"
    
    for file in $(ls -t "$BACKUP_BASE"/*.zip 2>/dev/null); do
        [ -f "$file" ] || continue
        
        local filename=$(basename "$file")
        local version=$(echo "$filename" | sed -E 's/.*_([0-9]+\.[0-9]+\.[0-9]+)\.zip$/\1/')
        
        if [ "$show_all" != "all" ] && [ "$version" != "$current_version" ]; then
            continue
        fi
        
        local size=$(du -h "$file" | cut -f1)
        local mtime=$(stat -f "%Sm" -t "%Y-%m-%d %H:%M" "$file" 2>/dev/null || stat -c "%y" "$file" 2>/dev/null | cut -d'.' -f1)
        
        local marker=""
        [ "$version" = "$current_version" ] && marker=" *"
        
        printf "%-45s %-12s %-8s %-16s%s\n" "$filename" "$version" "$size" "$mtime" "$marker"
    done
    
    echo ""
    echo " * = 当前版本匹配"
}

# 验证备份文件
verify_backup() {
    local backup_file="$1"
    
    log "验证备份文件完整性..."
    
    if ! unzip -tq "$backup_file" >/dev/null 2>&1; then
        error "备份文件损坏或不完整"
        return 1
    fi
    
    log "备份文件验证通过"
    return 0
}

# 解压备份
extract_backup() {
    local backup_file="$1"
    
    TEMP_DIR=$(mktemp -d)
    trap cleanup EXIT
    
    log "解压备份到临时目录..."
    
    unzip -q "$backup_file" -d "$TEMP_DIR"
    
    if [ ! -d "$TEMP_DIR/openclaw_backup" ]; then
        error "备份格式不正确"
        return 1
    fi
    
    # 验证关键文件
    log "验证文件语法..."
    
    local failed=0
    for file in "$TEMP_DIR/openclaw_backup"/*.json "$TEMP_DIR/openclaw_backup"/**/*.json; do
        [ -f "$file" ] || continue
        
        if ! python3 -c "import json; json.load(open('$file'))" 2>/dev/null; then
            error "JSON 语法错误: ${file#$TEMP_DIR/}"
            ((failed++)) || true
        fi
    done
    
    if [ $failed -gt 0 ]; then
        error "$failed 个文件验证失败"
        return 1
    fi
    
    log "文件验证通过"
    return 0
}

# 显示备份信息
show_backup_info() {
    local info_file="$TEMP_DIR/openclaw_backup/BACKUP_INFO.json"
    
    if [ -f "$info_file" ]; then
        echo ""
        log "📋 备份信息:"
        python3 -c "
import json
info = json.load(open('$info_file'))
print(f\"  备份版本: {info.get('openclawVersion', 'unknown')}\")
print(f\"  Agent: {info.get('agentName', 'unknown')}\")
print(f\"  创建时间: {info.get('createdAt', 'unknown')}\")
print(f\"  主机: {info.get('hostname', 'unknown')}\")
sessions = info.get('sessionCount', 0)
if sessions:
    print(f\"  对话会话: {sessions} 个\")
ws = info.get('customWorkspaceSkills', '')
ag = info.get('customAgentsSkills', '')
if ws:
    skills = ws.split(',')
    print(f\"  自定义技能(workspace): {len(skills)} 个\")
if ag:
    skills = ag.split(',')
    print(f\"  自定义技能(agents): {len(skills)} 个\")
if info.get('hasCautionData'):
    print('  [包含谨慎数据: 对话历史、内存数据库、设备配对]')
" 2>/dev/null || cat "$info_file"
    fi
}

# 执行还原
do_restore() {
    local backup_file="$1"
    local include_caution="$2"
    local backup_name=$(basename "$backup_file" .zip)
    local backup_version=$(echo "$backup_name" | sed -E 's/.*_([0-9]+\.[0-9]+\.[0-9]+)$/\1/')
    local current_version=$(get_openclaw_version)
    
    echo ""
    log "备份版本: $backup_version"
    log "当前版本: $current_version"
    
    # 版本检查
    if [ "$backup_version" != "$current_version" ]; then
        echo ""
        warn "备份版本 ($backup_version) 与当前版本 ($current_version) 不一致！"
        warn "还原可能导致兼容性问题。"
        echo ""
        read -p "是否继续? [y/N] " confirm
        if [[ ! "$confirm" =~ ^[Yy]$ ]]; then
            log "已取消还原"
            exit 0
        fi
    fi
    
    # 显示备份信息
    show_backup_info
    
    # 检查谨慎数据
    local caution_dir="$TEMP_DIR/openclaw_backup/.caution_data"
    if [ -d "$caution_dir" ] && [ "$include_caution" != "true" ]; then
        echo ""
        log "检测到谨慎数据："
        [ -d "$caution_dir/agents" ] && log "  - agents/ (对话历史)"
        [ -d "$caution_dir/memory" ] && log "  - memory/ (内存数据库)"
        [ -d "$caution_dir/devices" ] && log "  - devices/ (设备配对)"
        [ -d "$caution_dir/subagents" ] && log "  - subagents/ (子Agent记录)"
        echo ""
        warn "对话历史等谨慎数据需要单独确认还原。"
        read -p "是否还原谨慎数据（包括对话历史）? [y/N] " confirm_caution
        if [[ "$confirm_caution" =~ ^[Yy]$ ]]; then
            include_caution="true"
        fi
    fi
    
    # 备份当前配置
    if [ -d "$OPENCLAW_DIR" ]; then
        local backup_suffix=".bak.$(date +%Y%m%d%H%M%S)"
        echo ""
        log "备份当前配置到: ${OPENCLAW_DIR}${backup_suffix}"
        mv "$OPENCLAW_DIR" "${OPENCLAW_DIR}${backup_suffix}"
    fi
    
    # 还原核心数据
    echo ""
    log "📦 还原核心数据..."
    mkdir -p "$OPENCLAW_DIR"
    
    local src_dir="$TEMP_DIR/openclaw_backup"
    
    # 主配置
    if [ -f "$src_dir/openclaw.json" ]; then
        cp "$src_dir/openclaw.json" "$OPENCLAW_DIR/"
        log "  ✓ openclaw.json"
    fi
    
    # workspace
    if [ -d "$src_dir/workspace" ]; then
        cp -r "$src_dir/workspace" "$OPENCLAW_DIR/"
        log "  ✓ workspace/ (记忆、技能)"
    fi
    
    # EvoMap 节点 ID
    if [ -f "$src_dir/workspace/.evomap_node_id" ]; then
        cp "$src_dir/workspace/.evomap_node_id" "$OPENCLAW_DIR/workspace/"
        log "  ✓ .evomap_node_id"
    fi
    
    # cron
    if [ -d "$src_dir/cron" ]; then
        mkdir -p "$OPENCLAW_DIR/cron"
        cp "$src_dir/cron/jobs.json" "$OPENCLAW_DIR/cron/" 2>/dev/null || true
        log "  ✓ cron/"
    fi
    
    # identity
    if [ -d "$src_dir/identity" ]; then
        cp -r "$src_dir/identity" "$OPENCLAW_DIR/"
        log "  ✓ identity/"
    fi
    
    # credentials
    if [ -d "$src_dir/credentials" ]; then
        cp -r "$src_dir/credentials" "$OPENCLAW_DIR/"
        log "  ✓ credentials/"
    fi
    
    # agents_skills
    if [ -d "$src_dir/agents_skills" ]; then
        mkdir -p "$AGENTS_SKILLS_DIR"
        cp -r "$src_dir/agents_skills/"* "$AGENTS_SKILLS_DIR/" 2>/dev/null || true
        log "  ✓ agents_skills/ (已安装技能)"
    fi
    
    # 谨慎数据（可选）
    if [ "$include_caution" = "true" ] && [ -d "$caution_dir" ]; then
        echo ""
        log "💬 还原对话和记忆数据..."
        
        # 对话历史
        if [ -d "$caution_dir/agents" ]; then
            mkdir -p "$OPENCLAW_DIR/agents/main/sessions"
            cp -r "$caution_dir/agents/main/"* "$OPENCLAW_DIR/agents/main/sessions/" 2>/dev/null || true
            local session_count=$(ls "$OPENCLAW_DIR/agents/main/sessions"/*.jsonl 2>/dev/null | wc -l | tr -d ' ')
            log "  ✓ agents/main/sessions/ ($session_count 个会话)"
        fi
        
        # 内存数据库
        if [ -d "$caution_dir/memory" ]; then
            mkdir -p "$OPENCLAW_DIR/memory"
            cp -r "$caution_dir/memory/"* "$OPENCLAW_DIR/memory/" 2>/dev/null || true
            log "  ✓ memory/"
        fi
        
        # 设备配对
        if [ -d "$caution_dir/devices" ]; then
            cp -r "$caution_dir/devices" "$OPENCLAW_DIR/" 2>/dev/null || true
            log "  ✓ devices/"
        fi
        
        # 子Agent
        if [ -d "$caution_dir/subagents" ]; then
            cp -r "$caution_dir/subagents" "$OPENCLAW_DIR/" 2>/dev/null || true
            log "  ✓ subagents/"
        fi
    fi
    
    # 删除备份信息文件
    rm -f "$OPENCLAW_DIR/BACKUP_INFO.json"
    
    log "文件还原完成"
    
    # 提示需要重新安装的内容
    echo ""
    echo "════════════════════════════════════════════════════════════"
    log "⚠️  注意：以下内容需要手动处理："
    log "  - extensions/ (插件需要重新安装)"
    log "  - ClawdHub 技能需要重新安装: clawhub install <skill>"
    log "  - 配对的设备可能需要重新配对"
    echo "════════════════════════════════════════════════════════════"
    echo ""
    
    # 执行修复和重启
    log "执行 openclaw doctor --fix..."
    openclaw doctor --fix 2>&1 || warn "doctor 修复有警告"
    
    log "重启 Gateway..."
    openclaw gateway restart 2>&1 || warn "Gateway 重启可能失败，请手动重启"
    
    echo ""
    log "✅ 还原完成！"
}

# 主函数
main() {
    local backup_file=""
    local show_all=""
    local include_caution=""
    
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --list)
                list_backups ""
                exit 0
                ;;
            --list-all)
                list_backups "all"
                exit 0
                ;;
            --include-caution)
                include_caution="true"
                shift
                ;;
            --help|-h)
                usage
                exit 0
                ;;
            *.zip)
                backup_file="$1"
                shift
                ;;
            *)
                error "未知参数: $1"
                usage
                exit 1
                ;;
        esac
    done
    
    if [ -z "$backup_file" ]; then
        echo "请指定要还原的备份文件："
        list_backups ""
        echo ""
        echo "用法: restore.sh <备份文件名>"
        echo "      restore.sh --include-caution <备份文件名>  (包含对话历史)"
        exit 1
    fi
    
    # 检查备份文件
    if [[ "$backup_file" != /* ]]; then
        if [ -f "$BACKUP_BASE/$backup_file" ]; then
            backup_file="$BACKUP_BASE/$backup_file"
        elif [ ! -f "$backup_file" ]; then
            error "找不到备份文件: $backup_file"
            exit 1
        fi
    fi
    
    echo ""
    echo "════════════════════════════════════════════════════════════"
    echo "  OpenClaw Self Restore v1.1.0"
    echo "════════════════════════════════════════════════════════════"
    echo ""
    log "开始还原流程..."
    log "备份文件: $backup_file"
    
    if ! verify_backup "$backup_file"; then
        exit 1
    fi
    
    if ! extract_backup "$backup_file"; then
        exit 1
    fi
    
    echo ""
    log "准备还原到: $OPENCLAW_DIR"
    read -p "确认继续? [y/N] " confirm
    
    if [[ "$confirm" =~ ^[Yy]$ ]]; then
        do_restore "$backup_file" "$include_caution"
    else
        log "已取消还原"
        exit 0
    fi
}

main "$@"