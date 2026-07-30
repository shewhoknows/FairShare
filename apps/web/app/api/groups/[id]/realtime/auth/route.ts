import { NextRequest, NextResponse } from 'next/server'
import { getServerSession } from 'next-auth'
import { authOptions } from '@/lib/auth'
import { requireMobileSession } from '@/lib/mobile-auth'
import { resolveCallerAccess } from '@/lib/settlement/commands/core'
import { validateRealtimeChannelAccess } from '@/lib/settlement/outbox/auth'
import {
  authorizePrivateChannel,
  isRealtimeAvailable,
} from '@/lib/settlement/outbox/pusher'
import { prisma } from '@/lib/prisma'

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

  if (!isRealtimeAvailable()) {
    return NextResponse.json({ error: 'Realtime unavailable', available: false }, { status: 503 })
  }

  const body = await req.json()
  const channelName = body.channel_name as string | undefined
  const socketId = body.socket_id as string | undefined
  if (!channelName || !socketId) {
    return NextResponse.json({ error: 'socket_id and channel_name required' }, { status: 400 })
  }

  const access = await resolveCallerAccess(params.id, userId, prisma)
  const validation = validateRealtimeChannelAccess(params.id, channelName, access)
  if (!validation.ok) {
    return NextResponse.json({ error: validation.error }, { status: validation.status })
  }

  const authResponse = authorizePrivateChannel(socketId, channelName)
  return NextResponse.json({ ...authResponse, available: true })
}
