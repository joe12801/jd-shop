# jd-shop

基于 `faker4` 修复整理的青龙面板（Qinglong）京东任务库，面向青龙订阅直接拉取使用。

本仓库仅维护可独立运行的脚本与公共模块，推送文件不含任何 Cookie、缓存、抓包数据或测试脚本。可见性为 **Public（公开）**，请只在你自己的青龙面板中订阅使用，**切勿用于 GitHub Actions**（`jdCookie.js` 内置了 GitHub Actions 环境检测，检测到相关环境变量会主动退出）。

## 修复与适配亮点

- **本地 5.3 签名回退，保护账号 Cookie 安全**：`utils/Rebels_H.js` 与 `function/jdCrypto.js` 在外部签名接口超时、报错或不可达时，自动回退到本地 `dylans` 计算合法 10 段 `h5st`（`version=5.3`），避免请求拼出 `h5st=null` 或 `eid=undefined`，减少 Cookie 外发给第三方签名站的依赖。超时阈值可用 `JD_H5ST_API_TIMEOUT`（毫秒，默认 `5000`）调整。
- **`function/dylans.js` 兼容修复**：修复多处 `split`/`replace`/User-Agent 段判空问题，兼容长 UA、短 UA 以及 `_stk` 为逗号分隔字符串的调用方式。
- **接口参数与拼写修复**：
  - `jd_AutoEval.js`：URL 中 `fuctionId=` 拼写修正为 `functionId=`；默认签名方式修正为 `getbody4`（生成 `sign`/`ep`/`st`/`sv` 参数）。
  - `jd_plantBean.js`：辅助请求 URL 中 `funcitionId=` 拼写修正为 `functionId=`；该辅助函数请求关闭 HTTP/2（`http2: false`），避免 `got` 经 ALPN/HTTP/2 绕过 HTTP 代理或青龙网络设置。
- **去除多余 `h5st=null` 拼接**：清理 `jd_newfarmlottery.js`、`jd_plantBean.js`、`jd_water_new.js`、`jd_farmnew_ck_help.js` 等脚本中硬拼的 `h5st=null`。
- **任务列表与返回字段判空**：`jd_OnceApply.js`（`.includes` 与 `apitoken` 判空）、`jd_dwapp.js`（任务列表非数组兜底，修复 `is not iterable`）、`jd_fruit_new.js`（`taskList` 数组兜底，并合并真机抓包核实的 `farm_tree_board`/`farm_plant_tree` 业务 biz 值）、`jd_plantBean.js`（`taskDetailList`/`taskinfo` 判空）等。
- **`ql.js` / `function/ql.js` 明文可维护**：已还原为可读明文版本，导出 `getEnvs`/`addEnv`/`updateEnv` 等接口。
- **青龙依赖与拉库脚本适配**：`jd_indeps.sh` 与 `jd_gitfix.sh` 已重写为 `set -euo pipefail` 安全脚本，自适应 `/ql/data` 与 `/ql` 目录结构（本仓库内 `.sh` 均为 LF 行尾）。

## 拉库命令（分支 `main`）

在青龙面板「订阅管理」新建订阅，或直接在容器内执行：

```bash
ql repo https://github.com/joe12801/jd-shop.git "jd_|jx_|gua_" "activity|backUp" "^jd[^_]|USER|function|utils|sendNotify|jdCookie|ql|JDJRValidator_|JDSignValidator" "main"
```

参数说明：

1. 仓库地址：`https://github.com/joe12801/jd-shop.git`（默认分支 `main`）。
2. 脚本匹配正则 `"jd_|jx_|gua_"`：哪些文件作为定时任务脚本被拉取。
3. 黑名单正则 `"activity|backUp"`：排除含 `activity` / `backUp` 的文件不拉为任务。
4. 依赖白名单正则 `"^jd[^_]|USER|function|utils|sendNotify|jdCookie|ql|JDJRValidator_|JDSignValidator"`：把 `function/`、`utils/`、`sendNotify.js`、`jdCookie.js`、`ql.js`、`USER_AGENTS.js` 等公共依赖一并拉下，但不单独生成定时任务。
5. 分支名 `"main"`。

注意事项：

