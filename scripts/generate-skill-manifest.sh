#!/bin/zsh
# OpenClaw Skill Manifest Generator v1.0.0
# 生成技能清单，区分全局技能和 agent 专属技能
# 支持识别 ClawdHub 安装的技能，提供恢复命令

set -e

OPENCLAW_DIR="$HOME/.openclaw"
WORKSPACE_DIR="${OPENCLAW_DIR}/workspace"
SHARED_SKILLS_DIR="${OPENCLAW_DIR}/skills"

# 获取 bundled skills 目录
get_bundled_dir() {
    local npm_root=$(npm root -g 2>/dev/null)
    if [ -n "$npm_root" ] && [ -d "$npm_root/openclaw/skills" ]; then
        echo "$npm_root/openclaw/skills"
        return
    fi
    # 备选：检查 nvm 路径
    local nvm_versions="$HOME/.nvm/versions/node"
    if [ -d "$nvm_versions" ]; then
        for version_dir in "$nvm_versions"/*/lib/node_modules/openclaw/skills; do
            if [ -d "$version_dir" ]; then
                echo "$version_dir"
                return
            fi
        done
    fi
}

# JSON 转义
json_escape() {
    python3 -c "import json,sys; print(json.dumps(sys.stdin.read().strip(), ensure_ascii=False)[1:-1])"
}

# 获取技能信息
get_skill_info() {
    local skill_dir="$1"
    local skill_name=$(basename "$skill_dir")
    local skill_version=""
    local skill_desc=""
    local is_clawhub="false"
    local clawhub_slug=""
    local clawhub_version=""
    
    # 读取 SKILL.md
    if [ -f "$skill_dir/SKILL.md" ]; then
        skill_desc=$(grep "^description:" "$skill_dir/SKILL.md" 2>/dev/null | head -1 | sed 's/description: *//' | sed 's/^"//;s/"$//' | head -c 200 || echo "")
        skill_version=$(grep "^version:" "$skill_dir/SKILL.md" 2>/dev/null | head -1 | sed 's/version: *//' | tr -d ' \r\n' || echo "")
    fi
    
    # 检查是否 ClawdHub 安装
    if [ -d "$skill_dir/.clawhub" ] && [ -f "$skill_dir/.clawhub/origin.json" ]; then
        is_clawhub="true"
        clawhub_slug=$(python3 -c "import json; print(json.load(open('$skill_dir/.clawhub/origin.json')).get('slug', '$skill_name'))" 2>/dev/null || echo "$skill_name")
        clawhub_version=$(python3 -c "import json; print(json.load(open('$skill_dir/.clawhub/origin.json')).get('installedVersion', ''))" 2>/dev/null || echo "")
    fi
    
    # 转义描述文本
    local escaped_desc=$(echo "$skill_desc" | json_escape)
    
    echo "{\"name\":\"$skill_name\",\"version\":\"$skill_version\",\"description\":\"$escaped_desc\",\"isClawhub\":$is_clawhub,\"clawhubSlug\":\"$clawhub_slug\",\"clawhubVersion\":\"$clawhub_version\"}"
}

