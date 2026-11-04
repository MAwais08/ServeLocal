import dotenv from 'dotenv';
import { PrismaClient } from '@prisma/client';
import { seedCategories } from '../prisma/seed';

dotenv.config();

// `docker compose -f docker-compose.test.yml up -d` serves this one.
export const DEFAULT_TEST_DB = 'postgresql://servlocal:servlocal@localhost:5433/servlocal_test';

const LOCAL_HOSTS = new Set(['localhost', '127.0.0.1', '::1', '[::1]']);

// The suite creates and deletes rows freely, so it must never run against a
// shared database (it used to run against Neon, then Railway staging).
// Set ALLOW_REMOTE_TEST_DB=1 only for a throwaway remote database.
export function assertSafeTestDatabase(url: string | undefined): void {
  let host = '';
  try {
    host = new URL(url ?? '').hostname;
  } catch {
    throw new Error('Tests need a DATABASE_URL (or TEST_DATABASE_URL) that parses as a URL.');
  }
  if (LOCAL_HOSTS.has(host) || process.env.ALLOW_REMOTE_TEST_DB === '1') return;
  throw new Error(
    `Refusing to run the tests against "${host}": they write into the database. ` +
      'Use a local one: `npm run test:db:up`, or set TEST_DATABASE_URL. ' +
      '(ALLOW_REMOTE_TEST_DB=1 overrides this for a throwaway remote database.)'
  );
}

export default async function globalSetup(): Promise<void> {
  // TEST_DATABASE_URL wins; otherwise a DATABASE_URL from .env only counts if it is local,
  // else fall back to the compose database. Workers inherit these values.
  const explicit = process.env.TEST_DATABASE_URL;
  const fromEnv = process.env.DATABASE_URL;
  const url = explicit ?? (fromEnv && isLocal(fromEnv) ? fromEnv : DEFAULT_TEST_DB);
  assertSafeTestDatabase(url);
  process.env.DATABASE_URL = url;
  process.env.DIRECT_URL = url;

  const prisma = new PrismaClient();
  try {
    await seedCategories(prisma);
  } finally {
    await prisma.$disconnect();
  }
}

function isLocal(url: string): boolean {
  try {
    return LOCAL_HOSTS.has(new URL(url).hostname);
  } catch {
    return false;
  }
}
