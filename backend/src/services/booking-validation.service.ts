import { prisma } from '../lib/prisma';
import { SubscriptionStatus, BookingStatus } from '@prisma/client';
export const FALLBACK_WORKING_HOURS = [
  { weekday: 1, isOpen: true, startTime: '09:00', endTime: '18:00' },
  { weekday: 2, isOpen: true, startTime: '09:00', endTime: '18:00' },
  { weekday: 3, isOpen: true, startTime: '09:00', endTime: '18:00' },
  { weekday: 4, isOpen: true, startTime: '09:00', endTime: '18:00' },
  { weekday: 5, isOpen: true, startTime: '09:00', endTime: '18:00' },
  { weekday: 6, isOpen: true, startTime: '10:00', endTime: '16:00' },
  { weekday: 7, isOpen: false, startTime: null, endTime: null },
];

export const VISIBLE_SUBSCRIPTION_STATUSES: SubscriptionStatus[] = ['TRIALING', 'ACTIVE'];

export interface WorkerScheduleInfo {
  id: string;
  timeZone?: string | null;
  vacationMode: boolean;
  suspended: boolean;
  subscriptionStatus: SubscriptionStatus;
}

// A worker who never set a time zone (everyone registered before it was captured)
// is treated as US Central rather than UTC, which would shift a US working day by 5-6h.
// shortcut: one guessed zone — replace with a per-worker backfill once zones are collected.
export const FALLBACK_TIME_ZONE = 'America/Chicago';

export function isValidTimeZone(tz: string): boolean {
  try {
    Intl.DateTimeFormat(undefined, { timeZone: tz });
    return true;
  } catch {
    return false;
  }
}

export function resolveTimeZone(tz?: string | null): string {
  return tz && isValidTimeZone(tz) ? tz : FALLBACK_TIME_ZONE;
}

// Minutes the zone is ahead of UTC at the given instant (e.g. -300 for CDT).
export function zoneOffsetMinutes(date: Date, tz?: string | null): number {
  const { dateStr, timeStr } = getDatePartsInZone(date, resolveTimeZone(tz));
  const [y, mo, d] = dateStr.split('-').map(Number);
  const [h, mi] = timeStr.split(':').map(Number);
  return Math.round((Date.UTC(y, mo - 1, d, h, mi) - Math.floor(date.getTime() / 60000) * 60000) / 60000);
}

// The UTC instant at which the wall clock in `tz` reads dateStr + timeStr.
export function zonedWallToUtc(dateStr: string, timeStr: string, tz?: string | null): Date {
  const [y, mo, d] = dateStr.split('-').map(Number);
  const [h, mi] = timeStr.split(':').map(Number);
  const wall = Date.UTC(y, mo - 1, d, h, mi);
  // Two passes settle the offset even when the guess lands across a DST change.
  let utc = wall - zoneOffsetMinutes(new Date(wall), tz) * 60000;
  utc = wall - zoneOffsetMinutes(new Date(utc), tz) * 60000;
  return new Date(utc);
}

export function getDatePartsInZone(date: Date, timeZone?: string | null): {
  dateStr: string;
  timeStr: string;
  weekday: number;
} {
  let validTz = timeZone || 'UTC';
  try {
    Intl.DateTimeFormat(undefined, { timeZone: validTz });
  } catch (_) {
    validTz = 'UTC';
  }

  const dtf = new Intl.DateTimeFormat('en-CA', {
    timeZone: validTz,
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
    hour: '2-digit',
    minute: '2-digit',
    hour12: false,
  });

  const formatted = dtf.format(date);
  const [dPart, tPart] = formatted.split(/[,\s]+/);
  const dateStr = dPart;
  const [hourStr, minStr] = tPart.split(':');
  const hourNum = parseInt(hourStr, 10);
  const hourNorm = hourNum === 24 ? '00' : String(hourNum).padStart(2, '0');
  const timeStr = `${hourNorm}:${minStr.padStart(2, '0')}`;

  const wDayStr = new Intl.DateTimeFormat('en-US', { timeZone: validTz, weekday: 'short' }).format(date);
  const wMap: Record<string, number> = { Mon: 1, Tue: 2, Wed: 3, Thu: 4, Fri: 5, Sat: 6, Sun: 7 };
  const weekday = wMap[wDayStr] ?? 1;

  return { dateStr, timeStr, weekday };
}

export interface ValidationResult {
  valid: boolean;
  status: 400 | 404 | 409;
  message: string;
}

