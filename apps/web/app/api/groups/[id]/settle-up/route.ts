import { NextRequest, NextResponse } from 'next/server'
import { getServerSession } from 'next-auth'
import { authOptions } from '@/lib/auth'
import { requireMobileSession } from '@/lib/mobile-auth'
import { getSettleUpState } from '@/lib/settlement/read/sync'
import { SettlementCommandError } from '@/lib/settlement/commands/core'

async function resolveUserId(req: NextRequest): Promise<string | null> {
  const mobile = await requireMobileSession(req)
  if (mobile.session) return mobile.session.user.id
  const session = await getServerSession(authOptions)
  return session?.user.id ?? null
}

export async function GET(
  req: NextRequest,
  { params }: { params: { id: string } }
) {
  const userId = await resolveUserId(req)
  if (!userId) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })

  const afterVersionRaw = req.nextUrl.searchParams.get('afterVersion')
  const afterVersion = afterVersionRaw ? Number(afterVersionRaw) : null
  if (afterVersionRaw && Number.isNaN(afterVersion)) {
    return NextResponse.json({ error: 'Invalid version' }, { status: 400 })
  }

  try {
    const state = await getSettleUpState(params.id, userId, afterVersion)
    return NextResponse.json(state)
  } catch (error) {
    if (error instanceof Error && error.message === 'FORBIDDEN') {
      return NextResponse.json({ error: 'Forbidden' }, { status: 403 })
    }
    if (error instanceof Error && (error as { code?: string }).code === 'VERSION_AHEAD') {
      const snapshot = (error as { snapshot?: unknown }).snapshot
      return NextResponse.json({ error: 'VERSION_AHEAD', snapshot }, { status: 409 })
    }
    if (error instanceof SettlementCommandError) {
      return NextResponse.json({ error: error.code, ...error.details }, { status: error.status })
    }
    console.error('[GET settle-up]', error)
    return NextResponse.json({ error: 'Internal server error' }, { status: 500 })
  }
}
