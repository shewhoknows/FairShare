#!/usr/bin/env tsx
/**
 * Post-migration backfill for shared Settle Up foundation data.
 * - Exact money minor-unit columns
 * - Stable group participants
 * - Transaction participant links
 */
import { prisma } from '../lib/prisma'
import { backfillExactMoney } from '../lib/settlement/money/backfill'
import { ensureParticipantsForGroup } from '../lib/settlement/participants/service'
import { linkTransactionParticipants } from '../lib/settlement/participants/service'

async function main() {
  console.log('[settlement-backfill] starting exact money backfill')
  const money = await backfillExactMoney()
  console.log('[settlement-backfill] money', money)

  const groups = await prisma.group.findMany({ select: { id: true } })
  for (const group of groups) {
    await ensureParticipantsForGroup(group.id)
  }
  console.log(`[settlement-backfill] ensured participants for ${groups.length} groups`)

  const transactions = await prisma.transaction.findMany({
    where: { groupId: { not: null } },
    select: { id: true, groupId: true, senderId: true, receiverId: true, payerParticipantId: true },
  })
  let linked = 0
  for (const txn of transactions) {
    if (!txn.groupId || txn.payerParticipantId) continue
    await linkTransactionParticipants(txn.id, txn.groupId, txn.senderId, txn.receiverId)
    linked++
  }
  console.log(`[settlement-backfill] linked ${linked} transaction participant references`)
}

main()
  .catch((error) => {
    console.error('[settlement-backfill] failed', error)
    process.exit(1)
  })
  .finally(async () => {
    await prisma.$disconnect()
  })
