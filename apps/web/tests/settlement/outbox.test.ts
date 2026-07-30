import assert from 'node:assert/strict'
import type { CallerAccess } from '../../lib/settlement/access/matrix'
import { validateRealtimeChannelAccess } from '../../lib/settlement/outbox/auth'
import {
  bootstrapSettlementOutbox,
  resetOutboxBootstrapForTests,
} from '../../lib/settlement/outbox/bootstrap'
import {
  computeBackoffMs,
  drainOutboxOnce,
  isOutboxDispatcherRunning,
  startOutboxDispatcher,
  stopOutboxDispatcher,
} from '../../lib/settlement/outbox/dispatcher'
import {
  createDefaultPusherAdapter,
  hasPusherCredentials,
  isRealtimeConfigured,
  privateChannelName,
  resetPusherClientForTests,
  sanitizePusherPayload,
  setPusherAdapter,
} from '../../lib/settlement/outbox/pusher'

function activeMemberAccess(): CallerAccess {
  return {
    userId: 'u1',
    isActiveMember: true,
    isAdmin: false,
    participantId: 'p1',
    participantStatus: 'ACTIVE',
    hasUnsettledPosition: false,
  }
}

function departedNonzeroAccess(): CallerAccess {
  return {
    userId: 'u2',
    isActiveMember: false,
    isAdmin: false,
    participantId: 'p2',
    participantStatus: 'DEPARTED',
    hasUnsettledPosition: true,
  }
}

function departedZeroAccess(): CallerAccess {
  return {
    userId: 'u3',
    isActiveMember: false,
    isAdmin: false,
    participantId: 'p3',
    participantStatus: 'DEPARTED',
    hasUnsettledPosition: false,
  }
}

function nonmemberAccess(): CallerAccess {
  return {
    userId: 'u4',
    isActiveMember: false,
    isAdmin: false,
    participantId: null,
    participantStatus: null,
    hasUnsettledPosition: false,
  }
}

function withPusherEnv() {
  process.env.PUSHER_APP_ID = 'test-app'
  process.env.PUSHER_KEY = 'test-key'
  process.env.PUSHER_SECRET = 'test-secret'
  process.env.PUSHER_CLUSTER = 'mt1'
}

function clearPusherEnv() {
  delete process.env.PUSHER_APP_ID
  delete process.env.PUSHER_KEY
  delete process.env.PUSHER_SECRET
  delete process.env.PUSHER_CLUSTER
}

function testPayloadSanitization() {
  const payload = sanitizePusherPayload({
    eventType: 'settlement_created',
    groupId: 'group-1',
    recordId: 'rec-1',
    version: 2,
  })
  assert.deepEqual(Object.keys(payload).sort(), ['eventType', 'groupId', 'recordId', 'version'])
  assert.equal((payload as { amount?: unknown }).amount, undefined)
}

function testBackoffBounds() {
  const first = computeBackoffMs(0)
  assert.ok(first >= 1000 && first <= 1250)
  const low = computeBackoffMs(1)
  assert.ok(low >= 2000 && low <= 2250)
  const high = computeBackoffMs(10)
  assert.ok(high >= 60_000 && high <= 60_250)
}

function testChannelAuthorizationMatrix() {
  const groupId = 'group-abc'
  const channel = privateChannelName(groupId)

  assert.equal(validateRealtimeChannelAccess(groupId, channel, activeMemberAccess()).ok, true)
  assert.equal(validateRealtimeChannelAccess(groupId, channel, departedNonzeroAccess()).ok, true)
  assert.equal(validateRealtimeChannelAccess(groupId, channel, departedZeroAccess()).ok, false)
  assert.equal(validateRealtimeChannelAccess(groupId, channel, nonmemberAccess()).ok, false)

  const wrongChannel = validateRealtimeChannelAccess(groupId, 'private-group-other-settle-up', activeMemberAccess())
  assert.equal(wrongChannel.ok, false)
  if (!wrongChannel.ok) assert.equal(wrongChannel.status, 403)
}

async function testFakeAdapterPublish() {
  const published: Array<Record<string, unknown>> = []
  withPusherEnv()
  setPusherAdapter({
    async publish(_channel, payload) {
      published.push(payload)
    },
  })

  assert.equal(isRealtimeConfigured(), true)
  assert.equal(hasPusherCredentials(), true)

  setPusherAdapter(null)
  assert.equal(isRealtimeConfigured(), false)
  clearPusherEnv()
}

async function testBootstrapStartsDispatcherWhenConfigured() {
  stopOutboxDispatcher()
  resetOutboxBootstrapForTests()
  setPusherAdapter(null)
  resetPusherClientForTests()

  withPusherEnv()
  setPusherAdapter({
    async publish() {},
  })

  bootstrapSettlementOutbox()
  assert.equal(isOutboxDispatcherRunning(), true)

  stopOutboxDispatcher()
  setPusherAdapter(null)
  resetOutboxBootstrapForTests()
  resetPusherClientForTests()
  clearPusherEnv()
}

