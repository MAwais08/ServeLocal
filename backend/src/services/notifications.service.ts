import { prisma } from '../lib/prisma';
import { sendPush } from '../lib/firebase';

interface NotifyInput {
  type: string;
  title: string;
  body: string;
  // Deep-link payload for the app, e.g. { bookingId } or { conversationId }.
  data?: Record<string, string>;
}

// Writes the in-app feed row, then pushes to the user's devices. Never throws:
// a notification failing must not fail the booking/message that caused it.
export async function notify(userId: string, input: NotifyInput): Promise<void> {
  try {
    await prisma.notification.create({
      data: { userId, type: input.type, title: input.title, body: input.body, data: input.data ?? undefined },
    });
  } catch (error) {
    console.error('[notify] could not save notification:', error);
    return;
  }

  try {
    const devices = await prisma.deviceToken.findMany({ where: { userId }, select: { token: true } });
    if (devices.length === 0) return;
    const dead = await sendPush(
      devices.map((d) => d.token),
      input.title,
      input.body,
      { type: input.type, ...(input.data ?? {}) }
    );
    if (dead.length > 0) await prisma.deviceToken.deleteMany({ where: { token: { in: dead } } });
  } catch (error) {
    // Typically: no FIREBASE_SERVICE_ACCOUNT_KEY in this environment.
    console.warn('[notify] push not sent:', (error as Error).message);
  }
}
