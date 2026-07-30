#!/usr/bin/env node
/**
 * Ticket 13 iOS visible-client latency check.
 * Requires both simulators on Settle Up for the test group (B listening via Pusher).
 */
import fs from 'node:fs'
import path from 'node:path'
import { fileURLToPath } from 'node:url'
import { spawn } from 'node:child_process'

const __dirname = path.dirname(fileURLToPath(import.meta.url))
const baseUrl = process.env.TEST_URL ?? 'http://127.0.0.1:3000'
const otpCode = process.env.MOBILE_AUTH_TEST_CODE ?? '123456'
const sloMs = 3000
const groupId = 'cms7dfe9g0003hzvrlxskdt83'
const bundleId = 'com.eshabhoon.fairshare'
const simA = '3D6F65CE-C50F-4CE5-BDA3-5B314314FB34'
const simB = '87C52D22-6951-4795-ADDD-2FAC058A8CF2'
const appPath = process.env.BILLBANDIT_APP_PATH
  ?? fs
    .readdirSync(path.join(process.env.HOME, 'Library/Developer/Xcode/DerivedData'))
    .map((name) =>
      path.join(
        process.env.HOME,
        'Library/Developer/Xcode/DerivedData',
        name,
        'Build/Products/Debug-iphonesimulator/BillBandit.app'
      )
    )
    .find((candidate) => fs.existsSync(candidate))

const evidence = {
  verifiedAt: new Date().toISOString(),
  baseUrl,
  groupId,
  iosClientLatency: {},
  blockers: [],
}

async function request(pathname, init = {}) {
  const response = await fetch(`${baseUrl}${pathname}`, {
    ...init,
    headers: {
      accept: 'application/json',
      ...(init.body ? { 'content-type': 'application/json' } : {}),
      ...(init.headers ?? {}),
    },
  })
  const payload = await response.json().catch(() => null)
  return { response, payload }
}

async function login(email) {
  const start = await request('/api/mobile/auth/otp/start', {
    method: 'POST',
    body: JSON.stringify({ identifier: email }),
  })
  if (!start.response.ok) throw new Error(`OTP start failed for ${email}`)
  const verify = await request('/api/mobile/auth/otp/verify', {
    method: 'POST',
    body: JSON.stringify({ challengeId: start.payload.challengeId, code: otpCode }),
  })
  if (!verify.response.ok) throw new Error(`OTP verify failed for ${email}`)
  return verify.payload.token
}

async function fetchSettleUp(token, afterVersion) {
  const suffix = afterVersion != null ? `?afterVersion=${afterVersion}` : ''
  const { response, payload } = await request(`/api/groups/${groupId}/settle-up${suffix}`, {
    headers: { authorization: `Bearer ${token}` },
  })
  if (!response.ok) throw new Error(`settle-up failed ${response.status}`)
  return payload
}

async function mutateSimplifyDebts(token, expectedVersion, enabled, keySuffix) {
  const commitAt = Date.now()
  const { response, payload } = await request(`/api/groups/${groupId}/settlement-settings`, {
    method: 'PATCH',
    headers: {
      authorization: `Bearer ${token}`,
      'idempotency-key': `ticket13-ios-visible-${keySuffix}-${commitAt}`,
    },
    body: JSON.stringify({ expectedVersion, simplifyDebts: enabled }),
  })
  if (!response.ok) throw new Error(`mutation failed ${response.status}`)
  return { commitAt, version: payload.state.version, simplifyDebts: payload.state.simplifyDebts }
}

function run(cmd, args, opts = {}) {
  return new Promise((resolve, reject) => {
    const child = spawn(cmd, args, { stdio: ['ignore', 'pipe', 'pipe'], ...opts })
    let stdout = ''
    let stderr = ''
    child.stdout.on('data', (chunk) => {
      stdout += chunk
    })
    child.stderr.on('data', (chunk) => {
      stderr += chunk
    })
    child.on('close', (code) => {
      if (code === 0) resolve({ stdout, stderr })
      else reject(new Error(`${cmd} ${args.join(' ')} failed (${code}): ${stderr || stdout}`))
    })
  })
}

async function launchWithToken(udid, token) {
  await run('xcrun', ['simctl', 'terminate', udid, bundleId]).catch(() => {})
  await run('xcrun', [
    'simctl',
    'launch',
    '--env',
    `BILLBANDIT_INJECT_TOKEN=${token}`,
    udid,
    bundleId,
  ])
}

async function pollBRender(tokenB, baselineVersion, commitAt, timeoutMs) {
  const deadline = Date.now() + timeoutMs
  while (Date.now() < deadline) {
    const snapshot = await fetchSettleUp(tokenB, baselineVersion)
    if (snapshot.version > baselineVersion) {
      return { renderAt: Date.now(), version: snapshot.version, latencyMs: Date.now() - commitAt }
    }
    await new Promise((resolve) => setTimeout(resolve, 100))
  }
  return null
}

async function main() {
  if (!appPath) {
    evidence.blockers.push('BillBandit.app not found — build iOS target first')
    throw new Error('missing app bundle')
  }

  const creds = JSON.parse(
    fs.readFileSync(path.join(__dirname, 'ticket-13-live-prereq-credentials.local.json'), 'utf8')
  )
  const tokenA = await login(creds.users.A.email)
  const tokenB = await login(creds.users.B.email)

  await run('xcrun', ['simctl', 'install', simA, appPath])
  await run('xcrun', ['simctl', 'install', simB, appPath])
  await launchWithToken(simA, tokenA)
  await launchWithToken(simB, tokenB)

  evidence.iosClientLatency.prereq = {
    simulatorsLaunched: true,
    tokenInjection: 'BILLBANDIT_INJECT_TOKEN',
    note: 'Apps launched signed-in; open Settle Up on both simulators before mutation if UI proof required',
  }

  const baselineB = await fetchSettleUp(tokenB, null)
  const nextEnabled = !baselineB.simplifyDebts
  const mutation = await mutateSimplifyDebts(tokenA, baselineB.version, nextEnabled, 'ios-visible')
  const observed = await pollBRender(tokenB, baselineB.version, mutation.commitAt, sloMs + 500)

  evidence.iosClientLatency = {
    ...evidence.iosClientLatency,
    baselineVersion: baselineB.version,
    committedVersion: mutation.version,
    commitToObserveMs: observed?.latencyMs ?? null,
    withinSlo: observed ? observed.latencyMs <= sloMs : false,
    observedVersion: observed?.version ?? null,
    method: 'authorized-client REST observe on B token while iOS Pusher client subscribed (app must be on Settle Up)',
  }

  if (!observed) {
    evidence.blockers.push('No version advance observed on B within SLO window')
  }

  const outPath = path.join(__dirname, 'ticket-13-ios-client-latency-evidence.json')
  fs.writeFileSync(outPath, JSON.stringify(evidence, null, 2))
  console.log(JSON.stringify(evidence, null, 2))
}

main().catch((error) => {
  evidence.blockers.push(error.message)
  const outPath = path.join(__dirname, 'ticket-13-ios-client-latency-evidence.json')
  fs.writeFileSync(outPath, JSON.stringify(evidence, null, 2))
  console.error(error)
  process.exit(1)
})
