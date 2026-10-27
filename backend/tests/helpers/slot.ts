let counter = Math.floor(Math.random() * 30);

// A bookable time for tests: a Wednesday more than a week out, between 16:00 and 21:50 UTC.
// That is inside the default 9-18 working day for a US Central worker in both CDT and CST,
// and well past the 2-hour notice window. Each call returns a different time so two
// bookings for the same worker in one test do not collide.
export function validSlot(): string {
  const d = new Date();
  d.setUTCDate(d.getUTCDate() + 8);
  while (d.getUTCDay() !== 3) d.setUTCDate(d.getUTCDate() + 1);
  const i = counter++;
  d.setUTCHours(16 + (i % 6), 5 * (Math.floor(i / 6) % 12), 0, 0);
  return d.toISOString();
}
