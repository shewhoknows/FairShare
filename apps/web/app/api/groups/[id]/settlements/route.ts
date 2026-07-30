import { NextRequest, NextResponse } from 'next/server'
import { getServerSession } from 'next-auth'
import { authOptions } from '@/lib/auth'
import { requireMobileSession } from '@/lib/mobile-auth'
import { executeSettlement } from '@/lib/settlement/commands/settle'
import { SettlementCommandError } from '@/lib/settlement/commands/core'
import { onSettlementCommandCommitted } from '@/lib/settlement/version/sources'
import { getSettleUpState } from '@/lib/settlement/read/sync'

async function resolveUserId(req: NextRequest): Promise<string | null> {
  const mobile = await requireMobileSession(req)
  if (mobile.session) return mobile.session.user.id
  const session = await getServerSession(authOptions)
  return session?.user.id ?? null
}

export async function POST(
  req: NextRequest,
  { params }: { params: { id: string } }
) {
  const userId = await resolveUserId(req)
  if (!userId) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })

  const idempotencyKey = req.headers.get('Idempotency-Key')
  if (!idempotencyKey) {
    return NextResponse.json({ error: 'Idempotency-Key required' }, { status: 400 })
  }

  try {
    const body = await req.json()
    const result = await executeSettlement({
      groupId: params.id,
      userId,
      idempotencyKey,
      expectedVersion: body.expectedVersion,
      planTransferId: body.planTransferId,
      payerParticipantId: body.payerParticipantId,
      recipientParticipantId: body.recipientParticipantId,
      currencyCode: body.currencyCode,
      currencyExponent: body.currencyExponent,
      minorUnits: BigInt(body.minorUnits),
      note: body.note,
    })
    await onSettlementCommandCommitted()
    const state = await getSettleUpState(params.id, userId)
    return NextResponse.json({ result, state }, { status: 201 })
  } catch (error) {
    if (error instanceof SettlementCommandError) {
      return NextResponse.json({ error: error.code, ...error.details }, { status: error.status })
    }
    console.error('[POST settlements]', error)
    return NextResponse.json({ error: 'Internal server error' }, { status: 500 })
  }
}