async function testBootstrapIdleWithoutCredentials() {
  stopOutboxDispatcher()
  resetOutboxBootstrapForTests()
  setPusherAdapter(null)
  clearPusherEnv()

  bootstrapSettlementOutbox()
  assert.equal(isOutboxDispatcherRunning(), false)

  resetOutboxBootstrapForTests()
}

async function testDrainSkipsWhenUnconfigured() {
  stopOutboxDispatcher()
  setPusherAdapter(null)
  clearPusherEnv()

  const published = await drainOutboxOnce()
  assert.equal(published, 0)
}

async function testPublishFailureSchedulesRetry() {
  if (!process.env.DATABASE_URL) {
    console.log('skip publish failure integration: DATABASE_URL not set')
    return
  }

  const { prisma } = await import('../../lib/prisma')

  stopOutboxDispatcher()
  resetOutboxBootstrapForTests()
  setPusherAdapter(null)
  resetPusherClientForTests()
  withPusherEnv()

  let attempts = 0
  setPusherAdapter({
    async publish() {
      attempts++
      throw new Error('provider_down')
    },
  })

  const group = await prisma.group.findFirst({ select: { id: true } })
  if (!group) {
    console.log('skip publish failure integration: no groups in database')
    clearPusherEnv()
    setPusherAdapter(null)
    return
  }

  const row = await prisma.settlementOutbox.create({
    data: {
      groupId: group.id,
      recordId: `test-${Date.now()}`,
      eventType: 'test_publish_failure',
      version: 999_999,
    },
  })

  await drainOutboxOnce('test-worker')
  const updated = await prisma.settlementOutbox.findUniqueOrThrow({ where: { id: row.id } })
  assert.equal(updated.state, 'PENDING')
  assert.equal(updated.failureCode, 'PUBLISH_FAILED')
  assert.ok(updated.attemptCount >= 1)
  assert.ok(updated.nextAttemptAt.getTime() > Date.now())
  assert.equal(attempts, 1)

  await prisma.settlementOutbox.delete({ where: { id: row.id } })
  setPusherAdapter(null)
  clearPusherEnv()
}

async function testExpiredLeaseRecovery() {
  if (!process.env.DATABASE_URL) {
    console.log('skip expired lease integration: DATABASE_URL not set')
    return
  }

  const { prisma } = await import('../../lib/prisma')

  stopOutboxDispatcher()
  setPusherAdapter(null)
  resetPusherClientForTests()
  withPusherEnv()

  const publishedChannels: string[] = []
  setPusherAdapter({
    async publish(channel) {
      publishedChannels.push(channel)
    },
  })

  const group = await prisma.group.findFirst({ select: { id: true } })
  if (!group) {
    console.log('skip expired lease integration: no groups in database')
    clearPusherEnv()
    setPusherAdapter(null)
    return
  }

  const row = await prisma.settlementOutbox.create({
    data: {
      groupId: group.id,
      recordId: `test-${Date.now()}`,
      eventType: 'test_expired_lease',
      version: 999_998,
      state: 'LEASED',
      leaseOwner: 'stale-worker',
      leaseExpiresAt: new Date(Date.now() - 60_000),
      nextAttemptAt: new Date(Date.now() - 60_000),
    },
  })

  const count = await drainOutboxOnce('recovery-worker')
  assert.ok(count >= 1)

  const updated = await prisma.settlementOutbox.findUniqueOrThrow({ where: { id: row.id } })
  assert.equal(updated.state, 'PUBLISHED')
  assert.ok(publishedChannels.length >= 1)

  await prisma.settlementOutbox.delete({ where: { id: row.id } })
  setPusherAdapter(null)
  clearPusherEnv()
}

function testDefaultAdapterFactory() {
  withPusherEnv()
  const adapter = createDefaultPusherAdapter()
  assert.equal(typeof adapter.publish, 'function')
  resetPusherClientForTests()
  clearPusherEnv()
}

async function main() {
  testPayloadSanitization()
  testBackoffBounds()
  testChannelAuthorizationMatrix()
  await testFakeAdapterPublish()
  await testBootstrapStartsDispatcherWhenConfigured()
  await testBootstrapIdleWithoutCredentials()
  await testDrainSkipsWhenUnconfigured()
  testDefaultAdapterFactory()
  await testPublishFailureSchedulesRetry()
  await testExpiredLeaseRecovery()
  stopOutboxDispatcher()
  resetOutboxBootstrapForTests()
  setPusherAdapter(null)
  clearPusherEnv()
  console.log('settlement outbox tests passed')
}

main().catch((error) => {
  console.error(error)
  process.exit(1)
})
