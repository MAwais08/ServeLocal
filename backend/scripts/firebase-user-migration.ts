/**
 * One-off migration: bring existing Client/Worker accounts into Firebase Auth.
 *
 *   1. npx ts-node scripts/firebase-user-migration.ts export
 *        Read-only. Writes .firebase-import/users.json in the format
 *        `firebase auth:import` expects and prints a summary + any conflicts.
 *   2. firebase auth:import .firebase-import/users.json --hash-algo=BCRYPT --project servlocal-85256
 *        Imports the users with their existing bcrypt hashes (passwords keep
 *        working — no forced reset). Uses the Firebase CLI's own login.
 *   3. npx ts-node scripts/firebase-user-migration.ts backfill
 *        Sets firebaseUid on exactly the rows listed in the export file.
 *
 * Each imported Firebase user's uid is the row's existing `id`, so backfill is
 * a deterministic `firebaseUid = id` — no matching by email, which would be an
 * account-takeover vector.
 */
import fs from 'fs';
import path from 'path';
import { prisma } from '../src/lib/prisma';

const DEFAULT_FILE = path.join(__dirname, '..', '.firebase-import', 'users.json');

interface ImportUser {
  localId: string;
  email: string;
  // Never verified in this app, so imported as unverified: a real Google
  // sign-in for the same email can then claim the account cleanly.
  emailVerified: boolean;
  displayName: string;
  phoneNumber?: string;
  disabled: boolean;
  // base64 of the bcrypt hash string, as `firebase auth:import` expects.
  passwordHash?: string;
}

interface Skipped {
  id: string;
  table: 'clients' | 'workers';
  email: string;
  reason: string;
}

function argValue(flag: string): string | undefined {
  const i = process.argv.indexOf(flag);
  return i >= 0 ? process.argv[i + 1] : undefined;
}

async function exportUsers(file: string): Promise<void> {
  const [clients, workers] = await Promise.all([
    prisma.client.findMany({ where: { firebaseUid: null } }),
    prisma.worker.findMany({ where: { firebaseUid: null } }),
  ]);

  const rows = [
    ...clients.map((r) => ({ r, table: 'clients' as const })),
    ...workers.map((r) => ({ r, table: 'workers' as const })),
  ];

  const seenEmails = new Set<string>();
  const seenPhones = new Set<string>();
  const users: ImportUser[] = [];
  const skipped: Skipped[] = [];

  for (const { r, table } of rows) {
    const email = r.email.toLowerCase();
    // DELETE /users/me anonymizes the row; it must never get a Firebase identity.
    if (email.endsWith('@deleted.invalid')) continue;
    if (seenEmails.has(email)) {
      skipped.push({
        id: r.id,
        table,
        email: r.email,
        reason: 'same email already exported from the other table — Firebase allows one identity per email',
      });
      continue;
    }
    seenEmails.add(email);

    // Only a verified phone is claimed on the Firebase identity.
    let phoneNumber: string | undefined;
    if (r.phoneVerified && r.phone && !seenPhones.has(r.phone)) {
      phoneNumber = r.phone;
      seenPhones.add(r.phone);
    }

    users.push({
      localId: r.id,
      email,
      emailVerified: false,
      displayName: r.fullName,
      phoneNumber,
      disabled: r.suspended,
      // Google-only accounts have an empty hash — import them with no password.
      passwordHash: r.passwordHash.startsWith('$2')
        ? Buffer.from(r.passwordHash).toString('base64')
        : undefined,
    });
  }

  fs.mkdirSync(path.dirname(file), { recursive: true });
  fs.writeFileSync(file, JSON.stringify({ users }, null, 2));

  const withPassword = users.filter((u) => u.passwordHash).length;
  console.log(`Exported ${users.length} users to ${file}`);
  console.log(`  ${withPassword} with a password hash, ${users.length - withPassword} passwordless (Google-only)`);
  console.log(`  ${users.filter((u) => u.phoneNumber).length} with a verified phone number`);
  if (skipped.length) {
    console.log(`\nSKIPPED ${skipped.length} (resolve these by hand):`);
    for (const s of skipped) console.log(`  ${s.table} ${s.id} <${s.email}> — ${s.reason}`);
  }
  console.log(
    `\nNext: firebase auth:import "${file}" --hash-algo=BCRYPT --project servlocal-85256\n` +
      `Then: npx ts-node scripts/firebase-user-migration.ts backfill`,
  );
}

async function backfill(file: string): Promise<void> {
  const { users } = JSON.parse(fs.readFileSync(file, 'utf8')) as { users: ImportUser[] };
  let clients = 0;
  let workers = 0;
  for (const { localId } of users) {
    clients += (await prisma.client.updateMany({ where: { id: localId, firebaseUid: null }, data: { firebaseUid: localId } })).count;
    workers += (await prisma.worker.updateMany({ where: { id: localId, firebaseUid: null }, data: { firebaseUid: localId } })).count;
  }
  console.log(`Backfilled firebaseUid on ${clients} clients and ${workers} workers (of ${users.length} listed).`);
}

async function main(): Promise<void> {
  const command = process.argv[2];
  if (command === 'export') {
    await exportUsers(argValue('--out') ?? DEFAULT_FILE);
  } else if (command === 'backfill') {
    await backfill(argValue('--in') ?? DEFAULT_FILE);
  } else {
    console.error('Usage: ts-node scripts/firebase-user-migration.ts <export|backfill> [--out|--in <file>]');
    process.exitCode = 1;
  }
}

main()
  .catch((error) => {
    console.error(error);
    process.exitCode = 1;
  })
  .finally(() => prisma.$disconnect());