- 若青龙配置了 `GithubProxyUrl` 且拉库失败，请先在青龙「系统设置」检查代理地址是否可用；中国大陆服务器也可自行在订阅地址前加可用的 GitHub 加速前缀（默认推荐直接使用官方 GitHub 地址）。
- 首次拉库后，`jd_indeps.sh`、`jd_gitfix.sh` 以及 `.py` 辅助脚本可能会出现在任务列表中：依赖脚本与拉库修复脚本**只需手动运行一次**，平时保持禁用即可。

## Cookie 配置（`JD_COOKIE`）

在青龙面板「环境变量」中新建：

- **名称**：`JD_COOKIE`
- **值**：

  ```text
  pt_key=<你的pt_key>;pt_pin=<你的pt_pin>;
  ```

  多账号推荐使用**换行**分隔（`jdCookie.js` 与 Python 脚本均兼容换行或 `&` 分隔；为免 `&` 与其它 Cookie 字段混淆，优先换行）：

  ```text
  pt_key=<账号1的pt_key>;pt_pin=<账号1的pt_pin>;
  pt_key=<账号2的pt_key>;pt_pin=<账号2的pt_pin>;
  ```

Cookie 只保存在你自己的青龙面板环境变量中，请勿提交到任何公开仓库。本仓库的 `jd_cookie_helper.py` 可在个人电脑本地扫码获取 Cookie（需自行 `pip install playwright && playwright install chromium`，仅在本地使用）。

## 依赖安装（`jd_indeps.sh`）

在青龙「定时任务」新建任务：

- **名称**：依赖安装
- **命令**：`bash jd_indeps.sh`（若脚本不在默认搜索路径，可用 `bash /ql/data/scripts/<仓库目录>/jd_indeps.sh` 或 `task jd_indeps.sh`）
- **定时规则**：`0 8 5 5 *`（每年 5 月 5 日跑一次即可，平时手动运行一次也行）

`jd_indeps.sh` 特性：

- 自适应青龙新版 `/ql/data` 与旧版 `/ql` 目录；优先使用 `pnpm`，无 `pnpm` 时回退 `npm`；默认使用 `registry.npmmirror.com` 镜像源。
- 固定 CommonJS 兼容版本（避免 `got@12+` 纯 ESM 导致 `require('got')` 报错）：包括 `got@11.8.6`、`request@2.88.2`、`tough-cookie@4.1.4`、`date-fns@3.6.0`、`http-cookie-agent@5.0.3`、`crypto-js@4.2.0`、`axios@1.7.4`、`qs@6.11.0`、`dotenv@16.4.5`、`redis@3.1.2`、`moment@2.30.1`、`https-proxy-agent@5.0.1`、`socks-proxy-agent@7.0.0`、`iconv-lite@0.6.3`、`ini@4.1.1` 等（完整 22 项与 `package.json` 一致）。`jsdom` 默认 `24.1.1`，Node < 18 自动回退 `20.0.3`。
- 可选依赖 `sharp@0.32.6`（仅供 `jd_AutoEval` 带图压缩使用）：安装失败仅打印警告跳过，不会中断其它依赖安装。
- Python 依赖自动通过 `pip3` 安装 `requests`（含 `--break-system-packages` 回退，镜像源为清华 PyPI 镜像）。`jd_cookie_helper.py` 需要的 `playwright` 属于本地扫码工具依赖，不会在青龙容器内强装浏览器。
- 可选环境变量 `AUTOCFG=true`：运行时自动把本仓库的 `sendNotify.js` 复制到青龙依赖目录 `deps/` 下。

## 拉库失败修复（`jd_gitfix.sh`）

若青龙拉库报 `RPC failed`、`postBuffer` 或 `dubious ownership` 错误，可手动执行一次：

```bash
bash jd_gitfix.sh
```

- 设置 `git config --global http.postBuffer 524288000`。
- 添加 `git config --global --add safe.directory '*'`，避免容器内属主不一致导致的拉库失败。
- **默认不关闭 SSL 校验**。仅在自建代理证书异常确需关闭时，才设置环境变量 `GIT_INSECURE_SSL=true` 后运行。

## 常用环境变量表（均经代码实测脚本会读取）

