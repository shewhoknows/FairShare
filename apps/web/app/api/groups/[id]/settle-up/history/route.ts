import { NextRequest, NextResponse } from 'next/server'
import { getServerSession } from 'next-auth'
import { authOptions } from '@/lib/auth'
import { requireMobileSession } from '@/lib/mobile-auth'
import { loadSettledPage } from '@/lib/settlement/read/sync'
import { resolveCallerAccess } from '@/lib/settlement/commands/core'
import { derivePermissions } from '@/lib/settlement/access/matrix'
import { prisma } from '@/lib/prisma'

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

  const cursor = req.nextUrl.searchParams.get('cursor')
  const access = await resolveCallerAccess(params.id, userId, prisma)
  const permissions = derivePermissions(access)
  if (!permissions.canReadHistory) {
    return NextResponse.json({ error: 'Forbidden' }, { status: 403 })
  }

  const page = await loadSettledPage(params.id, access, cursor)
  return NextResponse.json(page)
}