# 扫描技能目录，输出 JSON 数组
scan_skills_json() {
    local dir="$1"
    
    if [ ! -d "$dir" ]; then
        echo "[]"
        return
    fi
    
    local skills=()
    for skill_dir in "$dir"/*/; do
        [ -d "$skill_dir" ] || continue
        local info=$(get_skill_info "$skill_dir")
        skills+=("$info")
    done
    
    # 输出 JSON 数组
    if [ ${#skills[@]} -eq 0 ]; then
        echo "[]"
    else
        echo "${skills[@]}" | python3 -c "import json,sys; items=[json.loads(x) for x in sys.stdin.read().strip().split('}{') if x]; print(json.dumps(items))"
    fi
}

# 生成完整清单
generate_manifest() {
    local output_file="${1:-}"
    local timestamp=$(date '+%Y-%m-%dT%H:%M:%S%z')
    local openclaw_version=$(openclaw --version 2>/dev/null | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1 || echo "unknown")
    local bundled_dir=$(get_bundled_dir)
    
    # 使用 Python 生成 JSON
    python3 << PYEOF
import json
import os

manifest = {
    "generatedAt": "$timestamp",
    "openclawVersion": "$openclaw_version",
    "skills": {
        "agentExclusive": [],
        "globalShared": [],
        "bundled": []
    },
    "installCommands": {
        "clawhub": "clawhub install <slug>",
        "clawhubAll": "clawhub install <slug1> <slug2> ...",
        "local": "复制技能文件夹到对应目录",
        "restore": "从备份还原后，运行 restore.sh --skills-only"
    },
    "directories": {
        "agentExclusive": "$WORKSPACE_DIR/skills",
        "globalShared": "$SHARED_SKILLS_DIR",
        "bundled": "$bundled_dir"
    },
    "summary": {
        "totalAgentExclusive": 0,
        "totalGlobalShared": 0,
        "clawhubAgentExclusive": 0,
        "clawhubGlobalShared": 0,
        "localAgentExclusive": 0,
        "localGlobalShared": 0
    }
}

def scan_skills(directory, skill_type):
    skills = []
    if not os.path.isdir(directory):
        return skills
    
    for item in sorted(os.listdir(directory)):
        skill_path = os.path.join(directory, item)
        if not os.path.isdir(skill_path):
            continue
        
        skill_info = {
            "name": item,
            "type": skill_type,
            "location": os.path.join(directory, item),
            "version": "",
            "description": "",
            "isClawhub": False,
            "clawhubSlug": "",
            "clawhubVersion": ""
        }
        
        # 读取 SKILL.md
        skill_md = os.path.join(skill_path, "SKILL.md")
        if os.path.isfile(skill_md):
            try:
                with open(skill_md, 'r', encoding='utf-8') as f:
                    content = f.read()
                    # 提取 description
                    for line in content.split('\n'):
                        if line.startswith('description:'):
                            desc = line.replace('description:', '', 1).strip()
                            if desc.startswith('"') and desc.endswith('"'):
                                desc = desc[1:-1]
                            skill_info['description'] = desc[:200]
                            break
                    # 提取 version
                    for line in content.split('\n'):
                        if line.startswith('version:'):
                            skill_info['version'] = line.replace('version:', '', 1).strip()
                            break
            except:
                pass
        
        # 检查 ClawHub
        clawhub_origin = os.path.join(skill_path, ".clawhub", "origin.json")
        if os.path.isfile(clawhub_origin):
            skill_info['isClawhub'] = True
            try:
                with open(clawhub_origin, 'r') as f:
                    origin = json.load(f)
                    skill_info['clawhubSlug'] = origin.get('slug', item)
                    skill_info['clawhubVersion'] = origin.get('installedVersion', '')
            except:
                skill_info['clawhubSlug'] = item
        
        skills.append(skill_info)
    
    return skills

# 扫描技能
ws_skills = scan_skills("$WORKSPACE_DIR/skills", "agent-exclusive")
sh_skills = scan_skills("$SHARED_SKILLS_DIR", "global-shared")

# 填充清单
for skill in ws_skills:
    manifest["skills"]["agentExclusive"].append(skill)
    manifest["summary"]["totalAgentExclusive"] += 1
    if skill["isClawhub"]:
        manifest["summary"]["clawhubAgentExclusive"] += 1
    else:
        manifest["summary"]["localAgentExclusive"] += 1

for skill in sh_skills:
    manifest["skills"]["globalShared"].append(skill)
    manifest["summary"]["totalGlobalShared"] += 1
    if skill["isClawhub"]:
        manifest["summary"]["clawhubGlobalShared"] += 1
    else:
        manifest["summary"]["localGlobalShared"] += 1

# 输出
print(json.dumps(manifest, ensure_ascii=False, indent=2))
PYEOF
}

# 生成恢复命令列表
generate_restore_commands() {
    local output_file="${1:-/dev/stdout}"
    
    echo "# 技能恢复命令"
    echo "# 生成时间: $(date '+%Y-%m-%d %H:%M:%S')"
    echo ""
    
    # Agent 专属 ClawdHub 技能
    if [ -d "$WORKSPACE_DIR/skills" ]; then
        local clawhub_skills=""
        for skill_dir in "$WORKSPACE_DIR/skills"/*/; do
            [ -d "$skill_dir" ] || continue
            if [ -d "$skill_dir/.clawhub" ] && [ -f "$skill_dir/.clawhub/origin.json" ]; then
                local slug=$(python3 -c "import json; print(json.load(open('$skill_dir/.clawhub/origin.json')).get('slug', ''))" 2>/dev/null)
                [ -n "$slug" ] && clawhub_skills="$clawhub_skills $slug"
            fi
        done
        if [ -n "$clawhub_skills" ]; then
            echo "# Agent 专属 ClawdHub 技能 (安装到 $WORKSPACE_DIR/skills)"
            echo "cd $WORKSPACE_DIR"
            echo "clawhub install$clawhub_skills"
            echo ""
        fi
    fi
    
    # 全局共享 ClawdHub 技能
    if [ -d "$SHARED_SKILLS_DIR" ]; then
        local clawhub_skills=""
        for skill_dir in "$SHARED_SKILLS_DIR"/*/; do
            [ -d "$skill_dir" ] || continue
            if [ -d "$skill_dir/.clawhub" ] && [ -f "$skill_dir/.clawhub/origin.json" ]; then
                local slug=$(python3 -c "import json; print(json.load(open('$skill_dir/.clawhub/origin.json')).get('slug', ''))" 2>/dev/null)
                [ -n "$slug" ] && clawhub_skills="$clawhub_skills $slug"
            fi
        done
        if [ -n "$clawhub_skills" ]; then
            echo "# 全局共享 ClawdHub 技能 (安装到 $SHARED_SKILLS_DIR)"
            echo "cd $SHARED_SKILLS_DIR"
            echo "clawhub install$clawhub_skills"
            echo ""
        fi
    fi
    
    # 本地技能提示
    echo "# 本地自定义技能需要从备份中复制"
    echo "# Agent 专属: 复制到 $WORKSPACE_DIR/skills/"
    echo "# 全局共享: 复制到 $SHARED_SKILLS_DIR/"
}

# 主函数
main() {
    local mode="${1:-manifest}"
    local output="${2:-/dev/stdout}"
    
    case "$mode" in
        manifest)
            generate_manifest "$output"
            ;;
        restore-commands)
            generate_restore_commands "$output"
            ;;
        *)
            echo "用法: $0 [manifest|restore-commands] [output_file]" >&2
            exit 1
            ;;
    esac
}

main "$@"