export async function validateBookingSchedule(
  worker: WorkerScheduleInfo,
  scheduledAt: Date,
  options?: { excludeBookingId?: string }
): Promise<ValidationResult> {
  // 1. Worker status checks
  if (worker.suspended) {
    return { valid: false, status: 404, message: 'Worker profile not found or unavailable' };
  }

  if (worker.vacationMode) {
    return { valid: false, status: 409, message: 'Worker is currently on vacation' };
  }

  if (!VISIBLE_SUBSCRIPTION_STATUSES.includes(worker.subscriptionStatus)) {
    return { valid: false, status: 409, message: 'Worker is not currently active for bookings' };
  }

  // 2. Future time with at least 2 hours notice
  const now = new Date();
  const noticeCutoff = new Date(now.getTime() + 2 * 60 * 60 * 1000);
  if (scheduledAt.getTime() < noticeCutoff.getTime()) {
    return { valid: false, status: 400, message: 'Booking time must be in the future with at least 2 hours notice' };
  }

  // 3. Worker date & working hours in worker's time zone
  const tz = resolveTimeZone(worker.timeZone);
  const { dateStr, timeStr, weekday } = getDatePartsInZone(scheduledAt, tz);

  // Check blocked dates
  const blocked = await prisma.blockedDate.findFirst({
    where: {
      workerId: worker.id,
      date: new Date(`${dateStr}T00:00:00.000Z`),
    },
  });

  if (blocked) {
    return { valid: false, status: 409, message: 'Worker has blocked this date' };
  }

  // Check working hours
  const workingHours = await prisma.workingHours.findUnique({
    where: {
      workerId_weekday: {
        workerId: worker.id,
        weekday,
      },
    },
  });

  const effectiveHours = workingHours ?? FALLBACK_WORKING_HOURS.find((h) => h.weekday === weekday);

  if (!effectiveHours || !effectiveHours.isOpen || !effectiveHours.startTime || !effectiveHours.endTime) {
    return { valid: false, status: 409, message: 'Worker is closed on this day' };
  }

  if (timeStr < effectiveHours.startTime || timeStr >= effectiveHours.endTime) {
    return { valid: false, status: 400, message: 'Booking time is outside worker working hours' };
  }

  // 4. Overlap with existing active bookings
  const existingBooking = await prisma.booking.findFirst({
    where: {
      workerId: worker.id,
      scheduledAt,
      status: { in: [BookingStatus.PENDING, BookingStatus.ACCEPTED, BookingStatus.IN_PROGRESS] },
      ...(options?.excludeBookingId ? { id: { not: options.excludeBookingId } } : {}),
    },
  });

  if (existingBooking) {
    return { valid: false, status: 409, message: 'Worker is already booked at this time' };
  }

  return { valid: true, status: 400, message: '' };
}

export async function calculateWorkerAvailability(
  workerId: string,
  dateStr: string
): Promise<{ available: boolean; date: string; slots: string[]; reason?: string; timeZone?: string; utcOffsetMinutes?: number }> {
  const worker = await prisma.worker.findUnique({
    where: { id: workerId },
  });

  if (!worker || worker.suspended) {
    return { available: false, date: dateStr, slots: [], reason: 'Worker not found or unavailable' };
  }

  if (worker.vacationMode) {
    return { available: false, date: dateStr, slots: [], reason: 'Worker is currently on vacation' };
  }

  if (!VISIBLE_SUBSCRIPTION_STATUSES.includes(worker.subscriptionStatus)) {
    return { available: false, date: dateStr, slots: [], reason: 'Worker is not active for bookings' };
  }

  const tz = resolveTimeZone(worker.timeZone);

  // Check blocked dates
  const isBlocked = await prisma.blockedDate.findFirst({
    where: {
      workerId,
      date: new Date(`${dateStr}T00:00:00.000Z`),
    },
  });

  if (isBlocked) {
    return { available: false, date: dateStr, slots: [], reason: 'Worker has blocked this date' };
  }

  // Determine weekday for this date in worker's timezone
  // Use noon of that date in UTC to get stable weekday
  const testDate = new Date(`${dateStr}T12:00:00.000Z`);
  const { weekday } = getDatePartsInZone(testDate, tz);

  const workingHours = await prisma.workingHours.findUnique({
    where: { workerId_weekday: { workerId, weekday } },
  });

  const effectiveHours = workingHours ?? FALLBACK_WORKING_HOURS.find((h) => h.weekday === weekday);

  if (!effectiveHours || !effectiveHours.isOpen || !effectiveHours.startTime || !effectiveHours.endTime) {
    return { available: false, date: dateStr, slots: [], reason: 'Worker is closed on this day' };
  }

  // Generate hourly slots between startTime and endTime
  const [startH, startM] = effectiveHours.startTime.split(':').map(Number);
  const [endH, endM] = effectiveHours.endTime.split(':').map(Number);
  const startMinutes = startH * 60 + startM;
  const endMinutes = endH * 60 + endM;

  const candidateSlots: string[] = [];
  for (let m = startMinutes; m < endMinutes; m += 60) {
    const h = Math.floor(m / 60);
    const min = m % 60;
    candidateSlots.push(`${String(h).padStart(2, '0')}:${String(min).padStart(2, '0')}`);
  }

  // Fetch all active bookings for this worker
  const activeBookings = await prisma.booking.findMany({
    where: {
      workerId,
      status: { in: [BookingStatus.PENDING, BookingStatus.ACCEPTED, BookingStatus.IN_PROGRESS] },
    },
    select: { scheduledAt: true },
  });

  const bookedSlotsOnDate = new Set<string>();
  for (const b of activeBookings) {
    const bParts = getDatePartsInZone(b.scheduledAt, tz);
    if (bParts.dateStr === dateStr) {
      bookedSlotsOnDate.add(bParts.timeStr);
    }
  }

  // Filter candidate slots (must not be booked and must clear 2-hour notice window)
  const now = new Date();
  const noticeCutoffTime = now.getTime() + 2 * 60 * 60 * 1000;

  const availableSlots = candidateSlots.filter((slot) => {
    if (bookedSlotsOnDate.has(slot)) {
      return false;
    }

    // Check 2-hour notice window
    const slotDate = zonedWallToUtc(dateStr, slot, tz);
    if (slotDate.getTime() < noticeCutoffTime) {
      return false;
    }

    return true;
  });

  return {
    available: availableSlots.length > 0,
    date: dateStr,
    slots: availableSlots,
    timeZone: tz,
    utcOffsetMinutes: zoneOffsetMinutes(zonedWallToUtc(dateStr, '12:00', tz), tz),
  };
}
