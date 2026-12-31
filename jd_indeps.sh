#!/usr/bin/env bash
# 依赖安装脚本（青龙面板专用）
# 0 8 5 5 * jd_indeps.sh
# new Env('依赖安装');

set -euo pipefail

# 动态获取青龙根目录与依赖目录
if [ -d "/ql/data" ]; then
    dir_root="/ql/data"
else
    dir_root="/ql"
fi
if [ -d "$dir_root/data" ] && [ ! -d "$dir_root/deps" ]; then
    dir_root="$dir_root/data"
fi

dir_repo="$dir_root/repo"
dir_deps="$dir_root/deps"
mkdir -p "$dir_deps"

# 可选：自动配置 sendNotify.js 到青龙依赖目录（AUTOCFG=true 开启）
if [[ "${AUTOCFG:-}" == 'true' ]]; then
    found_notify=""
    # 优先本仓库目录中的 sendNotify.js，其次订阅目录中的 jd-shop / faker 仓库
    script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" >/dev/null 2>&1 && pwd || true)"
    if [ -n "$script_dir" ] && [ -f "$script_dir/sendNotify.js" ]; then
        found_notify="$script_dir/sendNotify.js"
    elif [ -d "$dir_repo" ]; then
        found_notify="$(find "$dir_repo" -maxdepth 4 -type f -name sendNotify.js 2>/dev/null | grep -E 'jd-shop|jd_shop|jdshop|faker' | head -n 1 || true)"
        if [ -z "$found_notify" ]; then
            found_notify="$(find "$dir_repo" -maxdepth 4 -type f -name sendNotify.js 2>/dev/null | head -n 1 || true)"
        fi
    fi
    if [ -n "$found_notify" ] && [ -f "$found_notify" ]; then
        cp "$found_notify" "$dir_deps/sendNotify.js"
        echo "已配置 sendNotify.js 到 $dir_deps/sendNotify.js"
    else
        echo "提示：未找到 sendNotify.js，跳过自动复制（不影响其它依赖安装）"
    fi
else
    echo "提示：如需自动复制 sendNotify.js 到 deps，可设置环境变量 AUTOCFG=true"
fi

# 包管理器检测
PKG_MGR=""
if command -v pnpm >/dev/null 2>&1; then
    PKG_MGR="pnpm"
elif command -v npm >/dev/null 2>&1; then
    PKG_MGR="npm"
else
    echo "错误：未找到 pnpm 或 npm，请先安装 Node.js 环境！"
    exit 1
fi

if [ "$PKG_MGR" = "pnpm" ]; then
    pnpm config set registry https://registry.npmmirror.com >/dev/null 2>&1 || true
    npm_ver_major="$(pnpm -v | awk -F. '{print $1}')"
    if [[ "$npm_ver_major" -ge 7 ]] && [ -n "${HOME:-}" ]; then
        export PNPM_HOME="${PNPM_HOME:-$HOME/.local/share/pnpm}"
        export PATH="$PNPM_HOME:$PATH"
    fi
else
    npm config set registry https://registry.npmmirror.com >/dev/null 2>&1 || true
fi

# 确保依赖目录存在 package.json
if [ ! -f "$dir_deps/package.json" ]; then
    echo '{"name":"ql-deps","version":"1.0.0","private":true}' > "$dir_deps/package.json"
fi

install_one() {
    local spec="$1"
    local optional="${2:-false}"
    echo "正在安装/更新 $spec ..."
    if [ "$PKG_MGR" = "pnpm" ]; then
        if pnpm add --dir "$dir_deps" "$spec" --registry=https://registry.npmmirror.com; then
            return 0
        fi
    else
        if npm install --prefix "$dir_deps" --no-audit --no-fund "$spec"; then
            return 0
        fi
    fi
    if [ "$optional" = "true" ]; then
        echo "警告：可选依赖 $spec 安装失败，相关可选功能可能不可用（已跳过，不影响其它脚本）"
        return 0
    fi
    echo "错误：依赖 $spec 安装失败！"
    exit 1
}

# 版本与 Node 兼容性说明：
# - got 固定 11.8.6（got 12+ 为纯 ESM，本库 require('got') 会报错）
# - dotenv 16.4.5 / ini 4.1.1 / iconv-lite 0.6.3 兼容青龙常见 Node 16/18/20，避免高版本 Node>=22 限制
# - redis 固定 3.1.2（CommonJS 旧版 createClient 接口）
target_deps=(
    "tough-cookie@4.1.4"
    "ds@2.0.2"
    "date-fns@3.6.0"
    "axios@1.7.4"
    "crypto-js@4.2.0"
    "request@2.88.2"
    "moment@2.30.1"
    "tunnel@0.0.6"
    "https-proxy-agent@5.0.1"
    "qs@6.11.0"
    "got@11.8.6"
    "http-cookie-agent@5.0.3"
    "dotenv@16.4.5"
    "big-integer@1.6.52"
    "console-table-printer@2.12.1"
    "crc@3.8.0"
    "iconv-lite@0.6.3"
    "ini@4.1.1"
    "socks-proxy-agent@7.0.0"
    "global-agent@3.0.0"
    "redis@3.1.2"
    "jsdom@24.1.1"
)

echo -e "\n开始安装 Node.js 依赖到 $dir_deps ...\n"
for spec in "${target_deps[@]}"; do
    if [ "$spec" = "jsdom@24.1.1" ]; then
        # 老版本 Node(<18) 青龙容器回退 jsdom 20
        node_major="$(node -p 'process.versions.node.split(".")[0]' 2>/dev/null || echo 18)"
        if [ "$node_major" -lt 18 ]; then
            install_one "jsdom@20.0.3" true
            continue
        fi
    fi
    install_one "$spec" false
done

# sharp 可选（仅带图评价 jd_AutoEval 用；部分 ARM/musl 容器编译失败不影响其它脚本）
install_one "sharp@0.32.6" true

# Python 依赖（jd_daily.py / jd_activity_scanner.py 使用 requests；playwright 仅在本地取 Cookie 工具需要，不在容器强装浏览器）
echo -e "\n开始检查 Python 依赖 requests ...\n"
if command -v pip3 >/dev/null 2>&1; then
    pip3 install -i https://pypi.tuna.tsinghua.edu.cn/simple --upgrade requests \
        || pip3 install --break-system-packages -i https://pypi.tuna.tsinghua.edu.cn/simple --upgrade requests \
        || pip3 install --upgrade requests \
        || echo "警告：Python requests 安装失败，请在青龙「依赖管理 -> Python」中手动安装 requests"
else
    echo "提示：未找到 pip3，请在青龙「依赖管理 -> Python」中手动安装 requests"
fi

echo -e "\n依赖检查与安装完成！"
