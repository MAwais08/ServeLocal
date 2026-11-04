// Applies the Prisma migrations to the test database (never to .env's DATABASE_URL).
//   npm run test:db:migrate
require('dotenv').config();
const { spawnSync } = require('child_process');

const url = process.env.TEST_DATABASE_URL || 'postgresql://servlocal:servlocal@localhost:5433/servlocal_test';
const host = new URL(url).hostname;
if (!['localhost', '127.0.0.1', '::1', '[::1]'].includes(host) && process.env.ALLOW_REMOTE_TEST_DB !== '1') {
  console.error(`Refusing to migrate "${host}" as a test database (set ALLOW_REMOTE_TEST_DB=1 to override).`);
  process.exit(1);
}

const result = spawnSync('npx', ['prisma', 'migrate', 'deploy'], {
  stdio: 'inherit',
  shell: true,
  env: { ...process.env, DATABASE_URL: url, DIRECT_URL: url },
});
process.exit(result.status ?? 1);
