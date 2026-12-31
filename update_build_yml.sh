#!/bin/bash
# 扫描根目录下所有含 <dir>/<dir>.keymap 的键盘目录，
# 刷新 .github/workflows/build.yml 中 ZMK_MODELS_START/END 之间的列表。
# 用法: bash update_build_yml.sh [build.yml路径]

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR" || exit 1

BUILD_YML="${1:-}"
if [ -z "$BUILD_YML" ]; then
    BUILD_YML=$(find .github -name "build.yml" -o -name "build.yaml" 2>/dev/null | head -n1)
fi
if [ -z "$BUILD_YML" ] || [ ! -f "$BUILD_YML" ]; then
    echo "⚠️  未找到 build.yml，跳过列表更新"
    exit 0
fi

# 扫描键盘目录（规则与 build.yml 的 validate 步一致）
MODELS=""
for dir in */ ; do
    dir="${dir%/}"
    [ -d "$dir" ] || continue
    case "$dir" in
        .*|build|dist|config|zephyr|modules|tools|scripts) continue ;;
    esac
    if [ -f "$dir/$dir.keymap" ]; then
        MODELS="$MODELS $dir"
    fi
done
MODELS=$(echo $MODELS | tr ' ' '\n' | sort | tr '\n' ' ')
MODELS=$(echo $MODELS | sed 's/ *$//')

if [ -z "$MODELS" ]; then
    echo "⚠️  未扫描到任何键盘目录，跳过列表更新"
    exit 0
fi

# 生成新的 options 块（缩进 10 个空格，与 build.yml 一致）
TMP_BLOCK=$(mktemp)
TMP_YML=$(mktemp)
for m in $MODELS; do
    printf '          - %s\n' "$m"
done > "$TMP_BLOCK"

awk 'NR==FNR{block=block $0 ORS; next}
     /# === ZMK_MODELS_START ===/{print; printf "%s", block; skip=1; next}
     /# === ZMK_MODELS_END ===/{skip=0; print; next}
     !skip{print}' "$TMP_BLOCK" "$BUILD_YML" > "$TMP_YML" \
    && mv "$TMP_YML" "$BUILD_YML"

rm -f "$TMP_BLOCK"
echo "✅ 已更新build.yml文件的键盘列表：共$(echo $MODELS | wc -w | xargs)个键盘"
echo "   $MODELS"
echo ""