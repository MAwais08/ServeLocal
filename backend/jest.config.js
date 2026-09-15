/** @type {import('jest').Config} */
module.exports = {
  preset: 'ts-jest',
  testEnvironment: 'node',
  testMatch: ['**/tests/**/*.test.ts'],
  globalSetup: '<rootDir>/tests/globalSetup.ts',
  // Safety margin over the per-request Neon round-trip latency a single test
  // accumulates under `npm test` (`jest --runInBand` — one worker, fully serial).
  // 25s sits comfortably above that cost for a healthy test.
  //
  // Do NOT raise this as a first response to a slow or failing run. It was raised
  // to 60000 once on exactly that reasoning and it made things far worse: combined
  // with a pre-existing per-file PrismaClient leak (Jest gives each test file its
  // own module registry, so every file's `import { prisma }` builds a separate
  // client + connection pool, and several files never `$disconnect()`), the higher
  // ceiling let each leaked connection survive twice as long, exhausting the Neon
  // connection pool and cascading almost the whole suite into "Timed out fetching
  // a new connection from the connection pool". The 25s value had been acting as
  // an accidental circuit breaker. Fix connection teardown before touching this.
  testTimeout: 25000,
};
