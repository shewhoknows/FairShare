import { createHash } from 'crypto'
import { executeSettlement, type SettleCommandInput } from '../commands/settle'
import { SettlementCommandError } from '../commands/core'
import { floatToMinorUnits } from '../money/canonical'

export type LegacyTransactionInput = {
  groupId: string
  userId: string
  senderId: string
  receiverId: string
  amount: number
  currency: string
  note?: string
  route: '/api/transactions' | '/api/mobile/transactions'
}

function legacyOperationKey(input: LegacyTransactionInput, planTransferId: string, requestHash: string): string {
  const canonical = createHash('sha256')
    .update(
      [
        input.route,
        input.groupId,
        input.userId,
        planTransferId,
        requestHash,
      ].join('\n')
    )
    .digest('hex')
  return `legacy:${canonical}`
}

export async function adaptLegacyGroupSettlement(input: LegacyTransactionInput) {
  if (!input.groupId) {
    throw new SettlementCommandError('GROUP_REQUIRED', 400)
  }

  const converted = floatToMinorUnits(input.amount, input.currency)
  if ('code' in converted) {
    throw new SettlementCommandError(converted.code, 400)
  }

  const { prisma } = await import('@/lib/prisma')
  const { ensureParticipantsForGroup } = await import('../participants/service')
  const { loadGroupLedger } = await import('../ledger/load')
  const { buildPlan } = await import('../ledger/projections')

  await ensureParticipantsForGroup(input.groupId)
  const ledger = await loadGroupLedger(input.groupId)
  const transfers = buildPlan(ledger)

  const payer = ledger.participants.find((p) => p.userId === input.senderId)
  const recipient = ledger.participants.find((p) => p.userId === input.receiverId)
  if (!payer || !recipient) {
    throw new SettlementCommandError('PARTICIPANT_NOT_FOUND', 404)
  }

  const match = transfers.find(
    (t) =>
      t.payerParticipantId === payer.id &&
      t.recipientParticipantId === recipient.id &&
      t.amount.minorUnits === converted.minorUnits &&
      t.amount.currencyCode === converted.currencyCode
  )

  if (!match) {
    throw new SettlementCommandError('TRANSFER_MISMATCH', 409, { requiresReconfirmation: true })
  }

  const requestHash = createHash('sha256')
    .update(JSON.stringify({ senderId: input.senderId, receiverId: input.receiverId, amount: input.amount, currency: input.currency, note: input.note ?? null }))
    .digest('hex')

  const command: SettleCommandInput = {
    groupId: input.groupId,
    userId: input.userId,
    idempotencyKey: legacyOperationKey(input, match.planTransferId, requestHash),
    expectedVersion: ledger.settlementVersion,
    planTransferId: match.planTransferId,
    payerParticipantId: payer.id,
    recipientParticipantId: recipient.id,
    currencyCode: converted.currencyCode,
    currencyExponent: converted.currencyExponent,
    minorUnits: converted.minorUnits,
    note: input.note,
  }

  return executeSettlement(command)
}
