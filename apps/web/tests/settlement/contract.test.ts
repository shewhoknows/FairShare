import assert from 'node:assert/strict'
import { parseDecimalToMinorUnits, formatMinorUnits, amountsEqual } from '../../lib/settlement/money/canonical'
import { getCurrencyExponent, isSupportedCurrency } from '../../lib/settlement/money/registry'
import { buildPlanTransferId } from '../../lib/settlement/money/transfer-id'
import { buildDirectPlan, buildSimplifiedPlan } from '../../lib/settlement/ledger/projections'
import type { GroupLedgerInput } from '../../lib/settlement/ledger/types'

function fixtureLedger(overrides: Partial<GroupLedgerInput> = {}): GroupLedgerInput {
  return {
    groupId: 'group-1',
    settlementVersion: 1,
    simplifyDebts: true,
    participants: [
      { id: 'p-a', userId: 'u-a', displayName: 'A', status: 'ACTIVE' },
      { id: 'p-b', userId: 'u-b', displayName: 'B', status: 'ACTIVE' },
      { id: 'p-c', userId: 'u-c', displayName: 'C', status: 'ACTIVE' },
    ],
    expenses: [
      {
        id: 'e1',
        paidByUserId: 'u-b',
        currency: 'USD',
        amountMinorUnits: 1000n,
        currencyExponent: 2,
        splits: [
          { id: 's1', userId: 'u-a', amountMinorUnits: 1000n, currencyExponent: 2 },
        ],
      },
      {
        id: 'e2',
        paidByUserId: 'u-c',
        currency: 'USD',
        amountMinorUnits: 1000n,
        currencyExponent: 2,
        splits: [
          { id: 's2', userId: 'u-b', amountMinorUnits: 1000n, currencyExponent: 2 },
        ],
      },
    ],
    settlements: [],
    ...overrides,
  }
}

function testMoneyRegistry() {
  assert.equal(getCurrencyExponent('usd'), 2)
  assert.equal(getCurrencyExponent('JPY'), 0)
  assert.equal(getCurrencyExponent('KWD'), 3)
  assert.equal(getCurrencyExponent('XXX'), null)
  assert.equal(isSupportedCurrency('INR'), true)
  assert.equal(isSupportedCurrency('ZZZ'), false)
}

function testCanonicalConversion() {
  const usd = parseDecimalToMinorUnits('10.50', 'USD')
  assert.ok(!('code' in usd))
  if ('code' in usd) return
  assert.equal(usd.minorUnits, 1050n)
  assert.equal(formatMinorUnits(usd), '10.50')

  const jpy = parseDecimalToMinorUnits('250', 'JPY')
  assert.ok(!('code' in jpy))
  if ('code' in jpy) return
  assert.equal(jpy.minorUnits, 250n)

  const kwd = parseDecimalToMinorUnits('1.234', 'KWD')
  assert.ok(!('code' in kwd))
  if ('code' in kwd) return
  assert.equal(kwd.minorUnits, 1234n)

  const bad = parseDecimalToMinorUnits('1.234', 'USD')
  assert.equal(bad.code, 'NONREPRESENTABLE')

  const unsupported = parseDecimalToMinorUnits('1.00', 'ZZZ')
  assert.equal(unsupported.code, 'UNSUPPORTED_CURRENCY')
}

function testTransferIdStability() {
  const amount = { currencyCode: 'USD', currencyExponent: 2, minorUnits: 1000n }
  const a = buildPlanTransferId({
    groupId: 'g1',
    settlementVersion: 3,
    mode: 'SIMPLIFIED',
    amount,
    payerParticipantId: 'p1',
    recipientParticipantId: 'p2',
  })
  const b = buildPlanTransferId({
    groupId: 'g1',
    settlementVersion: 3,
    mode: 'SIMPLIFIED',
    amount,
    payerParticipantId: 'p1',
    recipientParticipantId: 'p2',
  })
  assert.equal(a, b)
  assert.notEqual(a.length, 0)
}

function testChainedDebtProjection() {
  const ledger = fixtureLedger()
  const simplified = buildSimplifiedPlan(ledger)
  assert.equal(simplified.length, 1)
  assert.equal(simplified[0].payerParticipantId, 'p-a')
  assert.equal(simplified[0].recipientParticipantId, 'p-c')
  assert.equal(simplified[0].amount.minorUnits, 1000n)

  const direct = buildDirectPlan(ledger)
  assert.equal(direct.length, 2)
}

function testReciprocalNetting() {
  const ledger = fixtureLedger({
    expenses: [
      {
        id: 'e1',
        paidByUserId: 'u-b',
        currency: 'USD',
        amountMinorUnits: 1000n,
        currencyExponent: 2,
        splits: [{ id: 's1', userId: 'u-a', amountMinorUnits: 1000n, currencyExponent: 2 }],
      },
      {
        id: 'e2',
        paidByUserId: 'u-a',
        currency: 'USD',
        amountMinorUnits: 400n,
        currencyExponent: 2,
        splits: [{ id: 's2', userId: 'u-b', amountMinorUnits: 400n, currencyExponent: 2 }],
      },
    ],
  })
  const direct = buildDirectPlan(ledger)
  assert.equal(direct.length, 1)
  assert.equal(direct[0].amount.minorUnits, 600n)
}

function testSimplifiedSettlementDoesNotReappearAsDirectDebt() {
  const ledger = fixtureLedger({
    settlements: [
      {
        id: 't1',
        payerParticipantId: 'p-a',
        recipientParticipantId: 'p-c',
        amount: { currencyCode: 'USD', currencyExponent: 2, minorUnits: 1000n },
        mode: 'SIMPLIFIED',
        createdAt: new Date('2024-01-01'),
        reversed: false,
        snapshot: null,
      },
    ],
  })
  const direct = buildDirectPlan({ ...ledger, simplifyDebts: false })
  assert.equal(direct.length, 0)
}

function testDirectSimplifiedNetBalanceParity() {
  const ledger = fixtureLedger()
  const direct = buildDirectPlan(ledger)
  const simplified = buildSimplifiedPlan(ledger)

  const net = (transfers: typeof direct) => {
    const map = new Map<string, bigint>()
    for (const t of transfers) {
      map.set(t.payerParticipantId, (map.get(t.payerParticipantId) ?? 0n) - t.amount.minorUnits)
      map.set(t.recipientParticipantId, (map.get(t.recipientParticipantId) ?? 0n) + t.amount.minorUnits)
    }
    return map
  }

  const d = net(direct)
  const s = net(simplified)
  for (const [participantId, value] of d) {
    assert.equal(value, s.get(participantId) ?? 0n)
  }
}

function main() {
  testMoneyRegistry()
  testCanonicalConversion()
  testTransferIdStability()
  testChainedDebtProjection()
  testReciprocalNetting()
  testSimplifiedSettlementDoesNotReappearAsDirectDebt()
  testDirectSimplifiedNetBalanceParity()
  console.log('settlement contract tests passed')
}

main()
