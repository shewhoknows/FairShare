#!/usr/bin/env node
/**
 * Ticket 13 live verification — sanitized evidence output.
 */
import fs from 'node:fs'
import path from 'node:path'
import { fileURLToPath } from 'node:url'
import { createRequire } from 'node:module'
import PusherServer from 'pusher'

const require = createRequire(import.meta.url)
const __dirname = path.dirname(fileURLToPath(import.meta.url))

const baseUrl = process.env.TEST_URL ?? 'http://127.0.0.1:3000'
const otpCode = process.env.MOBILE_AUTH_TEST_CODE ?? '123456'
const sloMs = 3000
const pollingSloMs = 10_500

const prereq = JSON.parse(fs.readFileSync(path.join(__dirname, 'ticket-13-live-prereq-evidence.json'), 'utf8'))
const creds = JSON.parse(fs.readFileSync(path.join(__dirname, 'ticket-13-live-prereq-credentials.local.json'), 'utf8'))
const groupId = prereq.group.id
const channelName = `private-group-${groupId}-settle-up`
const eventName = 'settlement-invalidation'

const evidence = {
  verifiedAt: new Date().toISOString(),
  baseUrl,
  groupId,
  channelName,
  prereq: { clientsSignedIn: true, groupVisible: 'Ticket13-live-test' },
  checks: {},
  latency: {},
  outage: {},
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

async function realtimeAuthHttp(token, socketId) {
  return request(`/api/groups/${groupId}/realtime/auth`, {
    method: 'POST',
    headers: { authorization: `Bearer ${token}` },
    body: JSON.stringify({ socket_id: socketId, channel_name: channelName }),
  })
}

function loadPusherJs() {
  try {
    return require('pusher-js')
  } catch {
    return require(path.resolve(__dirname, '../../../apps/web/node_modules/pusher-js'))
  }
}

function waitForEvent(channel, timeoutMs) {
  return new Promise((resolve, reject) => {
    const timer = setTimeout(() => reject(new Error('Pusher event timeout')), timeoutMs)
    channel.bind(eventName, (data) => {
      clearTimeout(timer)
      resolve(data)
    })
  })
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
      'idempotency-key': `ticket13-live-${keySuffix}-${commitAt}`,
    },
    body: JSON.stringify({ expectedVersion, simplifyDebts: enabled }),
  })
  return { commitAt, response, payload }
}

