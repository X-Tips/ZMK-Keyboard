#!/bin/bash
# 退回根目录运行下面命令: cd /workspaces/ZMK-Studio
# 用法: bash newkb.sh <源键盘> <新键盘>
# 示例(一体): bash newkb.sh p61n p32n
# 示例(分体): bash newkb.sh x6n x88m
#
# 脚本会自动判断源键盘是否为分体键盘：
#   - 分体键盘：源目录下存在 *_left.overlay / *_right.overlay，或文件名含 left/right，
#               或 Kconfig.shield 里出现 SHIELD_*_LEFT / SHIELD_*_RIGHT
#   - 一体键盘：其余情况
#
# 更爽的进阶玩法,可以把脚本设为全局命令。
# 在 ~/.zshrc 或者 ~/.bashrc 里加一行别名(终端运行以下命令)：
# alias newkb="bash /workspaces/ZMK-Studio/newkb.sh"
# 以后敲 newkb p61n p32n，不管在哪个路径，一键生成！😎

OLD=$1
NEW=$2

# 自动切换到脚本所在的目录（即 ZMK-Studio 根目录）
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR" || exit 1

if [ -z "$OLD" ] || [ -z "$NEW" ]; then
    echo "用法: bash newkb.sh <源键盘名> <新键盘名>"
    echo "示例(一体): bash newkb.sh p61n p32n"
    echo "示例(分体): bash newkb.sh x6n x88m"
    exit 1
fi

# 检查源目录是否存在
if [ ! -d "$OLD" ]; then
    echo "❌ 源键盘目录 '$OLD' 不存在！"
    exit 1
fi

# 检查新目录是否已存在
if [ -d "$NEW" ]; then
    echo "❌ 目标目录 '$NEW' 已存在！请先删除或改名。"
    exit 1
fi

# ============================================================
# 跨平台兼容函数
# ============================================================

# sed -i 兼容：macOS (BSD sed) 需要空后缀参数 ''，Linux (GNU sed) 不需要
sedi() {
    if [[ "$OSTYPE" == "darwin"* ]]; then
        LC_ALL=C sed -i '' "$@"
    else
        sed -i "$@"
    fi
}

# 转大写 / 首字母大写：替代 bash 4+ 的 ${var^^} 和 ${var^}，兼容 macOS 自带 bash 3.2
toupper() {
    echo "$1" | tr '[:lower:]' '[:upper:]'
}
capfirst() {
    echo "$(toupper "${1:0:1}")${1:1}"
}

# 预计算三种形式
OLD_UP="$(toupper "$OLD")"
NEW_UP="$(toupper "$NEW")"
OLD_CAP="$(capfirst "$OLD")"
NEW_CAP="$(capfirst "$NEW")"

# ============================================================
# 自动判断是否为分体键盘
# ============================================================

IS_SPLIT=0
# 注意：此时还在仓库根目录，路径必须带 $OLD/ 前缀
# 判断依据（任一命中即为分体）：
#   1. 源目录下存在 *_left.overlay / *_right.overlay
#   2. 源目录下任意文件名含 left/right
#   3. 源目录 Kconfig.shield 里出现 SHIELD_*_LEFT / SHIELD_*_RIGHT
if [ -f "${OLD}/${OLD}_left.overlay" ] || [ -f "${OLD}/${OLD}_right.overlay" ]; then
    IS_SPLIT=1