| 变量名 | 适用脚本 | 说明 |
| --- | --- | --- |
| `JD_COOKIE` | 全部业务脚本、`jd_daily.py`、`jd_activity_scanner.py` | 京东 Cookie（`pt_key=...;pt_pin=...;`），多账号换行或 `&` 分隔 |
| `NEWFRUITCODES` | `jd_farmnew_code_help.js` | 指定新农场助力码，多个用 `&` 分隔；不填则自动搜集任务助力码 |
| `NEWFRUITSHARECODES` | `jd_farmnew_code_help.js` | 新农场助力相关附加变量（代码运行时读取） |
| `BEANCODES` | `jd_plantBean_help.js` | 指定种豆得豆助力码，多个用 `&` 分隔 |
| `PLANT_BEAN_SHARECODES` | `jd_plantBean_help.js` | 种豆得豆分享码相关变量（代码运行时读取） |
| `ONEVAL` / `EVALNUM` | `jd_AutoEval.js` | 单次评价开关 / 评价数量参数（具体取值以脚本逻辑为准） |
| `EVAL_WORD` | `jd_AutoEval.js` | 自定义评价文案，多个用 `@` 分隔（代码实测按 `@` 切分） |
| `EVAL_CPKEY` / `EVAL_MSONG` / `EVAL_WORD_COUNT` | `jd_AutoEval.js` | 带图评价相关开关与字数控制参数 |
| `jd_dpqd_tokens` | `jd_dpqd_sign.js` | 批量店铺签到活动令牌（活动链接 `?token=` 后的值），多个用英文逗号分隔（代码实际兼容 `,`、`|`、`@`、`&`、换行分隔） |
| `dpqd_concNum` | `jd_dpqd_sign.js` | 批量店铺签到并发数控制 |
| `FRUITNEWHELP_PIN` | `jd_farmnew_ck_help.js` | 指定农场助力账号 pin，多个用 `&` 分隔 |
| `FRUIT_HELPNUM` / `FRUIT_HOTNUM` / `FRUIT_HELPDELAY` / `FRUIT_DELAY` | `jd_farmnew_ck_help.js`、`jd_farmnew_code_help.js` | 农场助力数量、热门数量与延迟参数 |
| `FRUIT_NEW_DELAY` | `jd_fruit_new.js`、`jd_water_new.js` | 新农场浇水/任务延迟参数 |
| `WTNUM_NEW` / `WTNUM_NEW2` / `RWTNUM_NEW` / `FRUIT_LEVEL_NEW` / `DO_TEN_WATER_AGAIN` / `NOWATER` / `NO_WATER` | `jd_fruit_new.js`、`jd_water_new.js` | 浇水次数、等级与浇水行为控制参数 |
| `jd_XinFarm_waterpin` | `jd_XinFarm_water.js` | 指定浇水账号的 PIN，多个用 `@` 隔开，不填则全部执行 |
| `jd_XinFarm_retainWater` | `jd_XinFarm_water.js` | 快速浇水开关，默认不开启（满足水滴门槛后才生效） |
| `jd_XinFarm_Notify` | `jd_XinFarm_water.js` | 是否推送通知（`true`/`false`），默认不推送 |
| `jd_XinFarm_delay` | `jd_XinFarm_water.js` | 浇水间隔延迟（毫秒），默认 `2000` |
| `HFDELAY` | `jd_dwapp.js` | 积分换话费任务延迟参数 |
| `FRUIT_NOTIFY` | `jd_fruit_new.js`、`jd_water_new.js` | 农场通知开关相关变量 |
| `jd_plantBean_Notify` / `jd_plantBean_notify` | `jd_plantBean_friend.js` | 种豆得豆好友营养液通知开关 |
| `BEANCHANGE_ALLNOTIFY` / `BEANCHANGE_SUBNOTIFY` / `BEANCHANGE_PERSENT` / `BEANCHANGE_DISABLELIST` 等 | `jd_bean_change.js` | 京豆变化提醒的推送、百分比与禁用账号控制 |
| `DY_PROXY` | 多个脚本公共请求模块 | 作者请求模块的代理配置变量（常规直连使用无需配置） |
| `JD_H5ST_API_TIMEOUT` | `utils/Rebels_H.js`、`function/jdCrypto.js` | 远端签名接口超时后转本地 5.3 回退的等待毫秒数，默认 `5000` |
| `AUTOCFG` | `jd_indeps.sh` | 设为 `true` 时把 `sendNotify.js` 复制到青龙 `deps/` 目录 |
| `GIT_INSECURE_SSL` | `jd_gitfix.sh` | 设为 `true` 时才关闭 git SSL 校验（默认保持开启，不推荐修改） |

