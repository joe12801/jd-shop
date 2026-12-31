'use strict'

/**
 * 青龙面板环境变量管理 API 封装（适配青龙 2.10+ / 2.11+ / 2.15+）
 * 修复点：
 *  - 不再误选 keyv.sqlite 二进制文件解析 token，优先读取 auth.json 或环境变量 QL_TOKEN
 *  - token 正则兼容带空白的 JSON 格式
 *  - 自动兼容青龙端口 5700 / 5600（可用 QL_PORT 指定）与网络错误重试
 *  - 修正 got v11 的 params -> searchParams 拼写
 *  - 修正解构调用时 this 指向错误（统一使用 module.exports）
 */

const got = require('got')
const fs = require('fs')
const { readFile } = require('fs/promises')

try { require('dotenv').config() } catch (e) {}

function getApiHosts() {
  const ports = []
  if (process.env.QL_PORT) ports.push(String(process.env.QL_PORT).trim())
  ports.push('5700', '5600')
  const uniq = Array.from(new Set(ports.filter(Boolean)))
  return uniq.map(p => (p.startsWith('http') ? p : `http://127.0.0.1:${p}`))
}

function callApi(options) {
  const hosts = getApiHosts()
  let chain = null
  for (const host of hosts) {
    const run = () => got.extend({
      prefixUrl: host,
      retry: { limit: 0 },
      timeout: { request: 8000 },
    })(options).json()
    chain = chain
      ? chain.catch(err => {
          const code = err && (err.code || (err.cause && err.cause.code))
          if (err && err.name === 'HTTPError') return Promise.reject(err)
          if (code || err.name === 'RequestError') return run()
          return Promise.reject(err)
        })
      : run()
  }
  return chain
}

async function getToken() {
  if (process.env.QL_TOKEN && String(process.env.QL_TOKEN).trim()) {
    return String(process.env.QL_TOKEN).trim()
  }
  const authFiles = ['/ql/data/config/auth.json', '/ql/config/auth.json']
  let best = null
  let bestMtime = 0
  for (const f of authFiles) {
    try {
      const st = fs.statSync(f)
      if (st.isFile() && st.mtimeMs > bestMtime) { best = f; bestMtime = st.mtimeMs }
    } catch (e) {}
  }
  if (!best) throw new Error('未找到青龙 auth.json，请确认在青龙容器内运行或设置 QL_TOKEN 环境变量')
  const text = (await readFile(best)).toString('utf8')
  const m = text.match(/"token"\s*:\s*"([^"]+)"/)
  if (!m) throw new Error('青龙 auth.json 中未解析到 token')
  return m[1]
}

async function authHeaders(extra) {
  const token = await getToken()
  return Object.assign({ Accept: 'application/json', authorization: `Bearer ${token}` }, extra || {})
}

module.exports.getEnvs = async () => {
  const body = await callApi({
    url: 'api/envs',
    searchParams: { searchValue: 'JD_COOKIE', t: Date.now() },
    headers: await authHeaders(),
  })
  return (body && body.data) || []
}

module.exports.getEnvsCount = async () => {
  const data = await module.exports.getEnvs()
  return Array.isArray(data) ? data.length : 0
}

module.exports.addEnv = async (cookie, remarks) => {
  return callApi({
    method: 'post',
    url: 'api/envs',
    searchParams: { t: Date.now() },
    json: [{ name: 'JD_COOKIE', value: cookie, remarks }],
    headers: await authHeaders({ 'Content-Type': 'application/json;charset=UTF-8' }),
  })
}

module.exports.updateEnv = async (cookie, eid, remarks) => {
  return callApi({
    method: 'put',
    url: 'api/envs',
    searchParams: { t: Date.now() },
    json: { name: 'JD_COOKIE', value: cookie, _id: eid, remarks },
    headers: await authHeaders({ 'Content-Type': 'application/json;charset=UTF-8' }),
  })
}

module.exports.updateEnv11 = async (cookie, eid, remarks) => {
  return callApi({
    method: 'put',
    url: 'api/envs',
    searchParams: { t: Date.now() },
    json: { name: 'JD_COOKIE', value: cookie, id: eid, remarks },
    headers: await authHeaders({ 'Content-Type': 'application/json;charset=UTF-8' }),
  })
}

module.exports.DisableCk = async (eid) => {
  return callApi({
    method: 'put',
    url: 'api/envs/disable',
    searchParams: { t: Date.now() },
    body: JSON.stringify(Array.isArray(eid) ? eid : [eid]),
    headers: await authHeaders({ 'Content-Type': 'application/json;charset=UTF-8' }),
  })
}

module.exports.EnableCk = async (eid) => {
  return callApi({
    method: 'put',
    url: 'api/envs/enable',
    searchParams: { t: Date.now() },
    body: JSON.stringify(Array.isArray(eid) ? eid : [eid]),
    headers: await authHeaders({ 'Content-Type': 'application/json;charset=UTF-8' }),
  })
}

function envId(env) {
  return env && (env._id !== undefined && env._id !== null ? env._id : env.id)
}

module.exports.getstatus = async (eid) => {
  const envs = await module.exports.getEnvs()
  for (let i = 0; i < envs.length; i++) {
    if (String(envId(envs[i])) === String(eid)) return envs[i].status
  }
  return 99
}

module.exports.getEnvById = async (eid) => {
  const envs = await module.exports.getEnvs()
  for (let i = 0; i < envs.length; i++) {
    if (String(envId(envs[i])) === String(eid)) return envs[i].value
  }
  return ''
}

module.exports.getEnvByPtPin = async (Ptpin) => {
  const envs = await module.exports.getEnvs()
  for (let i = 0; i < envs.length; i++) {
    const val = String((envs[i] && envs[i].value) || '')
    const m = val.match(/pt_pin=([^; ]+)(?=;?)/)
    let tempptpin = ''
    try { tempptpin = m ? decodeURIComponent(m[1]) : '' } catch (e) { tempptpin = m ? m[1] : '' }
    if (tempptpin === Ptpin) return envs[i]
  }
  return ''
}

module.exports.delEnv = async (eid) => {
  return callApi({
    method: 'delete',
    url: 'api/envs',
    searchParams: { t: Date.now() },
    body: JSON.stringify(Array.isArray(eid) ? eid : [eid]),
    headers: await authHeaders({ 'Content-Type': 'application/json;charset=UTF-8' }),
  })
}
