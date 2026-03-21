#!/bin/zsh
# OpenClaw Self Backup Script v1.3.1
# 完整备份 OpenClaw 实例：配置、对话、记忆、技能
#
# 确保全新环境恢复时不丢失：
# - 对话历史（agents/main/sessions/）
# - 记忆系统（workspace/memory/, memory/main.sqlite）
# - 技能（workspace/skills/, ~/.agents/skills/）
#
# 备份路径通过环境变量 OPENCLAW_BACKUP_PATH 配置
# 运行 scripts/setup.sh 进行初始配置

# 确保 PATH 包含基本命令（追加而非覆盖）
export PATH="$PATH:/usr/bin:/bin:/usr/local/bin"

set -e

# ==================== 配置 ====================
OPENCLAW_DIR="$HOME/.openclaw"
AGENTS_SKILLS_DIR="$HOME/.agents/skills"
WORKSPACE_DIR="$OPENCLAW_DIR/workspace"
# 优先使用环境变量，否则使用默认路径
BACKUP_BASE="${OPENCLAW_BACKUP_PATH:-$HOME/backup/openclaw_bak}"
LOCK_FILE="/tmp/openclaw_backup.lock"
RETENTION_HOURS=36

# ClawHub 下载 API
CLAWHUB_DOWNLOAD_API="https://wry-manatee-359.convex.site/api/v1/download"

# 统计变量
STAT_FILES=0
STAT_SIZE=""

# 获取当前 OpenClaw 版本
get_openclaw_version() {
    local version=$(openclaw --version 2>/dev/null | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1 | tr -d '\n\r')
    echo "${version:-unknown}"
}

# 获取 agent 昵称
get_agent_name() {
    local name="OpenClaw"
    if [ -f "$OPENCLAW_DIR/identity/agent.json" ]; then
        name=$(python3 -c "import json; print(json.load(open('$OPENCLAW_DIR/identity/agent.json')).get('name', 'OpenClaw'))" 2>/dev/null || echo "OpenClaw")
    fi
    echo "$name" | tr ' ' '_' | tr -cd '[:alnum:]_'
}

# 日志
log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1"
}

# 清理
cleanup() {
    rm -f "$LOCK_FILE"
    [ -n "$TEMP_DIR" ] && [ -d "$TEMP_DIR" ] && rm -rf "$TEMP_DIR"
}