推送通知相关环境变量（如 `BARK_PUSH`、`PUSH_PLUS_TOKEN`、`TG_BOT_TOKEN`、`TG_USER_ID`、`QYWX_KEY`、`DD_BOT_TOKEN` 等）均由 `sendNotify.js` 从环境变量读取，仓库内**没有任何硬编码推送 Key**，按需配置即可。

## 各脚本简要说明与注意事项

| 文件 | 功能 / 备注 |
| --- | --- |
| `jd_OnceApply.js` | 价格保护（京价保申请） |
| `jd_bean_change.js` | 京豆变化提醒 / 明细查询 |
| `jd_bean_home.js` | 升级赚京豆（京东秒杀频道任务） |
| `jd_dpqd_sign.js` | 批量店铺签到：**需自行从活动页 URL 抓取 32 位左右 `token`** 填入 `jd_dpqd_tokens`；无 token 时脚本按作者设计直接正常退出 |
| `jd_dwapp.js` | 首页赚话费 / 积分任务（`dwapp_task_dwList` 走 `body.encStr` 加密参数，本就不带 `h5st`，属正常设计） |
| `jd_farmnew_ck_help.js` / `jd_farmnew_code_help.js` | 新农场助力（助力码相关接口按作者与真机规则部分不签名） |
| `jd_fruit_new.js` / `jd_water_new.js` | 新东东农场任务与浇水（已补真机 `farm_tree_board`/`farm_plant_tree` biz 并修复列表判空） |
| `jd_XinFarm_draw.js` | 东东农场幸运抽奖（部分作者逻辑默认偏手动触发，运行后按日志确认） |
| `jd_XinFarm_water.js` | 新东东农场指定浇水（脚本内含作者自带 4.2 签名流程；若 4.2 在线参数接口受限，会只发公共表单并正常结束） |
| `jd_newfarmlottery.js` | 新农场转盘抽奖 |
| `jd_plantBean.js` | 种豆得豆主任务（`apReportTaskPreInfo`/`apTaskList` 等 `activities_platform` 接口真机本就不签名或 `h5st` 为 `"null"`，脚本不传/置 `"null"` 与真机一致） |
| `jd_plantBean_friend.js` | 种豆得豆收取好友营养液（`plantBeanIndex` 正常 5.3 签名，`plantFriendList` 作者未配 `h5st`） |
| `jd_plantBean_help.js` | 种豆得豆助力 |
| `jd_AutoEval.js` | 带图自动评价：`getCommentWareList` 走 `getbody4`（`sign`/`ep`/`st`/`sv` 参数签名，非 `h5st`）；`sharp` 为可选依赖，仅图片压缩用 |
| `jd_daily.py` | Python 每日签到与赚京豆任务（青龙可跑，依赖 `requests`） |
| `jd_activity_scanner.py` | Python 活动存活扫描器（本地/青龙均可跑，不强制需要 Cookie） |
| `jd_cookie_helper.py` | 本地电脑扫码获取 Cookie 工具（依赖 `playwright`，不要在服务器青龙容器内运行） |

已知说明：`function/common.js` 是上游原仓库自带但未接入主流程的孤立文件，内部 `require("./eval")` 与 `require("./jxAlgo")` 指向的两个模块在上游仓库中本就未发布；全库没有任何脚本 `require` 它，不影响其它任何脚本运行，故按原样保留。

## 免责声明

1. 本项目仅供学习交流与个人自有账号技术研究使用，请遵守京东平台用户协议与相关法律法规。
2. 请勿将本仓库用于下单支付、批量恶意刷取、商业牟利或任何违反平台规则的用途，勿在 GitHub Actions 上运行。
3. 京东风控与接口规则随时变化，脚本可能随时失效；使用本仓库造成的账号风控、京豆/资产变动等后果由使用者自行承担。
4. 请妥善保管 `JD_COOKIE` 与本地登录态缓存文件（`jd_auth_state.json`），切勿泄露或上传公开仓库。
