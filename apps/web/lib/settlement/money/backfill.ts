import { prisma } from '@/lib/prisma'
import { floatToMinorUnits } from './canonical'
import type { MoneyConversionError } from './canonical'

type BackfillResult = {
  expensesUpdated: number
  splitsUpdated: number
  transactionsUpdated: number
  issues: number
}

async function recordIssue(
  tableName: string,
  recordId: string,
  groupId: string | null,
  currencyCode: string | null,
  reason: string,
  floatValue: string | null
) {
  await prisma.moneyMigrationIssue.create({
    data: { tableName, recordId, groupId, currencyCode, reason, floatValue },
  })
}

function issueReason(error: MoneyConversionError): string {
  return error.code
}

export async function backfillExactMoney(): Promise<BackfillResult> {
  let expensesUpdated = 0
  let splitsUpdated = 0
  let transactionsUpdated = 0
  let issues = 0

  const expenses = await prisma.expense.findMany({
    select: { id: true, amount: true, currency: true, groupId: true, amountMinorUnits: true },
  })
  for (const expense of expenses) {
    if (expense.amountMinorUnits !== null) continue
    const converted = floatToMinorUnits(expense.amount, expense.currency)
    if ('code' in converted) {
      await recordIssue('Expense', expense.id, expense.groupId, expense.currency, issueReason(converted), String(expense.amount))
      issues++
      continue
    }
    await prisma.expense.update({
      where: { id: expense.id },
      data: {
        amountMinorUnits: converted.minorUnits,
        currencyExponent: converted.currencyExponent,
      },
    })
    expensesUpdated++
  }

  const splits = await prisma.expenseSplit.findMany({
    select: {
      id: true,
      amount: true,
      amountMinorUnits: true,
      expense: { select: { currency: true, groupId: true } },
    },
  })
  for (const split of splits) {
    if (split.amountMinorUnits !== null) continue
    const converted = floatToMinorUnits(split.amount, split.expense.currency)
    if ('code' in converted) {
      await recordIssue('ExpenseSplit', split.id, split.expense.groupId, split.expense.currency, issueReason(converted), String(split.amount))
      issues++
      continue
    }
    await prisma.expenseSplit.update({
      where: { id: split.id },
      data: {
        amountMinorUnits: converted.minorUnits,
        currencyExponent: converted.currencyExponent,
      },
    })
    splitsUpdated++
  }

  const transactions = await prisma.transaction.findMany({
    select: { id: true, amount: true, currency: true, groupId: true, amountMinorUnits: true },
  })
  for (const txn of transactions) {
    if (txn.amountMinorUnits !== null) continue
    const converted = floatToMinorUnits(txn.amount, txn.currency)
    if ('code' in converted) {
      await recordIssue('Transaction', txn.id, txn.groupId, txn.currency, issueReason(converted), String(txn.amount))
      issues++
      continue
    }
    await prisma.transaction.update({
      where: { id: txn.id },
      data: {
        amountMinorUnits: converted.minorUnits,
        currencyExponent: converted.currencyExponent,
      },
    })
    transactionsUpdated++
  }

  return { expensesUpdated, splitsUpdated, transactionsUpdated, issues }
}

export async function groupHasMoneyIssues(groupId: string): Promise<boolean> {
  const count = await prisma.moneyMigrationIssue.count({ where: { groupId } })
  return count > 0
}
