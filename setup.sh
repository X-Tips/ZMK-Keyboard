#!/bin/bash
# 用法: 在Github Codespace终端运行 bash setup.sh （安装过程中有问题咨询ai）
# 功能: 一键配置 ZMK 编译环境（克隆源码 + 安装工具链 + 设置快捷命令）

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WORKSPACE_DIR="$(dirname "$SCRIPT_DIR")"
ZMK_DIR="$WORKSPACE_DIR/zmk"

echo "=========================================="
echo "🚀 开始配置 ZMK 编译环境"
echo "=========================================="
echo "📂 配置仓库: $SCRIPT_DIR"
echo "📂 工作区目录: $WORKSPACE_DIR"

# 1. 安装系统依赖
echo ""
echo "📦 安装系统依赖..."
sudo apt update
sudo apt install -y ninja-build protobuf-compiler
echo "✅ 系统依赖安装完成"

# 2. 克隆 ZMK 官方源码
echo ""
echo "📦 克隆 ZMK 源码..."
cd "$WORKSPACE_DIR"
if [ -d "$ZMK_DIR" ]; then
    echo "⚠️ zmk 目录已存在，跳过克隆"
else
    git clone https://github.com/zmkfirmware/zmk.git "$ZMK_DIR"
    echo "✅ ZMK 源码克隆完成"
fi

# 3. 安装 west
echo ""
echo "📦 安装 west..."
pip install west
echo "✅ west 安装完成"

# 4. 初始化 west 工作区
echo ""
echo "📦 初始化 west 工作区..."
cd "$ZMK_DIR"
if [ ! -d ".west" ]; then
    west init -l app/
else
    echo "⚠️ west 工作区已存在，跳过 init"
fi
echo "✅ west 工作区初始化完成"

# 5. 更新 west 模块
echo ""
echo "📦 更新 west 模块（可能需要 3-5 分钟）..."
west update
echo "✅ west 更新完成"

# 6. 安装 Python 依赖
echo ""
echo "📦 安装 Python 依赖..."
pip install -r zephyr/scripts/requirements.txt
if [ -f "app/requirements.txt" ]; then
    pip install -r app/requirements.txt
else
    echo "⚠️ app/requirements.txt 不存在，跳过"
fi
pip install protobuf grpcio-tools pyelftools
echo "✅ Python 依赖安装完成"

# 7. 安装 Zephyr SDK
echo ""
echo "📦 安装 Zephyr SDK（可能需要 5-10 分钟）..."
west sdk install
echo "✅ Zephyr SDK 安装完成"

# 8. 给脚本添加可执行权限
echo ""
echo "📦 设置脚本可执行权限..."
shopt -s nullglob
for f in "$SCRIPT_DIR"/*.sh; do
    chmod +x "$f"
    echo "✅ $(basename "$f") 已设置可执行权限"
done
shopt -u nullglob

echo ""
echo "=========================================="
echo "✅ 环境配置完成！"
echo "=========================================="
echo ""

# 9. 设置快捷命令
echo ""
echo "📦 设置快捷命令..."
if [ -f "$SCRIPT_DIR/setup_alias.sh" ]; then
    bash "$SCRIPT_DIR/setup_alias.sh"
    echo "✅ 快捷命令设置完成"
else
    echo "⚠️ 未找到 setup_alias.sh，跳过快捷命令设置"
fi
