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

# 清理旧配置：先按标记块整段删除（兼容函数多行），再逐行兜底
sedi '/# ===== ZMK-Studio aliases/,/# ===== end =====/d' "$RC_FILE" 2>/dev/null
sedi '/alias build=/d' "$RC_FILE" 2>/dev/null
sedi '/alias xpush=/d' "$RC_FILE" 2>/dev/null
sedi '/^push() {/,/^}/d' "$RC_FILE" 2>/dev/null
sedi '/alias newkb=/d' "$RC_FILE" 2>/dev/null
sedi '/alias newsplit=/d' "$RC_FILE" 2>/dev/null
sedi '/alias newk=/d' "$RC_FILE" 2>/dev/null
sedi '/export PATH=.*ZMK-/d' "$RC_FILE" 2>/dev/null

# 加执行权限（可选，方便 ./ 运行）
shopt -s nullglob
for f in "$SCRIPT_DIR"/*.sh; do
    chmod +x "$f" 2>/dev/null
done
shopt -u nullglob

# 构造 xpush 别名：Codespace 专属清理命令只在路径存在时拼接
PUSH_EXTRA=""
if [ -d "/workspaces/zmk/app" ]; then
    PUSH_EXTRA="$PUSH_EXTRA && rm -rf /workspaces/zmk/app/build_*"
fi
if [ -d "/home/codespace/.cache/zephyr" ]; then
    PUSH_EXTRA="$PUSH_EXTRA && rm -rf /home/codespace/.cache/zephyr"
fi

# 写入新配置（路径展开为绝对路径，内部 $ 转义保留到执行时）
cat >> "$RC_FILE" <<EOF
# ===== ZMK-Studio aliases (added by setup_alias.sh) =====
alias build="bash $SCRIPT_DIR/build.sh"
alias xpush="cd $SCRIPT_DIR && git add . && git commit -m \"Update \$(date +%Y-%m-%d)\" && git push origin main --force$PUSH_EXTRA"
alias newkb="bash $SCRIPT_DIR/newkb.sh"
alias newsplit="bash $SCRIPT_DIR/newsplit.sh"
# =====Other aliases (added by setup_alias.sh) =====
alias newk="bash /Users/mymac/qmk_firmware/keyboards/xtips/newk.sh"
alias pull='git fetch origin && git reset --hard origin/main && git clean -fd'
push() {
  if [ -x ./update_build_yml.sh ]; then
    ./update_build_yml.sh
  fi
  git add -A && git commit -m "auto: sync from local" && git push --force origin main
}
# ===== end =====
EOF

echo ""
echo "✅ 别名已写入 $RC_FILE"
echo ""
echo "⚠️  请手动在当前终端执行以下命令使别名生效："
echo "    source $RC_FILE"
echo ""
echo "然后验证："
echo "    type push"
echo "    alias | grep -E 'build|xpush|newkb|newsplit'"