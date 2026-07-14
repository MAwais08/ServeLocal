# Backend Foundation Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Stand up the ServLocal backend API foundation — project scaffolding, database, auth (email/password + phone OTP), user/worker profiles, and avatar upload — so the Flutter app and Admin panel have real endpoints to call.

**Architecture:** Node.js + Express REST API, TypeScript throughout, PostgreSQL via Prisma ORM. Layered structure: `routes` (URL → controller) → `controllers` (HTTP request/response handling) → `services` (business logic reused across controllers) → `prisma` (data access). JWT bearer tokens for session auth.

**Tech Stack:** Node.js 20+, TypeScript 5, Express 4, Prisma 5 + PostgreSQL (hosted on Neon), Zod (validation), jsonwebtoken + bcryptjs (auth), Twilio (SMS OTP), Cloudinary + Multer (file upload), Jest + Supertest (testing).

## Global Constraints

- Zero-commission business model: this backend NEVER processes client→worker payments. Only a worker's own $5/month platform subscription is billed (via Stripe, in a later plan) — no payment code belongs in this plan.
- US market: phone numbers stored/validated in E.164 format (e.g. `+15555550123`); currency is USD.
- TypeScript `strict: true` — no implicit `any`.
- All HTTP routes are mounted under `/api`.
- Passwords are hashed with bcrypt and must never appear in any API response.
- Money fields use Prisma `Decimal`, never `Float`.
- Solo developer — tasks are sequential, each one commit, no parallel-only steps.

---

## Setup Prerequisites (do once, before Task 1)

