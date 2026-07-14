# Chat Image Messages Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Let a client or worker attach a photo to a chat message (e.g. showing what needs fixing), closing one piece of the "Chat is REST/polling only ... deliberately excludes image/voice/location message types" gap — image only, per explicit user decision; voice and location messages are still out of scope.

**Architecture:** One new nullable `String` column on `Message` (`imageUrl`), plus a new multipart-upload endpoint that reuses the existing `uploadBuffer` Cloudinary service (the same one `POST /api/users/me/avatar` already uses) to store the image and create a `Message` row with `imageUrl` set instead of `content`.

**Tech Stack:** TypeScript (`strict: true`), Express, Multer (in-memory upload, already a dependency via avatar upload), Cloudinary (`uploadBuffer`), Prisma + PostgreSQL (Neon), Zod, JWT auth (`requireAuth`), Jest + Supertest (tests hit the real Neon database; only the Cloudinary network call is mocked, matching `tests/avatar.test.ts`'s existing convention).

## Global Constraints

- Only image messages are in scope. Voice messages and location-sharing messages are explicitly NOT part of this plan (user decision) — do not add fields, endpoints, or tests for them.
- `Message.content` becomes nullable (`String?`) and `Message.imageUrl String?` is added — a message has either `content` set (text message, existing behavior, unchanged) or `imageUrl` set (new image message), never both, enforced by each endpoint only ever setting the field it owns.
- The new endpoint reuses the existing `uploadBuffer(buffer: Buffer, folder: string): Promise<string>` from `backend/src/services/cloudinary.service.ts` — do not add a new upload service or duplicate Cloudinary config.
- File upload size limit matches the existing avatar-upload precedent exactly: 5 MB (`multer({ storage: multer.memoryStorage(), limits: { fileSize: 5 * 1024 * 1024 } })`), local `multer` instance per route file (matches `backend/src/routes/users.routes.ts`'s existing pattern — no shared multer module).
- Same guards as the existing `sendMessage` endpoint: `requireAuth`, `404` if the conversation doesn't exist, `403` if the caller is not a participant, `400` if no file is attached (matches `POST /api/users/me/avatar`'s exact `400` wording pattern for "no file").
- Tests hit the real Neon test database for everything except the Cloudinary call, which is mocked exactly like `tests/avatar.test.ts`: `jest.mock('../src/services/cloudinary.service', () => ({ uploadBuffer: jest.fn().mockResolvedValue('https://res.cloudinary.com/demo/...') }))`.
- After this plan's migration lands on `main`, `npx prisma generate` must be run in `backend/` before `npm test` will pass — a known, recurring step for every schema-changing plan in this project.

### Deliberately excluded from this plan

- Voice messages and location-sharing messages — explicit user decision, tracked as a still-open gap in `CLAUDE.md`, not silently dropped.
- No caption support on image messages (no combined `content` + `imageUrl` on one row) — an image message's `content` stays `null`. Adding a caption is a natural follow-up if wanted later, not assumed here.
- No client-side image compression/resizing decisions — Cloudinary receives whatever buffer Multer hands it, identical to how avatar upload already works.
- No change to the existing text-message `sendMessage` endpoint's Zod schema or behavior — it still requires non-empty `content`, unaffected by `content` becoming nullable at the database level.

## File Structure

- Modify: `backend/prisma/schema.prisma` — `Message.content` becomes `String?`, add `Message.imageUrl String?`.
- Modify: `backend/src/controllers/chat.controller.ts` — add `sendImageMessage`; extend `listConversations`'s `lastMessage` shape to include `imageUrl`.
- Modify: `backend/src/routes/chat.routes.ts` — add a local `multer` instance and the new route.
- Modify: `backend/tests/chat.test.ts` — add the Cloudinary mock and new tests.

---

### Task 1: Add `imageUrl`, make `content` nullable, add the image-send endpoint

**Files:**
- Modify: `backend/prisma/schema.prisma:205-217` (the `Message` model)
- Modify: `backend/src/controllers/chat.controller.ts:93-95` (lastMessage shape), and append a new function
- Modify: `backend/src/routes/chat.routes.ts`
- Test: `backend/tests/chat.test.ts`

**Interfaces:**
- Consumes: `uploadBuffer(buffer: Buffer, folder: string): Promise<string>` from `../services/cloudinary.service` (existing, unchanged).
- Produces: `Message.imageUrl String?` Prisma field, `Message.content` now `String?`. `sendImageMessage(req: AuthenticatedRequest, res: Response): Promise<void>` → `POST /api/conversations/:id/messages/image` (multipart, field name `file`), `201` with the created `Message` (`imageUrl` set, `content` null).

- [ ] **Step 1: Update the schema**

Open `backend/prisma/schema.prisma`. Find the `Message` model and change `content String` to `content String?`, then add `imageUrl String?` immediately after it:

```prisma
model Message {
  id             String       @id @default(uuid())
  conversationId String
  conversation   Conversation @relation(fields: [conversationId], references: [id], onDelete: Cascade)
  senderId       String
  sender         User         @relation(fields: [senderId], references: [id], onDelete: Cascade)
  content        String?
  imageUrl       String?
  readAt         DateTime?
  createdAt      DateTime     @default(now())

  @@index([conversationId])
  @@map("messages")
}
```

- [ ] **Step 2: Run the migration**

Run (from `backend/`): `npx prisma migrate dev --name add_message_image_url`

Expected: migration applies cleanly (an `ALTER COLUMN content DROP NOT NULL` plus an `ADD COLUMN imageUrl` — dropping a NOT NULL constraint is always safe against existing rows), Prisma client regenerates. If you see an `EPERM`/rename warning on the query-engine binary, that is a known-harmless Windows quirk — confirm the client actually updated by checking that `node_modules/.prisma/client/index.d.ts` contains `imageUrl`.

- [ ] **Step 3: Write the failing tests**

Add this `jest.mock` call at the very top of `backend/tests/chat.test.ts`, immediately after the existing `import` lines and before the `const app = createApp();` line:

```ts
jest.mock('../src/services/cloudinary.service', () => ({
  uploadBuffer: jest.fn().mockResolvedValue('https://res.cloudinary.com/demo/chat-images/test.jpg'),
}));
```

Then append this new `describe` block at the end of the file:

```ts
describe('POST /api/conversations/:id/messages/image', () => {
  afterEach(cleanupChatFixtures);

  afterAll(async () => {
    await prisma.$disconnect();
  });

  it('sends an image message and stores the Cloudinary URL', async () => {
    const userA = await createUserAndToken(userAEmail, 'Chat User A');
    const userB = await createUserAndToken(userBEmail, 'Chat User B');

    const startRes = await request(app)
      .post('/api/conversations/start')
      .set('Authorization', `Bearer ${userA.token}`)
      .send({ otherUserId: userB.userId });

    const response = await request(app)
      .post(`/api/conversations/${startRes.body.id}/messages/image`)
      .set('Authorization', `Bearer ${userA.token}`)
      .attach('file', Buffer.from('fake-image-content'), 'leak.jpg');

    expect(response.status).toBe(201);
    expect(response.body.imageUrl).toBe('https://res.cloudinary.com/demo/chat-images/test.jpg');
    expect(response.body.content).toBeNull();
    expect(response.body.senderId).toBe(userA.userId);
  });

  it('rejects a request without a file', async () => {
    const userA = await createUserAndToken(userAEmail, 'Chat User A');
    const userB = await createUserAndToken(userBEmail, 'Chat User B');

    const startRes = await request(app)
      .post('/api/conversations/start')
      .set('Authorization', `Bearer ${userA.token}`)
      .send({ otherUserId: userB.userId });

    const response = await request(app)
      .post(`/api/conversations/${startRes.body.id}/messages/image`)
      .set('Authorization', `Bearer ${userA.token}`);

    expect(response.status).toBe(400);
  });

  it('rejects a non-participant sending an image message', async () => {
    const userA = await createUserAndToken(userAEmail, 'Chat User A');
    const userB = await createUserAndToken(userBEmail, 'Chat User B');
    const userC = await createUserAndToken(userCEmail, 'Chat User C');

    const startRes = await request(app)
      .post('/api/conversations/start')
      .set('Authorization', `Bearer ${userA.token}`)
      .send({ otherUserId: userB.userId });

    const response = await request(app)
      .post(`/api/conversations/${startRes.body.id}/messages/image`)
      .set('Authorization', `Bearer ${userC.token}`)
      .attach('file', Buffer.from('fake-image-content'), 'leak.jpg');

    expect(response.status).toBe(403);
  });

  it('rejects sending an image to a nonexistent conversation', async () => {
    const userA = await createUserAndToken(userAEmail, 'Chat User A');

    const response = await request(app)
      .post('/api/conversations/00000000-0000-0000-0000-000000000000/messages/image')
      .set('Authorization', `Bearer ${userA.token}`)
      .attach('file', Buffer.from('fake-image-content'), 'leak.jpg');

    expect(response.status).toBe(404);
  });

  it('shows the image message in conversation history with a null content', async () => {
    const userA = await createUserAndToken(userAEmail, 'Chat User A');
    const userB = await createUserAndToken(userBEmail, 'Chat User B');

    const startRes = await request(app)
      .post('/api/conversations/start')
      .set('Authorization', `Bearer ${userA.token}`)
      .send({ otherUserId: userB.userId });
    const conversationId = startRes.body.id;

    await request(app)
      .post(`/api/conversations/${conversationId}/messages/image`)
      .set('Authorization', `Bearer ${userA.token}`)
      .attach('file', Buffer.from('fake-image-content'), 'leak.jpg');

    const response = await request(app)
      .get(`/api/conversations/${conversationId}/messages`)
      .set('Authorization', `Bearer ${userA.token}`);

    expect(response.status).toBe(200);
    expect(response.body.messages).toHaveLength(1);
    expect(response.body.messages[0].imageUrl).toBe('https://res.cloudinary.com/demo/chat-images/test.jpg');
    expect(response.body.messages[0].content).toBeNull();
  });

  it('shows the image message as the inbox lastMessage with imageUrl set', async () => {
    const userA = await createUserAndToken(userAEmail, 'Chat User A');
    const userB = await createUserAndToken(userBEmail, 'Chat User B');

    const startRes = await request(app)
      .post('/api/conversations/start')
      .set('Authorization', `Bearer ${userA.token}`)
      .send({ otherUserId: userB.userId });
    const conversationId = startRes.body.id;

    await request(app)
      .post(`/api/conversations/${conversationId}/messages/image`)
      .set('Authorization', `Bearer ${userA.token}`)
      .attach('file', Buffer.from('fake-image-content'), 'leak.jpg');

    const response = await request(app)
      .get('/api/conversations')
      .set('Authorization', `Bearer ${userA.token}`);

    expect(response.status).toBe(200);
    expect(response.body.conversations[0].lastMessage.imageUrl).toBe(
      'https://res.cloudinary.com/demo/chat-images/test.jpg'
    );
    expect(response.body.conversations[0].lastMessage.content).toBeNull();
  });
});
```

- [ ] **Step 4: Run the tests to verify they fail**

Run: `npx jest tests/chat.test.ts`
Expected: FAIL — `POST /api/conversations/:id/messages/image` is not registered yet (`404`), and the inbox/history tests fail because `imageUrl` is `undefined` on the response, not the expected URL.

- [ ] **Step 5: Implement the endpoint**

Modify `backend/src/controllers/chat.controller.ts`. First, add this import at the top of the file, alongside the existing ones:

```ts
import { uploadBuffer } from '../services/cloudinary.service';
```

Update the `lastMessage` line inside `listConversations` (currently `lastMessage: lastMessage ? { content: lastMessage.content, senderId: lastMessage.senderId, createdAt: lastMessage.createdAt } : null,`) to also include `imageUrl`:

```ts
        lastMessage: lastMessage
          ? {
              content: lastMessage.content,
              imageUrl: lastMessage.imageUrl,
              senderId: lastMessage.senderId,
              createdAt: lastMessage.createdAt,
            }
          : null,
```

Add this new function at the end of the file:

```ts
export async function sendImageMessage(req: AuthenticatedRequest, res: Response): Promise<void> {
  const userId = req.user?.userId;
  if (!userId) {
    res.status(401).json({ error: 'Not authenticated' });
    return;
  }

  const file = (req as AuthenticatedRequest & { file?: Express.Multer.File }).file;
  if (!file) {
    res.status(400).json({ error: 'No file uploaded' });
    return;
  }

  const { id } = req.params;
  const conversation = await prisma.conversation.findUnique({ where: { id } });

  if (!conversation) {
    res.status(404).json({ error: 'Conversation not found' });
    return;
  }

  if (conversation.participantOneId !== userId && conversation.participantTwoId !== userId) {
    res.status(403).json({ error: 'You do not have access to this conversation' });
    return;
  }

  const imageUrl = await uploadBuffer(file.buffer, 'chat-images');

  const message = await prisma.message.create({
    data: { conversationId: id, senderId: userId, imageUrl },
  });

  res.status(201).json(message);
}
```

Modify `backend/src/routes/chat.routes.ts` to its final form:

```ts
import { Router } from 'express';
import multer from 'multer';
import { requireAuth } from '../middleware/auth';
import {
  startConversation,
  listConversations,
  listMessages,
  sendMessage,
  markConversationRead,
  sendImageMessage,
} from '../controllers/chat.controller';

const upload = multer({ storage: multer.memoryStorage(), limits: { fileSize: 5 * 1024 * 1024 } });

export const chatRouter = Router();

chatRouter.post('/start', requireAuth, startConversation);
chatRouter.get('/', requireAuth, listConversations);
chatRouter.get('/:id/messages', requireAuth, listMessages);
chatRouter.post('/:id/messages', requireAuth, sendMessage);
chatRouter.post('/:id/messages/image', requireAuth, upload.single('file'), sendImageMessage);
chatRouter.post('/:id/read', requireAuth, markConversationRead);
```

- [ ] **Step 6: Run the tests to verify they pass**

Run: `npx jest tests/chat.test.ts`
Expected: PASS (27 tests — the existing 21 plus these 6 new ones)

- [ ] **Step 7: Run the full suite**

Run: `npm test`
Expected: PASS (186 tests — 180 existing + 6 new)

- [ ] **Step 8: Commit**

```bash
git add backend/prisma/schema.prisma backend/prisma/migrations backend/src/controllers/chat.controller.ts backend/src/routes/chat.routes.ts backend/tests/chat.test.ts
git commit -m "feat: add image message support to chat"
```
