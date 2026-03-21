#!/bin/zsh
# OpenClaw Skills Restore Script v1.3.1
# 从 SKILLS_MANIFEST.json 恢复技能
#
# 用法:
#   restore-skills.sh <manifest_file>
#   restore-skills.sh --dry-run <manifest_file>

set -e

# ==================== 配置 ====================
WORKSPACE_SKILLS_DIR="$HOME/.openclaw/workspace/skills"
AGENTS_SKILLS_DIR="$HOME/.agents/skills"
CLAWHUB_DOWNLOAD_API="https://wry-manatee-359.convex.site/api/v1/download"
TEMP_DIR=""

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

# 使用说明
usage() {
    cat << EOF
OpenClaw Skills Restore v1.3.1

用法: restore-skills.sh [选项] <manifest_file>

选项:
  --dry-run         仅显示将要执行的命令，不实际执行
  --help            显示帮助信息

示例:
  restore-skills.sh SKILLS_MANIFEST.json
  restore-skills.sh --dry-run SKILLS_MANIFEST.json

说明:
  此脚本从 SKILLS_MANIFEST.json 读取技能清单并恢复：
  
  1. ClawHub 技能：从下载 API 获取 zip 并安装
  2. 本地技能：提示需要手动处理（因为没有远程源）
EOF
}

# 清理
cleanup() {
    if [ -n "$TEMP_DIR" ] && [ -d "$TEMP_DIR" ]; then
        rm -rf "$TEMP_DIR"
    fi
}

# 下载 ClawHub 技能
download_clawhub_skill() {
    local slug="$1"
    local version="$2"
    local target_dir="$3"
    
    log "下载 ClawHub 技能: $slug@$version"
    
    TEMP_DIR=$(mktemp -d)
    local zip_file="$TEMP_DIR/${slug}.zip"
    
    # 下载
    if ! curl -sL "${CLAWHUB_DOWNLOAD_API}?slug=${slug}" -o "$zip_file"; then
        error "下载失败: $slug"
        return 1
    fi
    
    # 检查 zip
    if ! unzip -tq "$zip_file" >/dev/null 2>&1; then
        error "下载的文件不是有效的 zip: $slug"
        return 1
    fi
    
    # 解压
    mkdir -p "$target_dir"
    unzip -q "$zip_file" -d "$target_dir"
    
    # 安装
    if clawhub install "$target_dir" --force 2>/dev/null; then
        log "  ✓ 安装成功: $slug"
    else
        log "  ✓ 解压成功: $slug (跳过 clawhub install)"
    fi
    
    rm -rf "$TEMP_DIR"
    TEMP_DIR=""
    return 0
}

# 主函数
main() {
    local manifest_file=""
    local dry_run="false"
    
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --dry-run)
                dry_run="true"
                shift
                ;;
            --help|-h)
                usage
                exit 0
                ;;
            *.json)
                manifest_file="$1"
                shift
                ;;
            *)
                error "未知参数: $1"
                usage
                exit 1
                ;;
        esac
    done
    
    if [ -z "$manifest_file" ]; then
        error "请指定技能清单文件"
        usage
        exit 1
    fi
    
    if [ ! -f "$manifest_file" ]; then
        error "找不到清单文件: $manifest_file"
        exit 1
    fi
    
    echo ""
    echo "════════════════════════════════════════════════════════════"
    echo "  OpenClaw Skills Restore v1.3.1"
    echo "════════════════════════════════════════════════════════════"
    echo ""
    
    # 解析清单
    local clawhub_skills=$(python3 -c "import json; print(json.dumps(json.load(open('$manifest_file')).get('clawhub', [])))" 2>/dev/null)
    local local_ws_skills=$(python3 -c "import json; print(json.dumps(json.load(open('$manifest_file')).get('localWorkspace', [])))" 2>/dev/null)
    local local_ag_skills=$(python3 -c "import json; print(json.dumps(json.load(open('$manifest_file')).get('localAgents', [])))" 2>/dev/null)
    
    local clawhub_count=$(python3 -c "import json; print(len(json.loads('$clawhub_skills')))" 2>/dev/null || echo "0")
    local local_ws_count=$(python3 -c "import json; print(len(json.loads('$local_ws_skills')))" 2>/dev/null || echo "0")
    local local_ag_count=$(python3 -c "import json; print(len(json.loads('$local_ag_skills')))" 2>/dev/null || echo "0")
    
    log "清单文件: $manifest_file"
    log "ClawHub 技能: $clawhub_count 个"
    log "本地技能(workspace): $local_ws_count 个"
    log "本地技能(agents): $local_ag_count 个"
    echo ""
    
    # ========== 恢复 ClawHub 技能 ==========
    if [ "$clawhub_count" -gt 0 ]; then
        log "📦 恢复 ClawHub 技能..."
        
        python3 -c "
import json
import sys
skills = json.loads('$clawhub_skills')
for s in skills:
    print(f\"{s['slug']}|{s.get('version', 'latest')}\")
" | while IFS='|' read slug version; do
            if [ "$dry_run" = "true" ]; then
                echo "  [DRY-RUN] curl -sL \"${CLAWHUB_DOWNLOAD_API}?slug=${slug}\" -o ${slug}.zip"
                echo "  [DRY-RUN] unzip ${slug}.zip -d $WORKSPACE_SKILLS_DIR/${slug}"
            else
                download_clawhub_skill "$slug" "$version" "$WORKSPACE_SKILLS_DIR/${slug}" || warn "技能恢复失败: $slug"
            fi
        done
    fi
    
    # ========== 本地技能提示 ==========
    if [ "$local_ws_count" -gt 0 ] || [ "$local_ag_count" -gt 0 ]; then
        echo ""
        log "⚠️  本地技能需要手动恢复："
        
        if [ "$local_ws_count" -gt 0 ]; then
            echo ""
            echo "  workspace/skills/:"
            python3 -c "
import json
skills = json.loads('$local_ws_skills')
for s in skills:
    print(f\"    - {s['name']}\")
"
        fi
        
        if [ "$local_ag_count" -gt 0 ]; then
            echo ""
            echo "  ~/.agents/skills/:"
            python3 -c "
import json
skills = json.loads('$local_ag_skills')
for s in skills:
    print(f\"    - {s['name']}\")
"
        fi
        
        echo ""
        warn "这些技能没有远程源，请从备份或其他位置手动恢复"
    fi
    
    echo ""
    echo "════════════════════════════════════════════════════════════"
    log "✅ 技能恢复流程完成"
    echo "════════════════════════════════════════════════════════════"
}

trap cleanup EXIT
main "$@"