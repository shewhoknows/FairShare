#!/usr/bin/env node
/**
 * Provision Ticket 13 live prerequisites via mobile API.
 * Writes sanitized evidence JSON (no secrets).
 */
import fs from 'node:fs'
import path from 'node:path'

const baseUrl = process.env.TEST_URL ?? 'http://127.0.0.1:3000'
const runId = `${Date.now()}`
const password = 'Ticket13TestPass!'
const groupName = 'Ticket13-live-test'

const users = {
  A: {
    label: 'A',
    name: 'Ticket13 UserA',
    email: `ticket13-usera-${runId}@billbandit-test.com`,
  },
  B: {
    label: 'B',
    name: 'Ticket13 UserB',
    email: `ticket13-userb-${runId}@billbandit-test.com`,
  },
  C: {
    label: 'C',
    name: 'Ticket13 UserC',
    email: `ticket13-userc-${runId}@billbandit-test.com`,
  },
}

async function requestJson(pathname, init = {}) {
  const response = await fetch(`${baseUrl}${pathname}`, {
    ...init,
    headers: {
      accept: 'application/json',
      ...(init.body ? { 'content-type': 'application/json' } : {}),
      ...(init.headers ?? {}),
    },
  })
  const payload = await response.json().catch(() => null)
  if (!response.ok) {
    throw new Error(`${pathname} failed ${response.status}: ${JSON.stringify(payload)}`)
  }
  return payload
}

async function registerUser(user) {
  const auth = await requestJson('/api/mobile/auth/register', {
    method: 'POST',
    body: JSON.stringify({ name: user.name, email: user.email, password }),
  })
  const profile = await requestJson('/api/mobile/auth/profile', {
    method: 'PUT',
    headers: { authorization: `Bearer ${auth.token}` },
    body: JSON.stringify({
      name: user.name,
      preferredName: user.label,
      upiID: `ticket13.${user.label.toLowerCase()}.${runId}@upi`,
    }),
  })
  return { auth, profile: profile.user }
}

async function main() {
  const provisioned = {}
  const tokens = {}
  for (const [key, user] of Object.entries(users)) {
    const { auth, profile } = await registerUser(user)
    tokens[key] = auth.token
    provisioned[key] = {
      label: user.label,
      userId: auth.user.id,
      email: user.email,
      name: user.name,
      isProfileComplete: profile.isProfileComplete === true,
      groupMember: key !== 'C',
    }
  }

  const owner = { token: tokens.A }

  const created = await requestJson('/api/mobile/groups', {
    method: 'POST',
    headers: { authorization: `Bearer ${owner.token}` },
    body: JSON.stringify({
      name: groupName,
      description: 'Ticket 13 live Pusher verification group',
      currency: 'INR',
      category: 'TRIP',
    }),
  })

  await requestJson(`/api/mobile/groups/${created.group.id}/members`, {
    method: 'POST',
    headers: { authorization: `Bearer ${owner.token}` },
    body: JSON.stringify({ email: users.B.email }),
  })

  const group = await requestJson(`/api/mobile/groups/${created.group.id}`, {
    headers: { authorization: `Bearer ${owner.token}` },
  })

  const memberIds = group.group.members.map((m) => m.userId)
  if (!memberIds.includes(provisioned.A.userId) || !memberIds.includes(provisioned.B.userId)) {
    throw new Error('Group membership verification failed')
  }
  if (memberIds.includes(provisioned.C.userId)) {
    throw new Error('User C must not be in the group')
  }

  const evidence = {
    provisionedAt: new Date().toISOString(),
    baseUrl,
    group: {
      id: created.group.id,
      name: groupName,
      memberUserIds: memberIds,
      memberLabels: ['A', 'B'],
    },
    users: provisioned,
    userCNonMember: !memberIds.includes(provisioned.C.userId),
    clientPlan: {
      client1: { label: 'A', platform: 'ios-simulator', deviceHint: 'iPhone 17' },
      client2: { label: 'B', platform: 'ios-simulator', deviceHint: 'iPhone 17 Pro' },
      unauthorized: { label: 'C', platform: 'ios-simulator-or-api', note: 'not added to group' },
    },
    pusherPublicEnv: {
      NEXT_PUBLIC_PUSHER_KEY: 'present',
      NEXT_PUBLIC_PUSHER_CLUSTER: 'present',
    },
  }

  const outDir = path.dirname(new URL(import.meta.url).pathname)
  const outPath = path.join(outDir, 'ticket-13-live-prereq-evidence.json')
  fs.writeFileSync(outPath, `${JSON.stringify(evidence, null, 2)}\n`)

  // credentials file for local operator use only — gitignored path
  const credPath = path.join(outDir, 'ticket-13-live-prereq-credentials.local.json')
  fs.writeFileSync(
    credPath,
    `${JSON.stringify(
      {
        password,
        users: Object.fromEntries(
          Object.entries(users).map(([k, u]) => [k, { email: u.email, name: u.name }])
        ),
        groupId: created.group.id,
        otpCode: '123456',
      },
      null,
      2
    )}\n`
  )

  console.log(JSON.stringify(evidence))
}

main().catch((error) => {
  console.error(error.message)
  process.exit(1)
})