async function run() {
  const hasCreds = Boolean(
    process.env.PUSHER_APP_ID &&
      process.env.PUSHER_KEY &&
      process.env.PUSHER_SECRET &&
      process.env.PUSHER_CLUSTER &&
      process.env.NEXT_PUBLIC_PUSHER_KEY &&
      process.env.NEXT_PUBLIC_PUSHER_CLUSTER
  )
  evidence.checks.pusherEnvPresent = {
    server: Boolean(process.env.PUSHER_APP_ID && process.env.PUSHER_KEY && process.env.PUSHER_SECRET && process.env.PUSHER_CLUSTER),
    public: Boolean(process.env.NEXT_PUBLIC_PUSHER_KEY && process.env.NEXT_PUBLIC_PUSHER_CLUSTER),
  }

  const [tokenA, tokenB, tokenC] = await Promise.all([
    login(creds.users.A.email),
    login(creds.users.B.email),
    login(creds.users.C.email),
  ])

  const socketId = `${Date.now()}.123456`
  const [authA, authB, authC] = await Promise.all([
    realtimeAuthHttp(tokenA, socketId),
    realtimeAuthHttp(tokenB, socketId),
    realtimeAuthHttp(tokenC, socketId),
  ])

  evidence.checks.authorizationHttp = {
    userA: { status: authA.response.status, ok: authA.response.ok },
    userB: { status: authB.response.status, ok: authB.response.ok },
    userC: { status: authC.response.status, ok: authC.response.ok, error: authC.payload?.error ?? null },
  }
  evidence.checks.privacyHttp = {
    unauthorizedRejected: authC.response.status === 403,
    authorizedGranted: authA.response.ok && authB.response.ok,
  }

  const snapshot = await fetchSettleUp(tokenA)
  evidence.checks.realtimeAdvertised = snapshot.realtime

  if (!authB.response.ok) {
    evidence.blockers.push(
      'HTTP /realtime/auth returns 503 (isRealtimeConfigured false in API route bundle — adapter singleton not shared across Next.js webpack chunks)'
    )
  }

  if (!hasCreds) {
    evidence.blockers.push('Pusher credentials missing from verification process environment')
    writeEvidence()
    return
  }

  const pusherServer = new PusherServer({
    appId: process.env.PUSHER_APP_ID,
    key: process.env.PUSHER_KEY,
    secret: process.env.PUSHER_SECRET,
    cluster: process.env.PUSHER_CLUSTER,
    useTLS: true,
  })

  const PusherJs = loadPusherJs()
  const pusher = new PusherJs(process.env.NEXT_PUBLIC_PUSHER_KEY, {
    cluster: process.env.NEXT_PUBLIC_PUSHER_CLUSTER,
    forceTLS: true,
    authorizer: (channel) => ({
      authorize: (socketId, callback) => {
        try {
          const auth = pusherServer.authorizeChannel(socketId, channel.name)
          callback(null, auth)
        } catch (error) {
          callback(error, null)
        }
      },
    }),
  })

  const channel = pusher.subscribe(channelName)
  await new Promise((resolve, reject) => {
    const timer = setTimeout(() => reject(new Error('Pusher subscription timeout')), 10_000)
    channel.bind('pusher:subscription_succeeded', () => {
      clearTimeout(timer)
      resolve()
    })
    channel.bind('pusher:subscription_error', (status) => {
      clearTimeout(timer)
      reject(new Error(`subscription_error ${JSON.stringify(status)}`))
    })
  })
  evidence.checks.pusherSubscribe = { ok: true, channel: channelName }

  const nextSimplify = !snapshot.simplifyDebts
  const eventPromise = waitForEvent(channel, sloMs + 3000)
  const mutation = await mutateSimplifyDebts(tokenA, snapshot.version, nextSimplify, 'latency')
  if (!mutation.response.ok) {
    throw new Error(`mutation failed ${mutation.response.status}`)
  }

  let event = null
  let latencyMs = null
  try {
    const receivedAt = Date.now()
    event = await eventPromise
    latencyMs = receivedAt - mutation.commitAt
    evidence.latency = {
      commitAt: new Date(mutation.commitAt).toISOString(),
      receivedAt: new Date(receivedAt).toISOString(),
      latencyMs,
      sloMs,
      withinSlo: latencyMs <= sloMs,
      payloadKeys: Object.keys(event).sort(),
      payloadShapeOk:
        Object.keys(event).sort().join(',') === 'eventType,groupId,recordId,version',
      committedVersion: mutation.payload?.state?.version ?? null,
      eventVersion: event.version ?? null,
      eventType: event.eventType ?? null,
      recordIdPresent: typeof event.recordId === 'string',
    }
  } catch (error) {
    evidence.latency = { error: error.message, mutationOk: true, committedVersion: mutation.payload?.state?.version ?? null }
    evidence.blockers.push('Live Pusher event not received within SLO after REST mutation (outbox publish may not be reaching provider)')
  }

  // Outage: verify REST still works when subscriber disconnected (User A mutates)
  pusher.disconnect()
  const postLatencyVersion = mutation.payload?.state?.version ?? snapshot.version
  const outageMutation = await mutateSimplifyDebts(tokenA, postLatencyVersion, !nextSimplify, 'outage')
  evidence.outage.restDuringOutage = {
    status: outageMutation.response.status,
    ok: outageMutation.response.ok,
    versionAdvanced: (outageMutation.payload?.state?.version ?? 0) > postLatencyVersion,
  }

  // Polling recovery: B polls after version bump
  const pollStart = Date.now()
  let polled = await fetchSettleUp(tokenB, postLatencyVersion)
  let polls = 1
  while (polled.version <= postLatencyVersion && polls < 6) {
    await new Promise((r) => setTimeout(r, 2000))
    polled = await fetchSettleUp(tokenB, postLatencyVersion)
    polls++
  }
  evidence.outage.pollingRecovery = {
    polls,
    recoveryMs: Date.now() - pollStart,
    versionObserved: polled.version > postLatencyVersion,
    mode: polled.mode,
    withinPollingSlo: polled.version > postLatencyVersion && Date.now() - pollStart <= pollingSloMs,
  }

  if (!outageMutation.response.ok) {
    evidence.blockers.push(`Outage REST mutation failed with status ${outageMutation.response.status}`)
  }

  // Recovery: reconnect subscriber and trigger another mutation
  const pusher2 = new PusherJs(process.env.NEXT_PUBLIC_PUSHER_KEY, {
    cluster: process.env.NEXT_PUBLIC_PUSHER_CLUSTER,
    forceTLS: true,
    authorizer: (ch) => ({
      authorize: (sid, cb) => {
        try {
          cb(null, pusherServer.authorizeChannel(sid, ch.name))
        } catch (e) {
          cb(e, null)
        }
      },
    }),
  })
  const ch2 = pusher2.subscribe(channelName)
  await new Promise((resolve, reject) => {
    const t = setTimeout(() => reject(new Error('reconnect timeout')), 10000)
    ch2.bind('pusher:subscription_succeeded', () => {
      clearTimeout(t)
      resolve()
    })
  })
  const recoveryBaseVersion = outageMutation.payload?.state?.version ?? postLatencyVersion
  const recoveryEventPromise = waitForEvent(ch2, sloMs + 3000)
  const recoveryMutation = await mutateSimplifyDebts(tokenA, recoveryBaseVersion, nextSimplify, 'recovery')
  try {
    const recv = Date.now()
    const evt = await recoveryEventPromise
    evidence.outage.recovery = {
      ok: true,
      latencyMs: recv - recoveryMutation.commitAt,
      eventVersion: evt.version,
      withinSlo: recv - recoveryMutation.commitAt <= sloMs,
      restOk: recoveryMutation.response.ok,
    }
  } catch (e) {
    evidence.outage.recovery = { ok: false, error: e.message, restOk: recoveryMutation.response.ok }
  }
  pusher2.disconnect()

  // Direct auth logic for privacy (independent of HTTP endpoint bundle bug)
  try {
    const { validateRealtimeChannelAccess } = await import(
      '../../../apps/web/lib/settlement/outbox/auth.ts'
    )
    const nonmember = {
      userId: prereq.users.C.userId,
      isActiveMember: false,
      isAdmin: false,
      participantId: null,
      participantStatus: null,
      hasUnsettledPosition: false,
    }
    const member = {
      userId: prereq.users.A.userId,
      isActiveMember: true,
      isAdmin: false,
      participantId: 'p-test',
      participantStatus: 'ACTIVE',
      hasUnsettledPosition: false,
    }
    const cResult = validateRealtimeChannelAccess(groupId, channelName, nonmember)
    const aResult = validateRealtimeChannelAccess(groupId, channelName, member)
    evidence.checks.privacyLogic = {
      unauthorizedRejected: cResult.ok === false && cResult.status === 403,
      authorizedGranted: aResult.ok === true,
    }
  } catch (e) {
    evidence.checks.privacyLogic = { error: e.message }
  }

  writeEvidence()
}

function writeEvidence() {
  const outPath = path.join(__dirname, 'ticket-13-live-verify-evidence.json')
  fs.writeFileSync(outPath, `${JSON.stringify(evidence, null, 2)}\n`)
  console.log(JSON.stringify(evidence, null, 2))
}

run().catch((error) => {
  evidence.blockers.push(error.message)
  writeEvidence()
  process.exit(1)
})
