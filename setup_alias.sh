#!/bin/bash
# 用法: bash setup_alias.sh
# 功能: 自动配置 build、push、newkb、newsplit 别名
# 兼容: GitHub Codespaces (Linux/bash) 和 macOS 本地 (zsh/bash)

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# ============================================================
# 跨平台兼容函数
# ============================================================
sedi() {
    if [[ "$OSTYPE" == "darwin"* ]]; then
        sed -i '' "$@"
    else
        sed -i "$@"
    fi
}

# 根据当前 shell 选择配置文件
if [[ "$SHELL" == *"zsh"* ]]; then
    RC_FILE="$HOME/.zshrc"
else
    RC_FILE="$HOME/.bashrc"
fi

echo "🔧 当前 shell : $SHELL"
echo "📝 配置文件   : $RC_FILE"
echo "📂 脚本目录   : $SCRIPT_DIR"

if [ ! -d "$SCRIPT_DIR" ]; then
    echo "❌ 脚本目录不存在: $SCRIPT_DIR"
    exit 1
fi

# 清理旧配置
sedi '/# ===== ZMK-Studio aliases/d' "$RC_FILE" 2>/dev/null
sedi '/alias build=/d' "$RC_FILE" 2>/dev/null
sedi '/alias push=/d' "$RC_FILE" 2>/dev/null
sedi '/alias newkb=/d' "$RC_FILE" 2>/dev/null
sedi '/alias newsplit=/d' "$RC_FILE" 2>/dev/null
sedi '/# ===== end =====/d' "$RC_FILE" 2>/dev/null
sedi '/export PATH=.*ZMK-/d' "$RC_FILE" 2>/dev/null

# 加执行权限（可选，方便 ./ 运行）
chmod +x "$SCRIPT_DIR/build.sh" 2>/dev/null
chmod +x "$SCRIPT_DIR/newkb.sh" 2>/dev/null
chmod +x "$SCRIPT_DIR/newsplit.sh" 2>/dev/null

# 写入新配置
cat >> "$RC_FILE" <<EOF

# ===== ZMK-Studio aliases (added by setup_alias.sh) =====
alias build="bash $SCRIPT_DIR/build.sh"
alias push="cd $SCRIPT_DIR && git add . && git commit -m \"Update \$(date +%Y-%m-%d)\" && git push origin main --force && rm -rf /workspaces/zmk/app/build_* && rm -rf /home/codespace/.cache/zephyr 2>/dev/null"
alias newkb="bash $SCRIPT_DIR/newkb.sh"
alias newsplit="bash $SCRIPT_DIR/newsplit.sh"
# ===== end =====
EOF

echo ""
echo "✅ 别名已写入 $RC_FILE"
echo ""
echo "⚠️  请手动在当前终端执行以下命令使别名生效："
echo "    source $RC_FILE"
echo ""
echo "然后验证："
echo "    alias | grep -E 'build|push|newkb|newsplit'"
echo ""