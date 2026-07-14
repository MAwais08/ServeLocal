/** @type {import('jest').Config} */
module.exports = {
  preset: 'ts-jest',
  testEnvironment: 'node',
  testMatch: ['**/tests/**/*.test.ts'],
  globalSetup: '<rootDir>/tests/globalSetup.ts',
  // Tests hit a real remote Neon Postgres instance, not a local/mocked one.
  // Raised from 15s to 25s as later tasks' setup helpers (e.g. driving a
  // booking through accept -> complete -> review) chain more sequential
  // round-trips per test — 15s started tripping on ordinary network jitter
  // even on unmodified tests (a truly broken test still fails, just later).
  testTimeout: 25000,
};
