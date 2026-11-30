#!/bin/bash
# install.sh —— 安装 chinese-tech-writing 技能到 DeepSeek Harness（macOS / Linux）
#
# 把技能复制到 <DSH 目录>/skills/chinese-tech-writing，
# 并把默认写作规则写入 <DSH 目录>/AGENTS.md。
# 可重复执行；--uninstall 可完整卸载。
#
# 用法：
#   ./install.sh [--force] [--no-default] [--uninstall] [--dsh-home <路径>]

set -euo pipefail

BEGIN_MARKER='<!-- chinese-tech-writing:begin -->'
END_MARKER='<!-- chinese-tech-writing:end -->'

force=0
no_default=0
uninstall=0
dsh_home_override=''

usage() {
    cat <<'EOF'
用法：./install.sh [选项]

选项：
  --force              技能目录已存在时覆盖
  --no-default         只装技能，不写 AGENTS.md
  --uninstall          删除技能，并从 AGENTS.md 移除规则段
  --dsh-home <路径>    安装到指定的 DSH 目录，用于测试或多套环境
  -h, --help           显示本帮助
EOF
}

while [ $# -gt 0 ]; do
    case "$1" in
        --force)        force=1 ;;
        --no-default)   no_default=1 ;;
        --uninstall)    uninstall=1 ;;
        --dsh-home)
            shift
            if [ $# -eq 0 ]; then
                echo '错误：--dsh-home 后面要跟路径。' >&2
                exit 1
            fi
            dsh_home_override="$1"
            ;;
        -h|--help)      usage; exit 0 ;;
        *)
            echo "错误：未知参数 $1" >&2
            usage >&2
            exit 1
            ;;
    esac
    shift
done

resolve_dsh_home() {
    if [ -n "$dsh_home_override" ]; then
        (cd "$dsh_home_override" 2>/dev/null && pwd) || printf '%s\n' "$dsh_home_override"
        return
    fi
    if [ -n "${DSH_HOME:-}" ]; then
        printf '%s\n' "$DSH_HOME"
        return
    fi
    printf '%s\n' "$HOME/.dsh"
}

dsh_home="$(resolve_dsh_home)"
target="$dsh_home/skills/chinese-tech-writing"
agents_file="$dsh_home/AGENTS.md"

# 用一个临时文件重写 AGENTS.md，避免 sed -i 在 macOS 与 GNU 之间的差异。
write_agents() {
    local content="$1"
    mkdir -p "$(dirname "$agents_file")"
    printf '%s' "$content" > "$agents_file"
}

# 删掉所有本技能的规则段（含标记行），返回处理后的文本。
strip_rule_blocks() {
    awk -v begin="$BEGIN_MARKER" -v end="$END_MARKER" '
        index($0, begin) { skipping = 1 }
        !skipping      { print }
        skipping && index($0, end) { skipping = 0 }
    '
}

rule_block() {
    cat <<'EOF'
<!-- chinese-tech-writing:begin -->
## 中文写作默认遵守技术文档规范

写、改、审中文技术文档（README、API 文档、设计文档、教程、发布说明）或中文报告时，语言与格式默认遵守 `chinese-tech-writing` 技能，不需要用户再次提醒。

1. 动笔前先加载技能：调用 skill 工具，name 为 `chinese-tech-writing`。
2. 按技能里的工作流执行；需要细则时读 `references/style-guide.md`，交付前按 `references/checklist.md` 自检。
3. 报告、方案、总结类文档：章节结构按该文体的惯例，语言与格式仍按技能规范。
4. 交付前运行 `scripts/check-style.pl`（用 `perl` 调用，macOS 自带 Perl 即可），把告警数量和修改项写进交付说明。
5. 规范与用户的明确要求冲突时，以用户要求为准，并在交付时说明原因。

不要在每次回复里复述规范条款，直接按其写作；用户没有要求时，也不要主动解释你加载了什么技能。
<!-- chinese-tech-writing:end -->
EOF
}

if [ "$uninstall" -eq 1 ]; then
    if [ -d "$target" ]; then
        rm -rf "$target"
        echo "已删除技能目录：$target"
    else
        echo "技能目录不存在，跳过：$target"
    fi

    if [ -f "$agents_file" ]; then
        if grep -qF "$BEGIN_MARKER" "$agents_file"; then
            cleaned="$(strip_rule_blocks < "$agents_file" | sed -e '/./,$!d' | sed -e ':a' -e '/^\n*$/{$d;N;};/\n$/ba')"
            if [ -z "$(printf '%s' "$cleaned" | tr -d '[:space:]')" ]; then
                rm -f "$agents_file"
                echo "AGENTS.md 已空，已删除：$agents_file"
            else
                printf '%s\n' "$cleaned" > "$agents_file"
                echo "已从 AGENTS.md 移除规则段：$agents_file"
            fi
        else
            echo 'AGENTS.md 中没有本技能的规则段，跳过。'
        fi
    else
        echo 'AGENTS.md 不存在，跳过。'
    fi

    echo ''
    echo '卸载完成。新开一个会话生效。'
    exit 0
fi

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source_dir="$script_dir/chinese-tech-writing"

if [ ! -f "$source_dir/SKILL.md" ]; then
    echo "找不到技能目录：$source_dir" >&2
    echo "请确认 install.sh 和 chinese-tech-writing 文件夹在同一层。" >&2
    exit 1
fi

if [ -d "$target" ] && [ "$force" -eq 0 ]; then
    echo "技能目录已存在：$target"
    echo "确认覆盖请加 --force；想保留自己的修改时，先备份再装。"
    exit 1
fi

mkdir -p "$(dirname "$target")"
[ -d "$target" ] && rm -rf "$target"
cp -R "$source_dir" "$target"
chmod 755 "$target/scripts/check-style.pl" 2>/dev/null || true
chmod 644 "$target/scripts/check-style.ps1" 2>/dev/null || true
echo "已安装技能：$target"

if [ "$no_default" -eq 1 ]; then
    echo '已跳过 AGENTS.md（--no-default）。'
else
    base_text=''
    if [ -f "$agents_file" ]; then
        base_text="$(strip_rule_blocks < "$agents_file" | sed -e 's/[[:space:]]*$//' )"
        # 去掉尾部空行
        base_text="$(printf '%s' "$base_text" | sed -e ':a' -e '/^$/{$d;N;ba' -e '}')"
    fi

    if [ -z "$(printf '%s' "$base_text" | tr -d '[:space:]')" ]; then
        content="$(rule_block)"
    else
        content="$(printf '%s\n\n%s' "$base_text" "$(rule_block)")"
    fi

    write_agents "$content"$'\n'
    echo "已写入默认规则：$agents_file"
fi

echo ''
echo '安装完成。接下来这样验证：'
echo '  1. 新开一个 DSH 会话；'
echo '  2. 问：你现在默认遵守哪些写作规范？'
if [ "$no_default" -eq 1 ]; then
    echo '  3. 应能答出 chinese-tech-writing。这次没写 AGENTS.md，不会默认生效。'
else
    echo '  3. 应该能答出 chinese-tech-writing 和 AGENTS.md 的路径。'
fi
echo ''
echo '卸载：./install.sh --uninstall'
