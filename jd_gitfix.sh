#!/usr/bin/env bash
# github 拉库环境修复（青龙容器内常用 git 配置优化）
# 0 2 * * * jd_gitfix.sh
# new Env('github拉库修复');

set -euo pipefail

echo "设置 git postBuffer ..."
git config --global http.postBuffer 524288000

echo "添加 safe.directory '*'，避免容器内仓库属主不一致导致 dubious ownership 拉库失败 ..."
git config --global --add safe.directory '*'

# 默认不关闭 SSL 校验，保证拉库安全；如自建代理证书异常确需关闭，可设置环境变量 GIT_INSECURE_SSL=true 后重跑
if [[ "${GIT_INSECURE_SSL:-}" == "true" ]]; then
    echo "按环境变量 GIT_INSECURE_SSL=true 设置 http.sslVerify=false"
    git config --global http.sslVerify "false"
else
    echo "保持 http.sslVerify 默认开启（未做全局降级）"
fi

echo "当前 postBuffer: $(git config --global http.postBuffer)"
echo "完成。"