1. Install Node.js 20+ and confirm: `node -v`
2. Create a free [Neon](https://neon.tech) project (serverless PostgreSQL — no local Postgres install needed). Create a database named `servlocal_dev` inside it and copy the connection string it gives you (starts with `postgresql://...`). This becomes `DATABASE_URL` in `.env`. Neon connection strings require `?sslmode=require` appended — Neon's dashboard includes this automatically.
3. (Optional for local dev) Twilio account — if you skip this, OTP codes are logged to the console instead of texted, so Task 6/7 still work without one.
4. (Needed for Task 9) Free Cloudinary account — grab cloud name, API key, API secret from the dashboard.

The `backend/` directory, `git init`, and `package.json` are created as part of Task 1 itself — no manual setup needed for those.

---

### Task 1: Project Scaffolding

**Files:**
- Create: `backend/package.json`
- Create: `backend/tsconfig.json`
- Create: `backend/jest.config.js`
- Create: `backend/.gitignore`
- Create: `backend/.env.example`
- Create: `backend/src/config/env.ts`
- Create: `backend/src/app.ts`
- Create: `backend/src/server.ts`
- Test: `backend/tests/health.test.ts`

**Interfaces:**
- Produces: `createApp(): Express` (from `src/app.ts`) — every later task's tests import this to build a fresh Express app instance.
- Produces: `env` object (from `src/config/env.ts`) — typed access to all environment variables, used by every later task.

- [ ] **Step 1: Install dependencies**

Replace `backend/package.json` with:

```json
{
  "name": "servlocal-backend",
  "version": "0.1.0",
  "private": true,
  "scripts": {
    "dev": "nodemon --exec ts-node src/server.ts",
    "build": "tsc -p tsconfig.json",
    "start": "node dist/server.js",
    "test": "jest --runInBand",
    "prisma:generate": "prisma generate",
    "prisma:migrate": "prisma migrate dev"
  },
  "dependencies": {
    "@prisma/client": "^5.19.0",
    "bcryptjs": "^2.4.3",
    "cors": "^2.8.5",
    "dotenv": "^16.4.5",
    "express": "^4.19.2",
    "jsonwebtoken": "^9.0.2",
    "twilio": "^5.2.3",
    "zod": "^3.23.8"
  },
  "devDependencies": {
    "@types/bcryptjs": "^2.4.6",
    "@types/cors": "^2.8.17",
    "@types/express": "^4.17.21",
    "@types/jest": "^29.5.12",
    "@types/jsonwebtoken": "^9.0.6",
    "@types/node": "^20.14.10",
    "@types/supertest": "^6.0.2",
    "jest": "^29.7.0",
    "nodemon": "^3.1.4",
    "prisma": "^5.19.0",
    "supertest": "^7.0.0",
    "ts-jest": "^29.2.2",
    "ts-node": "^10.9.2",
    "typescript": "^5.5.3"
  }
}
```

Run: `npm install`
Expected: installs with no errors, creates `node_modules` and `package-lock.json`.

- [ ] **Step 2: Add TypeScript and Jest config**

Create `backend/tsconfig.json`:

```json
{
  "compilerOptions": {
    "target": "ES2021",
    "module": "commonjs",
    "lib": ["ES2021"],
    "outDir": "dist",
    "rootDir": ".",
    "strict": true,
    "esModuleInterop": true,
    "skipLibCheck": true,
    "forceConsistentCasingInFileNames": true,
    "resolveJsonModule": true,
    "moduleResolution": "node"
  },
  "include": ["src", "tests"],
  "exclude": ["node_modules", "dist"]
}
```

Create `backend/jest.config.js`:

```js
/** @type {import('jest').Config} */
module.exports = {
  preset: 'ts-jest',
  testEnvironment: 'node',
  testMatch: ['**/tests/**/*.test.ts'],
};
```

Create `backend/.gitignore`:

```
node_modules
dist
.env
```

- [ ] **Step 3: Add environment config**

Create `backend/.env.example`:

```
NODE_ENV=development
PORT=4000
DATABASE_URL="postgresql://user:password@ep-example-12345.us-east-2.aws.neon.tech/servlocal_dev?sslmode=require"
JWT_SECRET=replace-with-a-long-random-string
JWT_EXPIRES_IN=7d
TWILIO_ACCOUNT_SID=
TWILIO_AUTH_TOKEN=
TWILIO_PHONE_NUMBER=
CLOUDINARY_CLOUD_NAME=
CLOUDINARY_API_KEY=
CLOUDINARY_API_SECRET=
```

Copy it to a real `.env` and fill in `DATABASE_URL` with the actual connection string from your Neon project dashboard, and a random `JWT_SECRET` (any long random string for local dev).

Create `backend/src/config/env.ts`:

```ts
import dotenv from 'dotenv';

dotenv.config();

function requireEnv(name: string): string {
  const value = process.env[name];
  if (!value) {
    throw new Error(`Missing required environment variable: ${name}`);
  }
  return value;
}

export const env = {
  nodeEnv: process.env.NODE_ENV ?? 'development',
  port: Number(process.env.PORT ?? 4000),
  databaseUrl: requireEnv('DATABASE_URL'),
  jwtSecret: requireEnv('JWT_SECRET'),
  jwtExpiresIn: process.env.JWT_EXPIRES_IN ?? '7d',
  twilioAccountSid: process.env.TWILIO_ACCOUNT_SID ?? '',
  twilioAuthToken: process.env.TWILIO_AUTH_TOKEN ?? '',
  twilioPhoneNumber: process.env.TWILIO_PHONE_NUMBER ?? '',
  cloudinaryCloudName: process.env.CLOUDINARY_CLOUD_NAME ?? '',
  cloudinaryApiKey: process.env.CLOUDINARY_API_KEY ?? '',
  cloudinaryApiSecret: process.env.CLOUDINARY_API_SECRET ?? '',
};
```

- [ ] **Step 4: Write the failing test**

Create `backend/tests/health.test.ts`:

```ts
import request from 'supertest';
import { createApp } from '../src/app';

describe('GET /health', () => {
  it('returns 200 with status ok', async () => {
    const app = createApp();
    const response = await request(app).get('/health');
    expect(response.status).toBe(200);
    expect(response.body).toEqual({ status: 'ok' });
  });
});
```

- [ ] **Step 5: Run test to verify it fails**

Run: `npx jest tests/health.test.ts`
Expected: FAIL with "Cannot find module '../src/app'"

- [ ] **Step 6: Implement the app and server**

Create `backend/src/app.ts`:

```ts
import express, { Express } from 'express';
import cors from 'cors';

export function createApp(): Express {
  const app = express();

  app.use(cors());
  app.use(express.json());

  app.get('/health', (_req, res) => {
    res.status(200).json({ status: 'ok' });
  });

  return app;
}
```

Create `backend/src/server.ts`:

```ts
import { createApp } from './app';
import { env } from './config/env';

const app = createApp();

app.listen(env.port, () => {
  console.log(`ServLocal API listening on port ${env.port}`);
});
```

- [ ] **Step 7: Run test to verify it passes**

Run: `npx jest tests/health.test.ts`
Expected: PASS

- [ ] **Step 8: Commit**

```bash
git add package.json package-lock.json tsconfig.json jest.config.js .gitignore .env.example src tests
git commit -m "feat: scaffold Express + TypeScript backend with health check"
```

---

### Task 2: Database Setup with Prisma

**Files:**
- Create: `backend/prisma/schema.prisma`
- Create: `backend/src/lib/prisma.ts`
- Test: `backend/tests/db.test.ts`

**Interfaces:**
- Consumes: nothing new.
- Produces: `prisma` client singleton (from `src/lib/prisma.ts`) — every controller/service in later tasks imports this for all database access. Produces `User`, `WorkerProfile`, `OtpCode` Prisma models.

- [ ] **Step 1: Write the failing test**

Create `backend/tests/db.test.ts`:

```ts
import { prisma } from '../src/lib/prisma';

describe('Prisma database connection', () => {
  afterAll(async () => {
    await prisma.$disconnect();
  });

  it('can create and fetch a user', async () => {
    const user = await prisma.user.create({
      data: {
        email: 'db-check@example.com',
        passwordHash: 'placeholder-hash',
        fullName: 'DB Check',
      },
    });

    const found = await prisma.user.findUnique({ where: { id: user.id } });
    expect(found?.email).toBe('db-check@example.com');

    await prisma.user.delete({ where: { id: user.id } });
  });
});
```

- [ ] **Step 2: Run test to verify it fails**

Run: `npx jest tests/db.test.ts`
Expected: FAIL with "Cannot find module '../src/lib/prisma'" (or `@prisma/client` not generated)

- [ ] **Step 3: Define the schema and create the client wrapper**

Create `backend/prisma/schema.prisma`:

```prisma
generator client {
  provider = "prisma-client-js"
}

datasource db {
  provider = "postgresql"
  url      = env("DATABASE_URL")
}

enum UserRole {
  CLIENT
  WORKER
  ADMIN
}

enum VerificationStatus {
  UNSUBMITTED
  PENDING
  APPROVED
  REJECTED
}

model User {
  id            String    @id @default(uuid())
  email         String    @unique
  passwordHash  String
  fullName      String
  phone         String?   @unique
  phoneVerified Boolean   @default(false)
  role          UserRole  @default(CLIENT)
  avatarUrl     String?
  createdAt     DateTime  @default(now())
  updatedAt     DateTime  @updatedAt

  workerProfile WorkerProfile?

  @@map("users")
}

model WorkerProfile {
  id                 String             @id @default(uuid())
  userId             String             @unique
  user               User               @relation(fields: [userId], references: [id], onDelete: Cascade)
  trade              String
  bio                String?
  serviceArea        String?
  visitFee           Decimal            @db.Decimal(10, 2)
  verificationStatus VerificationStatus @default(UNSUBMITTED)
  govIdUrl           String?
  insuranceDocUrl    String?
  createdAt          DateTime           @default(now())
  updatedAt          DateTime           @updatedAt

  @@map("worker_profiles")
}

model OtpCode {
  id        String   @id @default(uuid())
  phone     String
  code      String
  expiresAt DateTime
  verified  Boolean  @default(false)
  createdAt DateTime @default(now())

  @@index([phone])
  @@map("otp_codes")
}
```

Create `backend/src/lib/prisma.ts`:

```ts
import dotenv from 'dotenv';
import { PrismaClient } from '@prisma/client';

dotenv.config();

export const prisma = new PrismaClient();
```

Note: this file calls `dotenv.config()` itself (not just relying on `config/env.ts` doing it) because `tests/db.test.ts` imports only this module — without its own `dotenv.config()` call, `DATABASE_URL` would be undefined when Jest runs that test file in isolation. Calling `dotenv.config()` more than once across modules is safe (it never overwrites already-set variables).

Run:
```
npx prisma migrate dev --name init
```
Expected: creates `prisma/migrations/`, applies the migration to `servlocal_dev`, and generates the Prisma client.

- [ ] **Step 4: Run test to verify it passes**

Run: `npx jest tests/db.test.ts`
Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add prisma src/lib/prisma.ts tests/db.test.ts
git commit -m "feat: add Prisma schema for users, worker profiles, and OTP codes"
```

---

### Task 3: User Signup (email/password)

**Files:**
- Create: `backend/src/validators/auth.validators.ts`
- Create: `backend/src/utils/jwt.ts`
- Create: `backend/src/controllers/auth.controller.ts`
- Create: `backend/src/routes/auth.routes.ts`
- Modify: `backend/src/app.ts`
- Test: `backend/tests/auth.test.ts`

**Interfaces:**
- Consumes: `prisma` (Task 2), `env` (Task 1).
- Produces: `signToken(payload: { userId: string; role: string }): string` and `verifyToken(token: string): TokenPayload` (from `src/utils/jwt.ts`) — Task 5's auth middleware consumes both. Produces `authRouter` (Express `Router`) mounted at `/api/auth`.

- [ ] **Step 1: Write the failing test**

Create `backend/tests/auth.test.ts`:

```ts
import request from 'supertest';
import { createApp } from '../src/app';
import { prisma } from '../src/lib/prisma';

const app = createApp();

describe('POST /api/auth/signup', () => {
  afterEach(async () => {
    await prisma.user.deleteMany({ where: { email: 'signup-test@example.com' } });
  });

  afterAll(async () => {
    await prisma.$disconnect();
  });

  it('creates a new user and returns a token', async () => {
    const response = await request(app).post('/api/auth/signup').send({
      email: 'signup-test@example.com',
      password: 'supersecret123',
      fullName: 'Jenna Torres',
    });

    expect(response.status).toBe(201);
    expect(response.body.token).toEqual(expect.any(String));
    expect(response.body.user.email).toBe('signup-test@example.com');
    expect(response.body.user).not.toHaveProperty('passwordHash');
  });

  it('rejects duplicate emails', async () => {
    await request(app).post('/api/auth/signup').send({
      email: 'signup-test@example.com',
      password: 'supersecret123',
      fullName: 'Jenna Torres',
    });

    const response = await request(app).post('/api/auth/signup').send({
      email: 'signup-test@example.com',
      password: 'anotherpassword',
      fullName: 'Someone Else',
    });

    expect(response.status).toBe(409);
  });

  it('rejects invalid input', async () => {
    const response = await request(app).post('/api/auth/signup').send({
      email: 'not-an-email',
      password: '123',
      fullName: '',
    });

    expect(response.status).toBe(400);
  });
});
```

- [ ] **Step 2: Run test to verify it fails**

Run: `npx jest tests/auth.test.ts`
Expected: FAIL with "Cannot find module '../src/routes/auth.routes'" (or 404, since the route doesn't exist yet)

- [ ] **Step 3: Implement signup**

Create `backend/src/validators/auth.validators.ts`:

```ts
import { z } from 'zod';

export const signupSchema = z.object({
  email: z.string().email(),
  password: z.string().min(8, 'Password must be at least 8 characters'),
  fullName: z.string().min(2, 'Full name is required'),
});

export type SignupInput = z.infer<typeof signupSchema>;

export const loginSchema = z.object({
  email: z.string().email(),
  password: z.string().min(1, 'Password is required'),
});

export type LoginInput = z.infer<typeof loginSchema>;
```

Create `backend/src/utils/jwt.ts`:

```ts
import jwt from 'jsonwebtoken';
import { env } from '../config/env';

export interface TokenPayload {
  userId: string;
  role: string;
}

export function signToken(payload: TokenPayload): string {
  return jwt.sign(payload, env.jwtSecret, { expiresIn: env.jwtExpiresIn });
}

export function verifyToken(token: string): TokenPayload {
  return jwt.verify(token, env.jwtSecret) as TokenPayload;
}
```

Create `backend/src/controllers/auth.controller.ts`:

```ts
import { Request, Response } from 'express';
import bcrypt from 'bcryptjs';
import { prisma } from '../lib/prisma';
import { signToken } from '../utils/jwt';
import { signupSchema } from '../validators/auth.validators';

export async function signup(req: Request, res: Response): Promise<void> {
  const parseResult = signupSchema.safeParse(req.body);
  if (!parseResult.success) {
    res.status(400).json({ error: parseResult.error.flatten().fieldErrors });
    return;
  }

  const { email, password, fullName } = parseResult.data;

  const existing = await prisma.user.findUnique({ where: { email } });
  if (existing) {
    res.status(409).json({ error: 'An account with this email already exists' });
    return;
  }

  const passwordHash = await bcrypt.hash(password, 10);

  const user = await prisma.user.create({
    data: { email, passwordHash, fullName },
  });

  const token = signToken({ userId: user.id, role: user.role });

  res.status(201).json({
    token,
    user: { id: user.id, email: user.email, fullName: user.fullName, role: user.role },
  });
}
```

Create `backend/src/routes/auth.routes.ts`:

```ts
import { Router } from 'express';
import { signup } from '../controllers/auth.controller';

export const authRouter = Router();

authRouter.post('/signup', signup);
```

Modify `backend/src/app.ts`:

```ts
import express, { Express } from 'express';
import cors from 'cors';
import { authRouter } from './routes/auth.routes';

export function createApp(): Express {
  const app = express();

  app.use(cors());
  app.use(express.json());

  app.get('/health', (_req, res) => {
    res.status(200).json({ status: 'ok' });
  });

  app.use('/api/auth', authRouter);

  return app;
}
```

- [ ] **Step 4: Run test to verify it passes**

Run: `npx jest tests/auth.test.ts`
Expected: PASS (3 tests)

- [ ] **Step 5: Commit**

```bash
git add src/validators src/utils/jwt.ts src/controllers/auth.controller.ts src/routes/auth.routes.ts src/app.ts tests/auth.test.ts
git commit -m "feat: add user signup endpoint"
```

---

### Task 4: User Login (email/password)

**Files:**
- Modify: `backend/src/controllers/auth.controller.ts`
- Modify: `backend/src/routes/auth.routes.ts`
- Modify: `backend/tests/auth.test.ts`

**Interfaces:**
- Consumes: `signToken` (Task 3), `prisma` (Task 2).
- Produces: nothing new for later tasks (login is a leaf endpoint).

- [ ] **Step 1: Write the failing test**

Append to `backend/tests/auth.test.ts` (after the signup `describe` block):

```ts
describe('POST /api/auth/login', () => {
  beforeEach(async () => {
    await request(app).post('/api/auth/signup').send({
      email: 'login-test@example.com',
      password: 'supersecret123',
      fullName: 'Login Test',
    });
  });

  afterEach(async () => {
    await prisma.user.deleteMany({ where: { email: 'login-test@example.com' } });
  });

  it('logs in with correct credentials', async () => {
    const response = await request(app).post('/api/auth/login').send({
      email: 'login-test@example.com',
      password: 'supersecret123',
    });

    expect(response.status).toBe(200);
    expect(response.body.token).toEqual(expect.any(String));
  });

  it('rejects incorrect password', async () => {
    const response = await request(app).post('/api/auth/login').send({
      email: 'login-test@example.com',
      password: 'wrongpassword',
    });

    expect(response.status).toBe(401);
  });
});
```

- [ ] **Step 2: Run test to verify it fails**

Run: `npx jest tests/auth.test.ts`
Expected: FAIL (login tests get 404, route doesn't exist)

- [ ] **Step 3: Implement login**

Modify `backend/src/controllers/auth.controller.ts` — add `loginSchema` to the existing import and append this function:

```ts
import { signupSchema, loginSchema } from '../validators/auth.validators';

export async function login(req: Request, res: Response): Promise<void> {
  const parseResult = loginSchema.safeParse(req.body);
  if (!parseResult.success) {
    res.status(400).json({ error: parseResult.error.flatten().fieldErrors });
    return;
  }

  const { email, password } = parseResult.data;

  const user = await prisma.user.findUnique({ where: { email } });
  if (!user) {
    res.status(401).json({ error: 'Invalid email or password' });
    return;
  }

  const passwordMatches = await bcrypt.compare(password, user.passwordHash);
  if (!passwordMatches) {
    res.status(401).json({ error: 'Invalid email or password' });
    return;
  }

  const token = signToken({ userId: user.id, role: user.role });

  res.status(200).json({
    token,
    user: { id: user.id, email: user.email, fullName: user.fullName, role: user.role },
  });
}
```

Modify `backend/src/routes/auth.routes.ts`:

```ts
import { Router } from 'express';
import { signup, login } from '../controllers/auth.controller';

export const authRouter = Router();

authRouter.post('/signup', signup);
authRouter.post('/login', login);
```

- [ ] **Step 4: Run test to verify it passes**

Run: `npx jest tests/auth.test.ts`
Expected: PASS (5 tests)

- [ ] **Step 5: Commit**

```bash
git add src/controllers/auth.controller.ts src/routes/auth.routes.ts tests/auth.test.ts
git commit -m "feat: add user login endpoint"
```

---

### Task 5: Auth Middleware + Protected `/me` Route

**Files:**
- Create: `backend/src/middleware/auth.ts`
- Create: `backend/src/controllers/users.controller.ts`
- Create: `backend/src/routes/users.routes.ts`
- Modify: `backend/src/app.ts`
- Test: `backend/tests/users.test.ts`

**Interfaces:**
- Consumes: `verifyToken` (Task 3), `prisma` (Task 2).
- Produces: `requireAuth` middleware and `AuthenticatedRequest` type (from `src/middleware/auth.ts`) — Task 8 and Task 9's protected routes both consume these.

- [ ] **Step 1: Write the failing test**

Create `backend/tests/users.test.ts`:

```ts
import request from 'supertest';
import { createApp } from '../src/app';
import { prisma } from '../src/lib/prisma';

const app = createApp();

describe('GET /api/users/me', () => {
  const email = 'me-test@example.com';
  let token: string;

  beforeEach(async () => {
    const signupResponse = await request(app).post('/api/auth/signup').send({
      email,
      password: 'supersecret123',
      fullName: 'Me Test',
    });
    token = signupResponse.body.token;
  });

  afterEach(async () => {
    await prisma.user.deleteMany({ where: { email } });
  });

  afterAll(async () => {
    await prisma.$disconnect();
  });

  it('returns the authenticated user profile', async () => {
    const response = await request(app)
      .get('/api/users/me')
      .set('Authorization', `Bearer ${token}`);

    expect(response.status).toBe(200);
    expect(response.body.email).toBe(email);
  });

  it('rejects requests without a token', async () => {
    const response = await request(app).get('/api/users/me');
    expect(response.status).toBe(401);
  });

  it('rejects requests with an invalid token', async () => {
    const response = await request(app)
      .get('/api/users/me')
      .set('Authorization', 'Bearer not-a-real-token');

    expect(response.status).toBe(401);
  });
});
```

- [ ] **Step 2: Run test to verify it fails**

Run: `npx jest tests/users.test.ts`
Expected: FAIL with 404 (route doesn't exist)

- [ ] **Step 3: Implement middleware and route**

Create `backend/src/middleware/auth.ts`:

```ts
import { Request, Response, NextFunction } from 'express';
import { verifyToken, TokenPayload } from '../utils/jwt';

export interface AuthenticatedRequest extends Request {
  user?: TokenPayload;
}

export function requireAuth(req: AuthenticatedRequest, res: Response, next: NextFunction): void {
  const header = req.headers.authorization;
  if (!header || !header.startsWith('Bearer ')) {
    res.status(401).json({ error: 'Missing or invalid Authorization header' });
    return;
  }

  const token = header.slice('Bearer '.length);

  try {
    req.user = verifyToken(token);
    next();
  } catch {
    res.status(401).json({ error: 'Invalid or expired token' });
  }
}
```

Create `backend/src/controllers/users.controller.ts`:

```ts
import { Response } from 'express';
import { prisma } from '../lib/prisma';
import { AuthenticatedRequest } from '../middleware/auth';

export async function getCurrentUser(req: AuthenticatedRequest, res: Response): Promise<void> {
  const userId = req.user?.userId;
  if (!userId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const user = await prisma.user.findUnique({ where: { id: userId } });
  if (!user) {
    res.status(404).json({ error: 'User not found' });
    return;
  }

  res.status(200).json({
    id: user.id,
    email: user.email,
    fullName: user.fullName,
    phone: user.phone,
    phoneVerified: user.phoneVerified,
    role: user.role,
    avatarUrl: user.avatarUrl,
  });
}
```

Create `backend/src/routes/users.routes.ts`:

```ts
import { Router } from 'express';
import { requireAuth } from '../middleware/auth';
import { getCurrentUser } from '../controllers/users.controller';

export const usersRouter = Router();

usersRouter.get('/me', requireAuth, getCurrentUser);
```

Modify `backend/src/app.ts` — add the import and mount line:

```ts
import { usersRouter } from './routes/users.routes';
// ...
app.use('/api/users', usersRouter);
```

- [ ] **Step 4: Run test to verify it passes**

Run: `npx jest tests/users.test.ts`
Expected: PASS (3 tests)

- [ ] **Step 5: Commit**

```bash
git add src/middleware src/controllers/users.controller.ts src/routes/users.routes.ts src/app.ts tests/users.test.ts
git commit -m "feat: add auth middleware and protected /me endpoint"
```

---

### Task 6: Phone OTP — Send Code

**Files:**
- Create: `backend/src/services/twilio.service.ts`
- Create: `backend/src/services/otp.service.ts`
- Modify: `backend/src/controllers/auth.controller.ts`
- Modify: `backend/src/routes/auth.routes.ts`
- Test: `backend/tests/otp.test.ts`

**Interfaces:**
- Consumes: `prisma` (Task 2), `env` (Task 1).
- Produces: `requestOtp(phone: string): Promise<void>` and `confirmOtp(phone: string, code: string): Promise<boolean>` (from `src/services/otp.service.ts`) — Task 7 consumes `confirmOtp`.

- [ ] **Step 1: Write the failing test**

Create `backend/tests/otp.test.ts`:

```ts
import request from 'supertest';
import { createApp } from '../src/app';
import { prisma } from '../src/lib/prisma';

const app = createApp();
const phone = '+15555550123';

describe('POST /api/auth/otp/send', () => {
  afterEach(async () => {
    await prisma.otpCode.deleteMany({ where: { phone } });
  });

  afterAll(async () => {
    await prisma.$disconnect();
  });

  it('creates an OTP record for the phone number', async () => {
    const response = await request(app).post('/api/auth/otp/send').send({ phone });

    expect(response.status).toBe(200);

    const otp = await prisma.otpCode.findFirst({ where: { phone } });
    expect(otp).not.toBeNull();
    expect(otp?.code).toHaveLength(6);
  });

  it('rejects an invalid phone number', async () => {
    const response = await request(app).post('/api/auth/otp/send').send({ phone: '123' });
    expect(response.status).toBe(400);
  });
});
```

- [ ] **Step 2: Run test to verify it fails**

Run: `npx jest tests/otp.test.ts`
Expected: FAIL with 404 (route doesn't exist)

- [ ] **Step 3: Implement OTP sending**

Create `backend/src/services/twilio.service.ts`:

```ts
import twilio from 'twilio';
import { env } from '../config/env';

const client = env.twilioAccountSid ? twilio(env.twilioAccountSid, env.twilioAuthToken) : null;

export async function sendSms(to: string, body: string): Promise<void> {
  if (!client) {
    console.log(`[dev] SMS to ${to}: ${body}`);
    return;
  }

  await client.messages.create({
    to,
    from: env.twilioPhoneNumber,
    body,
  });
}
```

Create `backend/src/services/otp.service.ts`:

```ts
import { prisma } from '../lib/prisma';
import { sendSms } from './twilio.service';

const OTP_TTL_MINUTES = 5;

function generateCode(): string {
  return Math.floor(100000 + Math.random() * 900000).toString();
}

export async function requestOtp(phone: string): Promise<void> {
  const code = generateCode();
  const expiresAt = new Date(Date.now() + OTP_TTL_MINUTES * 60 * 1000);

  await prisma.otpCode.create({ data: { phone, code, expiresAt } });
  await sendSms(phone, `Your ServLocal verification code is ${code}`);
}

export async function confirmOtp(phone: string, code: string): Promise<boolean> {
  const otp = await prisma.otpCode.findFirst({
    where: { phone, code, verified: false },
    orderBy: { createdAt: 'desc' },
  });

  if (!otp || otp.expiresAt < new Date()) {
    return false;
  }

  await prisma.otpCode.update({ where: { id: otp.id }, data: { verified: true } });
  return true;
}
```

Modify `backend/src/controllers/auth.controller.ts` — add imports and this function:

```ts
import { z } from 'zod';
import { requestOtp } from '../services/otp.service';

const phoneSchema = z.object({ phone: z.string().min(8) });

export async function sendOtp(req: Request, res: Response): Promise<void> {
  const parseResult = phoneSchema.safeParse(req.body);
  if (!parseResult.success) {
    res.status(400).json({ error: parseResult.error.flatten().fieldErrors });
    return;
  }

  await requestOtp(parseResult.data.phone);
  res.status(200).json({ message: 'Verification code sent' });
}
```

Modify `backend/src/routes/auth.routes.ts`:

```ts
import { signup, login, sendOtp } from '../controllers/auth.controller';
// ...
authRouter.post('/otp/send', sendOtp);
```

- [ ] **Step 4: Run test to verify it passes**

Run: `npx jest tests/otp.test.ts`
Expected: PASS (2 tests)

- [ ] **Step 5: Commit**

```bash
git add src/services src/controllers/auth.controller.ts src/routes/auth.routes.ts tests/otp.test.ts
git commit -m "feat: add phone OTP send endpoint"
```

---

### Task 7: Phone OTP — Verify Code

**Files:**
- Modify: `backend/src/controllers/auth.controller.ts`
- Modify: `backend/src/routes/auth.routes.ts`
- Modify: `backend/tests/otp.test.ts`

**Interfaces:**
- Consumes: `confirmOtp` (Task 6), `prisma` (Task 2).
- Produces: nothing new for later tasks.

- [ ] **Step 1: Write the failing test**

Append to `backend/tests/otp.test.ts`:

```ts
describe('POST /api/auth/otp/verify', () => {
  afterEach(async () => {
    await prisma.otpCode.deleteMany({ where: { phone } });
  });

  it('verifies a correct code', async () => {
    await request(app).post('/api/auth/otp/send').send({ phone });
    const otp = await prisma.otpCode.findFirst({ where: { phone }, orderBy: { createdAt: 'desc' } });

    const response = await request(app)
      .post('/api/auth/otp/verify')
      .send({ phone, code: otp!.code });

    expect(response.status).toBe(200);
  });

  it('rejects an incorrect code', async () => {
    await request(app).post('/api/auth/otp/send').send({ phone });

    const response = await request(app)
      .post('/api/auth/otp/verify')
      .send({ phone, code: '000000' });

    expect(response.status).toBe(400);
  });
});
```

- [ ] **Step 2: Run test to verify it fails**

Run: `npx jest tests/otp.test.ts`
Expected: FAIL (new tests get 404)

- [ ] **Step 3: Implement OTP verification**

Modify `backend/src/controllers/auth.controller.ts` — add import and function:

```ts
import { confirmOtp } from '../services/otp.service';

const verifyOtpSchema = z.object({ phone: z.string().min(8), code: z.string().length(6) });

export async function verifyOtp(req: Request, res: Response): Promise<void> {
  const parseResult = verifyOtpSchema.safeParse(req.body);
  if (!parseResult.success) {
    res.status(400).json({ error: parseResult.error.flatten().fieldErrors });
    return;
  }

  const { phone, code } = parseResult.data;
  const isValid = await confirmOtp(phone, code);

  if (!isValid) {
    res.status(400).json({ error: 'Invalid or expired code' });
    return;
  }

  await prisma.user.updateMany({ where: { phone }, data: { phoneVerified: true } });

  res.status(200).json({ message: 'Phone verified' });
}
```

Modify `backend/src/routes/auth.routes.ts`:

```ts
import { signup, login, sendOtp, verifyOtp } from '../controllers/auth.controller';
// ...
authRouter.post('/otp/verify', verifyOtp);
```

- [ ] **Step 4: Run test to verify it passes**

Run: `npx jest tests/otp.test.ts`
Expected: PASS (4 tests)

- [ ] **Step 5: Commit**

```bash
git add src/controllers/auth.controller.ts src/routes/auth.routes.ts tests/otp.test.ts
git commit -m "feat: add phone OTP verify endpoint"
```

---

### Task 8: Worker Profile Create/Get

**Files:**
- Create: `backend/src/controllers/workers.controller.ts`
- Create: `backend/src/routes/workers.routes.ts`
- Modify: `backend/src/app.ts`
- Test: `backend/tests/workers.test.ts`

**Interfaces:**
- Consumes: `requireAuth`, `AuthenticatedRequest` (Task 5), `prisma` (Task 2).
- Produces: nothing new for later tasks in this plan (later plans — Services & Pricing, Verification — extend `WorkerProfile`).

- [ ] **Step 1: Write the failing test**

Create `backend/tests/workers.test.ts`:

```ts
import request from 'supertest';
import { createApp } from '../src/app';
import { prisma } from '../src/lib/prisma';

const app = createApp();
const email = 'worker-test@example.com';

describe('Worker profile endpoints', () => {
  let token: string;
  let userId: string;

  beforeEach(async () => {
    const signupResponse = await request(app).post('/api/auth/signup').send({
      email,
      password: 'supersecret123',
      fullName: 'Marcus Johnson',
    });
    token = signupResponse.body.token;
    userId = signupResponse.body.user.id;
  });

  afterEach(async () => {
    await prisma.user.deleteMany({ where: { email } });
  });

  afterAll(async () => {
    await prisma.$disconnect();
  });

  it('creates a worker profile for the authenticated user', async () => {
    const response = await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${token}`)
      .send({ trade: 'Master Plumber', visitFee: 75, serviceArea: 'San Francisco, CA' });

    expect(response.status).toBe(201);
    expect(response.body.trade).toBe('Master Plumber');
  });

  it('rejects a second profile for the same user', async () => {
    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${token}`)
      .send({ trade: 'Master Plumber', visitFee: 75 });

    const response = await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${token}`)
      .send({ trade: 'Electrician', visitFee: 85 });

    expect(response.status).toBe(409);
  });

  it('fetches a worker profile by userId', async () => {
    await request(app)
      .post('/api/workers/profile')
      .set('Authorization', `Bearer ${token}`)
      .send({ trade: 'Master Plumber', visitFee: 75 });

    const response = await request(app).get(`/api/workers/profile/${userId}`);

    expect(response.status).toBe(200);
    expect(response.body.trade).toBe('Master Plumber');
  });
});
```

- [ ] **Step 2: Run test to verify it fails**

Run: `npx jest tests/workers.test.ts`
Expected: FAIL with 404 (routes don't exist)

- [ ] **Step 3: Implement worker profile endpoints**

Create `backend/src/controllers/workers.controller.ts`:

```ts
import { Response } from 'express';
import { z } from 'zod';
import { prisma } from '../lib/prisma';
import { AuthenticatedRequest } from '../middleware/auth';

const createWorkerProfileSchema = z.object({
  trade: z.string().min(2),
  bio: z.string().optional(),
  serviceArea: z.string().optional(),
  visitFee: z.number().positive(),
});

export async function createWorkerProfile(req: AuthenticatedRequest, res: Response): Promise<void> {
  const userId = req.user?.userId;
  if (!userId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const parseResult = createWorkerProfileSchema.safeParse(req.body);
  if (!parseResult.success) {
    res.status(400).json({ error: parseResult.error.flatten().fieldErrors });
    return;
  }

  const existing = await prisma.workerProfile.findUnique({ where: { userId } });
  if (existing) {
    res.status(409).json({ error: 'Worker profile already exists for this user' });
    return;
  }

  const profile = await prisma.workerProfile.create({
    data: { userId, ...parseResult.data },
  });

  await prisma.user.update({ where: { id: userId }, data: { role: 'WORKER' } });

  res.status(201).json(profile);
}

export async function getWorkerProfile(req: AuthenticatedRequest, res: Response): Promise<void> {
  const { userId } = req.params;

  const profile = await prisma.workerProfile.findUnique({ where: { userId } });
  if (!profile) {
    res.status(404).json({ error: 'Worker profile not found' });
    return;
  }

  res.status(200).json(profile);
}
```

Create `backend/src/routes/workers.routes.ts`:

```ts
import { Router } from 'express';
import { requireAuth } from '../middleware/auth';
import { createWorkerProfile, getWorkerProfile } from '../controllers/workers.controller';

export const workersRouter = Router();

workersRouter.post('/profile', requireAuth, createWorkerProfile);
workersRouter.get('/profile/:userId', getWorkerProfile);
```

Modify `backend/src/app.ts` — add import and mount line:

```ts
import { workersRouter } from './routes/workers.routes';
// ...
app.use('/api/workers', workersRouter);
```

- [ ] **Step 4: Run test to verify it passes**

Run: `npx jest tests/workers.test.ts`
Expected: PASS (3 tests)

- [ ] **Step 5: Commit**

```bash
git add src/controllers/workers.controller.ts src/routes/workers.routes.ts src/app.ts tests/workers.test.ts
git commit -m "feat: add worker profile create/get endpoints"
```

---

### Task 9: Profile Photo Upload

**Files:**
- Create: `backend/src/services/cloudinary.service.ts`
- Modify: `backend/src/controllers/users.controller.ts`
- Modify: `backend/src/routes/users.routes.ts`
- Test: `backend/tests/avatar.test.ts`

**Interfaces:**
- Consumes: `requireAuth`, `AuthenticatedRequest` (Task 5), `prisma` (Task 2), `env` (Task 1).
- Produces: `uploadBuffer(buffer: Buffer, folder: string): Promise<string>` (from `src/services/cloudinary.service.ts`) — reused by later plans (job photo uploads, ID verification uploads).

- [ ] **Step 1: Install additional dependencies**

Run:
```
npm install cloudinary multer
npm install --save-dev @types/multer
```

- [ ] **Step 2: Write the failing test**

Create `backend/tests/avatar.test.ts`:

```ts
import request from 'supertest';
import { createApp } from '../src/app';
import { prisma } from '../src/lib/prisma';

jest.mock('../src/services/cloudinary.service', () => ({
  uploadBuffer: jest.fn().mockResolvedValue('https://res.cloudinary.com/demo/avatars/test.jpg'),
}));

const app = createApp();
const email = 'avatar-test@example.com';

describe('POST /api/users/me/avatar', () => {
  let token: string;

  beforeEach(async () => {
    const signupResponse = await request(app).post('/api/auth/signup').send({
      email,
      password: 'supersecret123',
      fullName: 'Avatar Test',
    });
    token = signupResponse.body.token;
  });

  afterEach(async () => {
    await prisma.user.deleteMany({ where: { email } });
  });

  afterAll(async () => {
    await prisma.$disconnect();
  });

  it('uploads an avatar and saves the URL', async () => {
    const response = await request(app)
      .post('/api/users/me/avatar')
      .set('Authorization', `Bearer ${token}`)
      .attach('file', Buffer.from('fake-image-content'), 'avatar.jpg');

    expect(response.status).toBe(200);
    expect(response.body.avatarUrl).toBe('https://res.cloudinary.com/demo/avatars/test.jpg');
  });

  it('rejects requests without a file', async () => {
    const response = await request(app)
      .post('/api/users/me/avatar')
      .set('Authorization', `Bearer ${token}`);

    expect(response.status).toBe(400);
  });
});
```

Note: this test mocks `cloudinary.service` because Cloudinary is a third-party network boundary — we're testing our endpoint's logic, not Cloudinary's upload behavior.

- [ ] **Step 3: Run test to verify it fails**

Run: `npx jest tests/avatar.test.ts`
Expected: FAIL with 404 (route doesn't exist)

- [ ] **Step 4: Implement avatar upload**

Create `backend/src/services/cloudinary.service.ts`:

```ts
import { v2 as cloudinary } from 'cloudinary';
import { env } from '../config/env';

cloudinary.config({
  cloud_name: env.cloudinaryCloudName,
  api_key: env.cloudinaryApiKey,
  api_secret: env.cloudinaryApiSecret,
});

export async function uploadBuffer(buffer: Buffer, folder: string): Promise<string> {
  return new Promise((resolve, reject) => {
    const stream = cloudinary.uploader.upload_stream({ folder }, (error, result) => {
      if (error || !result) {
        reject(error ?? new Error('Upload failed'));
        return;
      }
      resolve(result.secure_url);
    });
    stream.end(buffer);
  });
}
```

Modify `backend/src/controllers/users.controller.ts` — add import and function:

```ts
import { Request } from 'express';
import { uploadBuffer } from '../services/cloudinary.service';

export async function uploadAvatar(req: AuthenticatedRequest, res: Response): Promise<void> {
  const userId = req.user?.userId;
  if (!userId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const file = (req as Request & { file?: Express.Multer.File }).file;
  if (!file) {
    res.status(400).json({ error: 'No file uploaded' });
    return;
  }

  const url = await uploadBuffer(file.buffer, 'avatars');

  const user = await prisma.user.update({
    where: { id: userId },
    data: { avatarUrl: url },
  });

  res.status(200).json({ avatarUrl: user.avatarUrl });
}
```

Modify `backend/src/routes/users.routes.ts`:

```ts
import { Router } from 'express';
import multer from 'multer';
import { requireAuth } from '../middleware/auth';
import { getCurrentUser, uploadAvatar } from '../controllers/users.controller';

const upload = multer({ storage: multer.memoryStorage(), limits: { fileSize: 5 * 1024 * 1024 } });

export const usersRouter = Router();

usersRouter.get('/me', requireAuth, getCurrentUser);
usersRouter.post('/me/avatar', requireAuth, upload.single('file'), uploadAvatar);
```

- [ ] **Step 5: Run test to verify it passes**

Run: `npx jest tests/avatar.test.ts`
Expected: PASS (2 tests)

- [ ] **Step 6: Run the full test suite**

Run: `npx jest`
Expected: All tests across all 9 tasks PASS (health, db, auth, users, otp, workers, avatar).

- [ ] **Step 7: Commit**

```bash
git add src/services/cloudinary.service.ts src/controllers/users.controller.ts src/routes/users.routes.ts package.json package-lock.json tests/avatar.test.ts
git commit -m "feat: add profile avatar upload endpoint"
```

---

## What's Next (separate plans, not part of this one)

- **Marketplace Core:** search/filter workers, booking flow, reviews, favourites
- **Reverse Marketplace + Chat:** post-a-job, offers, Socket.io real-time chat
- **Worker Subscription:** Stripe billing for the $5/month plan
- **Admin Backend:** admin auth/2FA, worker verification workflow, disputes, revenue
- **Google/Apple Sign-In:** deferred — needs OAuth app credentials created in Google Cloud Console and Apple Developer portal first (a manual prerequisite, not just code)