# 检查锁
acquire_lock() {
    if [ -f "$LOCK_FILE" ]; then
        local pid=$(cat "$LOCK_FILE" 2>/dev/null)
        if [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null; then
            log "备份正在执行中 (PID: $pid)，跳过"
            return 1
        fi
        rm -f "$LOCK_FILE"
    fi
    echo $$ > "$LOCK_FILE"
    trap cleanup EXIT
    return 0
}

# 检查 JSON 文件完整性
verify_json() {
    local file="$1"
    [ ! -f "$file" ] && return 1
    python3 -c "import json; json.load(open('$file'))" 2>/dev/null || return 1
    return 0
}

# 统计文件数
count_files() {
    local dir="$1"
    find "$dir" -type f 2>/dev/null | wc -l | tr -d ' '
}

# 生成技能清单
generate_skills_manifest() {
    local manifest_file="$1"
    local clawhub_skills="[]"
    local local_workspace_skills="[]"
    local local_agents_skills="[]"
    
    # 读取 ClawHub lock.json
    local lock_file="$WORKSPACE_DIR/.clawhub/lock.json"
    if [ -f "$lock_file" ]; then
        clawhub_skills=$(python3 -c "
import json
try:
    lock = json.load(open('$lock_file'))
    skills = lock.get('skills', {})
    result = []
    for slug, info in skills.items():
        result.append({
            'slug': slug,
            'version': info.get('version', 'latest'),
            'downloadUrl': 'https://wry-manatee-359.convex.site/api/v1/download?slug=' + slug
        })
    print(json.dumps(result))
except:
    print('[]')
" 2>/dev/null || echo "[]")
    fi
    
    # 扫描 workspace/skills 中的本地技能（非 ClawHub 安装的）
    if [ -d "$WORKSPACE_DIR/skills" ]; then
        local_ws_list="[]"
        for skill_dir in "$WORKSPACE_DIR/skills"/*/; do
            [ -d "$skill_dir" ] || continue
            local skill_name=$(basename "$skill_dir")
            # 跳过 ClawHub 安装的技能
            if [ -d "$skill_dir/.clawhub" ]; then
                continue
            fi
            # 这是本地技能
            local_ws_list=$(python3 -c "
import json
skills = json.loads('$local_ws_list')
skills.append({'name': '$skill_name', 'source': 'local', 'path': 'workspace/skills/$skill_name'})
print(json.dumps(skills))
" 2>/dev/null || echo "$local_ws_list")
        done
        local_workspace_skills="$local_ws_list"
    fi
    
    # 扫描 ~/.agents/skills 中的本地技能（非 ClawHub 安装的）
    if [ -d "$AGENTS_SKILLS_DIR" ]; then
        local_ag_list="[]"
        for skill_dir in "$AGENTS_SKILLS_DIR"/*/; do
            [ -d "$skill_dir" ] || continue
            local skill_name=$(basename "$skill_dir")
            # 跳过 ClawHub 安装的技能
            if [ -d "$skill_dir/.clawhub" ]; then
                continue
            fi
            # 这是本地技能
            local_ag_list=$(python3 -c "
import json
skills = json.loads('$local_ag_list')
skills.append({'name': '$skill_name', 'source': 'local', 'path': '.agents/skills/$skill_name'})
print(json.dumps(skills))
" 2>/dev/null || echo "$local_ag_list")
        done
        local_agents_skills="$local_ag_list"
    fi
    
    # 生成清单
    python3 -c "
import json
manifest = {
    'version': '1.0.0',
    'generatedAt': '$(date -u +"%Y-%m-%dT%H:%M:%SZ")',
    'clawhub': json.loads('$clawhub_skills'),
    'localWorkspace': json.loads('$local_workspace_skills'),
    'localAgents': json.loads('$local_agents_skills'),
    'restoreCommands': {
        'clawhub': 'curl -sL \"\$CLAWHUB_DOWNLOAD_API?slug=<slug>\" -o <slug>.zip && unzip <slug>.zip -d ~/.openclaw/workspace/skills/<slug> && clawhub install ~/.openclaw/workspace/skills/<slug>',
        'local': '手动恢复：需要从备份或其他来源复制技能目录'
    }
}
print(json.dumps(manifest, indent=2))
" > "$manifest_file" 2>/dev/null
}

# 执行备份
do_backup() {
    local version=$(get_openclaw_version)
    local agent_name=$(get_agent_name)
    local timestamp=$(date +"%Y%m%d%H")
    local backup_name="${agent_name}_${timestamp}_${version}"
    local backup_path="${BACKUP_BASE}/${backup_name}.zip"
    
    # 检查是否已有同版本备份
    local existing_same_hour=$(ls "$BACKUP_BASE"/${agent_name}_${timestamp}_${version}.zip 2>/dev/null | head -1)
    if [ -n "$existing_same_hour" ]; then
        log "同小时已有备份: $(basename "$existing_same_hour")，覆盖..."
        rm -f "$existing_same_hour"
    fi
    
    TEMP_DIR=$(mktemp -d)
    local staging_dir="$TEMP_DIR/openclaw_backup"
    mkdir -p "$staging_dir"
    
    log "开始备份 OpenClaw..."
    log "版本: $version"
    log "备份路径: $BACKUP_BASE"
    log "目标: $backup_path"
    echo ""
    
    # ==================== 核心数据 ====================
    log "📦 备份核心数据..."
    
    # 主配置
    if [ -f "$OPENCLAW_DIR/openclaw.json" ]; then
        cp "$OPENCLAW_DIR/openclaw.json" "$staging_dir/"
        log "  ✓ openclaw.json"
    fi
    
    # workspace 目录
    if [ -d "$OPENCLAW_DIR/workspace" ]; then
        mkdir -p "$staging_dir/workspace"
        
        # 复制 workspace 根目录文件（记忆、配置）
        local workspace_files=0
        for file in "$OPENCLAW_DIR/workspace"/*; do
            if [ -f "$file" ]; then
                cp "$file" "$staging_dir/workspace/"
                ((workspace_files++)) || true
            fi
        done
        
        # 复制 EvoMap 节点 ID
        if [ -f "$OPENCLAW_DIR/workspace/.evomap_node_id" ]; then
            cp "$OPENCLAW_DIR/workspace/.evomap_node_id" "$staging_dir/workspace/"
            log "  ✓ .evomap_node_id"
        fi
        
        # 复制 memory 目录（每日笔记）
        if [ -d "$OPENCLAW_DIR/workspace/memory" ]; then
            cp -r "$OPENCLAW_DIR/workspace/memory" "$staging_dir/workspace/"
            log "  ✓ workspace/memory/ ($(ls "$OPENCLAW_DIR/workspace/memory"/*.md 2>/dev/null | wc -l | tr -d ' ') 笔记)"
        fi
        
        # 清理临时文件
        find "$staging_dir/workspace" -name "*.log" -delete 2>/dev/null || true
        find "$staging_dir/workspace" -name ".DS_Store" -delete 2>/dev/null || true
        
        log "  ✓ workspace/ ($workspace_files 文件)"
    fi
    
    # cron 定时任务
    if [ -f "$OPENCLAW_DIR/cron/jobs.json" ]; then
        mkdir -p "$staging_dir/cron"
        cp "$OPENCLAW_DIR/cron/jobs.json" "$staging_dir/cron/"
        log "  ✓ cron/jobs.json"
    fi
    
    # identity 身份信息
    if [ -d "$OPENCLAW_DIR/identity" ]; then
        cp -r "$OPENCLAW_DIR/identity" "$staging_dir/"
        log "  ✓ identity/"
    fi
    
    # credentials 凭证
    if [ -d "$OPENCLAW_DIR/credentials" ]; then
        cp -r "$OPENCLAW_DIR/credentials" "$staging_dir/"
        log "  ✓ credentials/"
    fi
    
    # ==================== 技能清单 ====================
    log ""
    log "📦 生成技能清单..."
    
    local skills_manifest="$staging_dir/SKILLS_MANIFEST.json"
    if generate_skills_manifest "$skills_manifest"; then
        local clawhub_count=$(python3 -c "import json; print(len(json.load(open('$skills_manifest')).get('clawhub', [])))" 2>/dev/null || echo "0")
        local local_ws_count=$(python3 -c "import json; print(len(json.load(open('$skills_manifest')).get('localWorkspace', [])))" 2>/dev/null || echo "0")
        local local_ag_count=$(python3 -c "import json; print(len(json.load(open('$skills_manifest')).get('localAgents', [])))" 2>/dev/null || echo "0")
        log "  ✓ SKILLS_MANIFEST.json"
        log "    ClawHub 技能: $clawhub_count 个"
        log "    本地技能(workspace): $local_ws_count 个"
        log "    本地技能(agents): $local_ag_count 个"
    fi
    
    # ==================== 谨慎数据（对话、记忆）====================
    log ""
    log "💬 备份对话和记忆数据（谨慎数据）..."
    
    local caution_dir="$staging_dir/.caution_data"
    mkdir -p "$caution_dir"
    
    # 对话历史（重要！）
    if [ -d "$OPENCLAW_DIR/agents/main/sessions" ]; then
        mkdir -p "$caution_dir/agents/main"
        # 只复制有效的 .jsonl 文件（排除 .deleted 和 .reset）
        local session_count=0
        for file in "$OPENCLAW_DIR/agents/main/sessions"/*.jsonl; do
            [ -f "$file" ] || continue
            # 排除 .deleted 和 .reset 文件
            case "$file" in
                *.deleted.*|*.reset.*) continue ;;
            esac
            cp "$file" "$caution_dir/agents/main/"
            ((session_count++)) || true
        done
        log "  ✓ agents/main/sessions/ ($session_count 个会话)"
    fi
    
    # 内存数据库
    if [ -f "$OPENCLAW_DIR/memory/main.sqlite" ]; then
        mkdir -p "$caution_dir/memory"
        cp "$OPENCLAW_DIR/memory/main.sqlite" "$caution_dir/memory/"
        log "  ✓ memory/main.sqlite"
    fi
    
    # 设备配对
    if [ -f "$OPENCLAW_DIR/devices/paired.json" ]; then
        mkdir -p "$caution_dir/devices"
        cp "$OPENCLAW_DIR/devices/paired.json" "$caution_dir/devices/"
        log "  ✓ devices/paired.json"
    fi
    
    # 子Agent记录
    if [ -d "$OPENCLAW_DIR/subagents" ]; then
        cp -r "$OPENCLAW_DIR/subagents" "$caution_dir/"
        log "  ✓ subagents/"
    fi
    
    # ==================== 验证文件完整性 ====================
    log ""
    log "🔍 验证文件完整性..."
    local failed=0
    local checked=0
    
    # 使用 find 避免 glob 模式重复匹配
    while IFS= read -r file; do
        [ -f "$file" ] || continue
        ((checked++)) || true
        if ! verify_json "$file"; then
            log "  ✗ JSON 验证失败: ${file#$staging_dir/}"
            ((failed++)) || true
        fi
    done < <(find "$staging_dir" -name "*.json" -type f)
    
    if [ $failed -gt 0 ]; then
        log "  警告: $failed/$checked 个 JSON 文件验证失败"
    else
        log "  ✓ 所有 JSON 文件验证通过 ($checked 个)"
    fi
    
    # ==================== 创建备份元数据 ====================
    # 统计会话数
    local session_count=0
    [ -d "$caution_dir/agents/main" ] && session_count=$(ls "$caution_dir/agents/main"/*.jsonl 2>/dev/null | wc -l | tr -d ' ')
    
    # 统计技能清单
    local clawhub_count=0
    local local_ws_count=0
    local local_ag_count=0
    if [ -f "$staging_dir/SKILLS_MANIFEST.json" ]; then
        clawhub_count=$(python3 -c "import json; print(len(json.load(open('$staging_dir/SKILLS_MANIFEST.json')).get('clawhub', [])))" 2>/dev/null || echo "0")
        local_ws_count=$(python3 -c "import json; print(len(json.load(open('$staging_dir/SKILLS_MANIFEST.json')).get('localWorkspace', [])))" 2>/dev/null || echo "0")
        local_ag_count=$(python3 -c "import json; print(len(json.load(open('$staging_dir/SKILLS_MANIFEST.json')).get('localAgents', [])))" 2>/dev/null || echo "0")
    fi
    
    cat > "$staging_dir/BACKUP_INFO.json" << EOF
{
    "backupVersion": "1.1.0",
    "backupType": "oc-self-backup",
    "openclawVersion": "$version",
    "agentName": "$agent_name",
    "createdAt": "$(date '+%Y-%m-%dT%H:%M:%S%z')",
    "hostname": "$(hostname)",
    "platform": "$(uname -s)",
    "hasCautionData": true,
    "sessionCount": $session_count,
    "skillsManifest": {
        "clawhub": $clawhub_count,
        "localWorkspace": $local_ws_count,
        "localAgents": $local_ag_count
    },
    "backupContents": {
        "core": ["openclaw.json", "workspace/", "cron/", "identity/", "credentials/", "SKILLS_MANIFEST.json"],
        "caution": ["agents/main/sessions/", "memory/", "devices/", "subagents/"],
        "excluded": ["extensions/", "completions/", "logs/", "browser/", "canvas/", "delivery-queue/"]
    },
    "restoreNotes": {
        "sessions": "对话历史需要 --include-caution 参数恢复",
        "extensions": "插件需要重新安装: openclaw install <plugin>",
        "skills": "技能从 SKILLS_MANIFEST.json 恢复，详见 restore-skills.sh"
    }
}
EOF
    
    # ==================== 打包 ====================
    log ""
    log "📦 打包备份..."
    local temp_zip="${backup_path}.tmp"
    (cd "$TEMP_DIR" && zip -rq "$temp_zip" "openclaw_backup")
    
    # 验证 zip
    if ! unzip -tq "$temp_zip" >/dev/null 2>&1; then
        log "  ✗ 备份包验证失败"
        rm -f "$temp_zip"
        return 1
    fi
    
    # 移动到最终位置
    mv "$temp_zip" "$backup_path"
    
    STAT_SIZE=$(du -h "$backup_path" | cut -f1)
    STAT_FILES=$(count_files "$staging_dir")
    
    log "  ✓ 备份完成: $backup_name.zip"
    log "    大小: $STAT_SIZE | 文件: $STAT_FILES | 会话: $session_count"
    
    # 清理旧备份
    cleanup_old_backups "$version" "$agent_name"
    
    return 0
}

# 清理旧备份
cleanup_old_backups() {
    local current_version="$1"
    local agent_name="$2"
    
    log ""
    log "🧹 清理旧备份..."
    
    mkdir -p "$BACKUP_BASE"
    
    local now=$(date +%s)
    local cutoff=$((now - RETENTION_HOURS * 3600))
    local deleted=0
    local kept=0
    
    # 获取所有备份文件（使用数组）
    local files=($(ls -t "$BACKUP_BASE"/${agent_name}_*.zip 2>/dev/null))
    
    # 先处理非当前版本：保留每个版本的最新一个
    local prev_version=""
    for file in "${files[@]}"; do
        [ -f "$file" ] || continue
        local filename=$(basename "$file")
        local v=$(echo "$filename" | sed -E 's/.*_([0-9]+\.[0-9]+\.[0-9]+)\.zip$/\1/')
        
        if [ "$v" != "$current_version" ]; then
            if [ "$v" != "$prev_version" ]; then
                log "  ✓ 保留: $filename (v$v 最后备份)"
                ((kept++)) || true
                prev_version="$v"
            else
                rm -f "$file"
                log "  ✗ 删除: $filename (v$v 旧备份)"
                ((deleted++)) || true
            fi
        fi
    done
    
    # 再处理当前版本：保留36小时内的
    for file in "${files[@]}"; do
        [ -f "$file" ] || continue
        local filename=$(basename "$file")
        local v=$(echo "$filename" | sed -E 's/.*_([0-9]+\.[0-9]+\.[0-9]+)\.zip$/\1/')
        
        if [ "$v" = "$current_version" ]; then
            local file_time=$(stat -f "%m" "$file" 2>/dev/null || stat -c "%Y" "$file" 2>/dev/null)
            
            if [ "$file_time" -lt "$cutoff" ]; then
                rm -f "$file"
                log "  ✗ 删除: $filename (超过 $RETENTION_HOURS 小时)"
                ((deleted++)) || true
            else
                ((kept++)) || true
            fi
        fi
    done
    
    log "  清理完成: 保留 $kept 个，删除 $deleted 个"
}

# 主函数
main() {
    mkdir -p "$BACKUP_BASE"
    
    if ! acquire_lock; then
        exit 0
    fi
    
    echo ""
    echo "════════════════════════════════════════════════════════════"
    echo "  OpenClaw Self Backup v1.1.0"
    echo "  完整备份：配置 · 对话 · 记忆 · 技能"
    echo "════════════════════════════════════════════════════════════"
    echo ""
    
    if do_backup; then
        echo ""
        log "✅ 备份流程完成"
        echo ""
        echo "════════════════════════════════════════════════════════════"
        exit 0
    else
        echo ""
        log "❌ 备份失败"
        echo ""
        echo "════════════════════════════════════════════════════════════"
        exit 1
    fi
}

main "$@"