elif ls "${OLD}"/*left* "${OLD}"/*right* >/dev/null 2>&1; then
    IS_SPLIT=1
elif [ -f "${OLD}/Kconfig.shield" ] && grep -qiE 'SHIELD_[A-Z0-9_]+_(LEFT|RIGHT)' "${OLD}/Kconfig.shield"; then
    IS_SPLIT=1
fi

if [ "$IS_SPLIT" -eq 1 ]; then
    echo "🔀 检测到分体键盘：$OLD"
else
    echo "🧩 检测到一体键盘：$OLD"
fi
echo ""

# 连锁替换警告（主要针对分体暴力替换模式）
if [ "$IS_SPLIT" -eq 1 ] && [[ "$NEW" == *"$OLD"* ]]; then
    echo "⚠️  警告：新名称 '$NEW' 包含旧名称 '$OLD'，可能出现连锁替换，请生成后手动检查！"
    echo ""
fi

# ============================================================
# 复制目录
# ============================================================

echo "📁 复制 $OLD → $NEW ..."
cp -r "$OLD" "$NEW"

cd "$NEW" || exit 1

# 删除旧固件与缓存（两种模式共用）
echo "🗑️ 删除旧固件与缓存..."
rm -f *.uf2
rm -rf build_* 2>/dev/null
rm -f *.png
rm -f *.jpg

# ============================================================
# 分支：分体键盘 / 一体键盘
# ============================================================

if [ "$IS_SPLIT" -eq 1 ]; then

    # ========================================================
    # 分体键盘 —— 暴力重命名 + 全文件内容替换
    # ========================================================

    echo "📝 暴力重命名并替换所有文件..."
    # 1. 把所有名字里带 OLD 的文件重命名为 NEW
    for file in *"$OLD"*; do
        if [ -f "$file" ]; then
            newfile="${file//$OLD/$NEW}"
            mv "$file" "$newfile"
            echo "  $file → $newfile"
        fi
    done

    # 2. 暴力替换：收集文件列表后逐个处理（不用管道 while，避免子 shell 问题）
    echo "✏️ 替换文件内容..."
    FILES=$(find . -type f \
        -not -path "./.git/*" \
        ! -name "*.uf2" ! -name "*.bin" ! -name "*.png" ! -name "*.jpg" \
        ! -name "*.pdf" ! -name "*.zip" ! -name "*.gz" ! -name "*.tar" \
        ! -name ".DS_Store" ! -name "*.DS_Store")
    for f in $FILES; do
        sedi "s/${OLD}/${NEW}/g" "$f"
        sedi "s/${OLD_UP}/${NEW_UP}/g" "$f"
        sedi "s/${OLD_CAP}/${NEW_CAP}/g" "$f"
    done

    # 3. 显式补刀：当前目录下所有 Kconfig* 强制替换
    #    （不依赖 find 过滤，直接 glob，确保 Kconfig.shield 一定被处理）
    echo "🔧 补刀 Kconfig* ..."
    for f in Kconfig*; do
        [ -f "$f" ] || continue
        sedi "s/${OLD}_left/${NEW}_left/g" "$f"
        sedi "s/${OLD}_right/${NEW}_right/g" "$f"
        sedi "s/${OLD_UP}_LEFT/${NEW_UP}_LEFT/g" "$f"
        sedi "s/${OLD_UP}_RIGHT/${NEW_UP}_RIGHT/g" "$f"
        sedi "s/shields_list_contains,${OLD}/shields_list_contains,${NEW}/g" "$f"
        # 兜底：按字节再跑一遍小写/大写替换
        LC_ALL=C sedi "s/${OLD}/${NEW}/g" "$f"
        LC_ALL=C sedi "s/${OLD_UP}/${NEW_UP}/g" "$f"
        echo "  ✅ $f"
    done

    # 4. 自检：残留检查
    echo ""
    echo "🔍 残留检查（应无输出）："
    grep -rn "${OLD}" . \
        --include="*.shield" --include="*.defconfig" --include="*.yml" \
        --include="*.overlay" --include="*.dtsi" --include="*.conf" \
        2>/dev/null || echo "  ✅ 无残留"

    echo ""
    echo "✅ 新分体键盘 '$NEW' 创建完成！"
    echo "📂 位置: $(pwd)"
    echo "⚠️  请手动打开 ${NEW}-layouts.dtsi 和 ${NEW}_left/right.overlay、${NEW}.keymap，检查并修改配置！"

else

    # ========================================================
    # 一体键盘 —— 精细替换流程
    # ========================================================

    echo "📝 重命名文件..."
    # 重命名所有以 OLD 开头的文件
    for file in "$OLD".*; do
        if [ -f "$file" ]; then
            newfile="${file/$OLD/$NEW}"
            mv "$file" "$newfile"
            echo "  $file → $newfile"
        fi
    done

    # 处理 .zmk.yml
    if [ -f "$OLD.zmk.yml" ]; then
        mv "$OLD.zmk.yml" "$NEW.zmk.yml"
        echo "  $OLD.zmk.yml → $NEW.zmk.yml"
    fi

    echo "✏️ 替换文件内容..."

    # 1. 替换 .yml 中的 id 和 name
    if [ -f "$NEW.yml" ]; then
        sedi "s/id: $OLD/id: $NEW/g" "$NEW.yml"
        sedi "s/name: .*/name: \"$NEW Keyboard\"/g" "$NEW.yml"
        echo "  ✅ $NEW.yml"
    fi

    # 2. 替换 .zmk.yml 中的 id 和 name
    if [ -f "$NEW.zmk.yml" ]; then
        sedi "s/id: $OLD/id: $NEW/g" "$NEW.zmk.yml"
        sedi "s/name: .*/name: \"$NEW Keyboard\"/g" "$NEW.zmk.yml"
        echo "  ✅ $NEW.zmk.yml"
    fi

    # 3. 替换 Kconfig.shield
    if [ -f "Kconfig.shield" ]; then
        sedi "s/SHIELD_${OLD_UP}/SHIELD_${NEW_UP}/g" Kconfig.shield
        sedi "s/SHIELD_${OLD}/SHIELD_${NEW}/gI" Kconfig.shield
        sedi "s/\$(shields_list_contains,$OLD)/\$(shields_list_contains,$NEW)/g" Kconfig.shield
        # 补：_left / _right 形式（大小写）
        sedi "s/${OLD}_left/${NEW}_left/g" Kconfig.shield
        sedi "s/${OLD}_right/${NEW}_right/g" Kconfig.shield
        sedi "s/${OLD_UP}_LEFT/${NEW_UP}_LEFT/g" Kconfig.shield
        sedi "s/${OLD_UP}_RIGHT/${NEW_UP}_RIGHT/g" Kconfig.shield
        # 兜底：按字节再跑一遍
        LC_ALL=C sedi "s/${OLD}/${NEW}/g" Kconfig.shield
        LC_ALL=C sedi "s/${OLD_UP}/${NEW_UP}/g" Kconfig.shield
        echo "  ✅ Kconfig.shield"
    fi

    # 4. 替换 Kconfig.defconfig
    if [ -f "Kconfig.defconfig" ]; then
        # SHIELD_xxx（大小写不敏感）
        sedi "s/SHIELD_${OLD_UP}/SHIELD_${NEW_UP}/g" Kconfig.defconfig
        sedi "s/SHIELD_${OLD}/SHIELD_${NEW}/gI" Kconfig.defconfig

        # X.Tips X35n / X.Tips X35n-kb / X.Tips X35n Keyboard → X.Tips P66m ...
        sedi "s/X\.Tips ${OLD_CAP} Keyboard/X.Tips ${NEW_CAP} Keyboard/g" Kconfig.defconfig
        sedi "s/X\.Tips ${OLD_CAP}/X.Tips ${NEW_CAP}/g" Kconfig.defconfig
        # 兼容小写
        sedi "s/X\.Tips ${OLD} Keyboard/X.Tips ${NEW} Keyboard/g" Kconfig.defconfig
        sedi "s/X\.Tips ${OLD}/X.Tips ${NEW}/g" Kconfig.defconfig

        # 保留原来的 X.P20n 形式（以防某些文件是这种格式）
        sedi "s/X\.${OLD_CAP} Keyboard/X.${NEW_CAP} Keyboard/g" Kconfig.defconfig
        sedi "s/X\.${OLD_CAP}/X.${NEW_CAP}/g" Kconfig.defconfig
        sedi "s/X\.${OLD} Keyboard/X.${NEW} Keyboard/g" Kconfig.defconfig
        sedi "s/X\.${OLD}/X.${NEW}/g" Kconfig.defconfig

        echo "  ✅ Kconfig.defconfig"
    fi

    # 5. 替换 .overlay 中的 display-name
    if [ -f "$NEW.overlay" ]; then
        # X.Tips P20n → X.Tips P18n（首字母大写）
        sedi "s/display-name = \"X\.Tips ${OLD_CAP}\"/display-name = \"X.Tips ${NEW_CAP}\"/g" "$NEW.overlay"
        # 兼容小写
        sedi "s/display-name = \"X\.Tips ${OLD}\"/display-name = \"X.Tips ${NEW}\"/g" "$NEW.overlay"
        echo "  ✅ $NEW.overlay"
    fi

    # 6. 替换 layouts.dtsi 中的 display-name
    if [ -f "layouts.dtsi" ]; then
        sedi "s/display-name = \"X\.Tips ${OLD_CAP}\"/display-name = \"X.Tips ${NEW_CAP}\"/g" layouts.dtsi
        sedi "s/display-name = \"X\.Tips ${OLD}\"/display-name = \"X.Tips ${NEW}\"/g" layouts.dtsi
        echo "  ✅ layouts.dtsi"
    fi

    # 7. 替换 .conf 文件
    if [ -f "$NEW.conf" ]; then
        sedi "s/CONFIG_ZMK_KEYBOARD_NAME=\".*\"/CONFIG_ZMK_KEYBOARD_NAME=\"X.${NEW} Keyboard\"/g" "$NEW.conf"
        echo "  ✅ $NEW.conf"
    fi

    # 8. 替换 README.md 中的标题和名称
    if [ -f "README.md" ]; then
        # # X.Tips P18n Keyboard → # X.Tips P222n Keyboard（首字母大写）
        sedi "s/# X\.Tips ${OLD_CAP} Keyboard/# X.Tips ${NEW_CAP} Keyboard/g" README.md
        # 兼容小写
        sedi "s/# X\.Tips ${OLD} Keyboard/# X.Tips ${NEW} Keyboard/g" README.md
        # 兼容没有 "Keyboard" 后缀的标题
        sedi "s/# X\.Tips ${OLD_CAP}$/# X.Tips ${NEW_CAP}/g" README.md
        sedi "s/# X\.Tips ${OLD}$/# X.Tips ${NEW}/g" README.md
        echo "  ✅ README.md"
    fi

    echo ""
    echo "✅ 新键盘 '$NEW' 创建完成！"
    echo "📂 位置: $(pwd)"
    echo ""

fi

# ============================================================
# 统一出口：回到仓库根目录，刷新 build.yml 的键盘列表
# ============================================================

cd "$SCRIPT_DIR" || exit 1
bash "$SCRIPT_DIR/update_build_yml.sh"