import request from 'supertest';
import { createApp } from '../src/app';
import { prisma } from '../src/lib/prisma';
import { uploadBuffer } from '../src/services/cloudinary.service';

jest.mock('../src/services/cloudinary.service', () => ({
  uploadBuffer: jest.fn().mockResolvedValue('https://res.cloudinary.com/demo/chat-images/test.jpg'),
}));

const app = createApp();
const mockedUploadBuffer = uploadBuffer as jest.Mock;
const userAEmail = 'chat-user-a@example.com';
const userBEmail = 'chat-user-b@example.com';
const userCEmail = 'chat-user-c@example.com';
const adminEmail = 'chat-admin@example.com';
const ALL_TEST_EMAILS = [userAEmail, userBEmail, userCEmail, adminEmail];

const CHAT_TEST_PHONES: Record<string, string> = {
  [userAEmail]: '+15555550044',
  [userBEmail]: '+15555550045',
  [userCEmail]: '+15555550046',
};

export async function createUserAndToken(
  email: string,
  fullName: string
): Promise<{ token: string; userId: string }> {
  const res = await request(app).post('/api/auth/signup').send({
    email,
    password: 'supersecret123',
    fullName,
    phone: CHAT_TEST_PHONES[email] ?? '+15555550047',
  });
  return { token: res.body.token, userId: res.body.user.id };
}

export async function createAdminAndToken(): Promise<{ token: string; userId: string }> {
  const signup = await request(app).post('/api/auth/signup').send({
    email: adminEmail,
    password: 'supersecret123',
    fullName: 'Chat Admin',
    phone: '+15555550043',
  });
  await prisma.user.update({ where: { email: adminEmail }, data: { role: 'ADMIN' } });
  const login = await request(app).post('/api/auth/login').send({ email: adminEmail, password: 'supersecret123' });
  return { token: login.body.token, userId: signup.body.user.id };
}

export async function cleanupChatFixtures(): Promise<void> {
  await prisma.message.deleteMany({ where: { sender: { email: { in: ALL_TEST_EMAILS } } } });
  await prisma.conversation.deleteMany({
    where: {
      OR: [
        { participantOne: { email: { in: ALL_TEST_EMAILS } } },
        { participantTwo: { email: { in: ALL_TEST_EMAILS } } },
      ],
    },
  });
  await prisma.user.deleteMany({ where: { email: { in: ALL_TEST_EMAILS } } });
}

describe('POST /api/conversations/start', () => {
  afterEach(cleanupChatFixtures);

  afterAll(async () => {
    await prisma.$disconnect();
  });

  it('starts a new conversation between two users', async () => {
    const userA = await createUserAndToken(userAEmail, 'Chat User A');
    const userB = await createUserAndToken(userBEmail, 'Chat User B');

    const response = await request(app)
      .post('/api/conversations/start')
      .set('Authorization', `Bearer ${userA.token}`)
      .send({ otherUserId: userB.userId });

    expect(response.status).toBe(200);
    expect(response.body.id).toBeDefined();
    expect([response.body.participantOneId, response.body.participantTwoId].sort()).toEqual(
      [userA.userId, userB.userId].sort()
    );
  });

  it('returns the same conversation regardless of which participant starts it', async () => {
    const userA = await createUserAndToken(userAEmail, 'Chat User A');
    const userB = await createUserAndToken(userBEmail, 'Chat User B');

    const first = await request(app)
      .post('/api/conversations/start')
      .set('Authorization', `Bearer ${userA.token}`)
      .send({ otherUserId: userB.userId });

    const second = await request(app)
      .post('/api/conversations/start')
      .set('Authorization', `Bearer ${userB.token}`)
      .send({ otherUserId: userA.userId });

    expect(first.status).toBe(200);
    expect(second.status).toBe(200);
    expect(second.body.id).toBe(first.body.id);
  });

  it('rejects starting a conversation with yourself', async () => {
    const userA = await createUserAndToken(userAEmail, 'Chat User A');

    const response = await request(app)
      .post('/api/conversations/start')
      .set('Authorization', `Bearer ${userA.token}`)
      .send({ otherUserId: userA.userId });

    expect(response.status).toBe(400);
  });

  it('rejects a nonexistent otherUserId', async () => {
    const userA = await createUserAndToken(userAEmail, 'Chat User A');

    const response = await request(app)
      .post('/api/conversations/start')
      .set('Authorization', `Bearer ${userA.token}`)
      .send({ otherUserId: '00000000-0000-0000-0000-000000000000' });

    expect(response.status).toBe(404);
  });

  it('rejects starting a conversation with an admin account', async () => {
    const userA = await createUserAndToken(userAEmail, 'Chat User A');
    const admin = await createAdminAndToken();

    const response = await request(app)
      .post('/api/conversations/start')
      .set('Authorization', `Bearer ${userA.token}`)
      .send({ otherUserId: admin.userId });

    expect(response.status).toBe(400);
  });

  it('rejects an admin account starting a conversation', async () => {
    const userA = await createUserAndToken(userAEmail, 'Chat User A');
    const admin = await createAdminAndToken();

    const response = await request(app)
      .post('/api/conversations/start')
      .set('Authorization', `Bearer ${admin.token}`)
      .send({ otherUserId: userA.userId });

    expect(response.status).toBe(400);
  });
});

describe('GET /api/conversations', () => {
  afterEach(cleanupChatFixtures);

  afterAll(async () => {
    await prisma.$disconnect();
  });

  it('lists conversations for the authenticated user with last message and unread count', async () => {
    const userA = await createUserAndToken(userAEmail, 'Chat User A');
    const userB = await createUserAndToken(userBEmail, 'Chat User B');

    const startRes = await request(app)
      .post('/api/conversations/start')
      .set('Authorization', `Bearer ${userA.token}`)
      .send({ otherUserId: userB.userId });
    const conversationId = startRes.body.id;

    await prisma.message.create({
      data: { conversationId, senderId: userB.userId, content: 'Hi there!' },
    });

    const response = await request(app)
      .get('/api/conversations')
      .set('Authorization', `Bearer ${userA.token}`);

    expect(response.status).toBe(200);
    expect(response.body.conversations).toHaveLength(1);
    expect(response.body.conversations[0].id).toBe(conversationId);
    expect(response.body.conversations[0].otherParticipant.id).toBe(userB.userId);
    expect(response.body.conversations[0].lastMessage.content).toBe('Hi there!');
    expect(response.body.conversations[0].unreadCount).toBe(1);
  });

  it('does not list a conversation belonging to other users', async () => {
    const userA = await createUserAndToken(userAEmail, 'Chat User A');
    const userB = await createUserAndToken(userBEmail, 'Chat User B');
    const userC = await createUserAndToken(userCEmail, 'Chat User C');

    await request(app)
      .post('/api/conversations/start')
      .set('Authorization', `Bearer ${userB.token}`)
      .send({ otherUserId: userC.userId });

    const response = await request(app)
      .get('/api/conversations')
      .set('Authorization', `Bearer ${userA.token}`);

    expect(response.status).toBe(200);
    expect(response.body.conversations).toHaveLength(0);
  });

  it('sorts conversations by most recent activity, newest first', async () => {
    const userA = await createUserAndToken(userAEmail, 'Chat User A');
    const userB = await createUserAndToken(userBEmail, 'Chat User B');
    const userC = await createUserAndToken(userCEmail, 'Chat User C');

    const convAB = await request(app)
      .post('/api/conversations/start')
      .set('Authorization', `Bearer ${userA.token}`)
      .send({ otherUserId: userB.userId });

    const convAC = await request(app)
      .post('/api/conversations/start')
      .set('Authorization', `Bearer ${userA.token}`)
      .send({ otherUserId: userC.userId });

    await prisma.message.create({
      data: {
        conversationId: convAB.body.id,
        senderId: userB.userId,
        content: 'Older message',
        createdAt: new Date('2020-01-01T00:00:00.000Z'),
      },
    });
    await prisma.message.create({
      data: {
        conversationId: convAC.body.id,
        senderId: userC.userId,
        content: 'Newer message',
        createdAt: new Date('2020-01-01T01:00:00.000Z'),
      },
    });

    const response = await request(app)
      .get('/api/conversations')
      .set('Authorization', `Bearer ${userA.token}`);

    expect(response.status).toBe(200);
    expect(response.body.conversations).toHaveLength(2);
    expect(response.body.conversations[0].id).toBe(convAC.body.id);
    expect(response.body.conversations[1].id).toBe(convAB.body.id);
  });

  it('lists a conversation with no messages yet, with a null lastMessage', async () => {
    const userA = await createUserAndToken(userAEmail, 'Chat User A');
    const userB = await createUserAndToken(userBEmail, 'Chat User B');

    const startRes = await request(app)
      .post('/api/conversations/start')
      .set('Authorization', `Bearer ${userA.token}`)
      .send({ otherUserId: userB.userId });

    const response = await request(app)
      .get('/api/conversations')
      .set('Authorization', `Bearer ${userA.token}`);

    expect(response.status).toBe(200);
    expect(response.body.conversations).toHaveLength(1);
    expect(response.body.conversations[0].id).toBe(startRes.body.id);
    expect(response.body.conversations[0].lastMessage).toBeNull();
    expect(response.body.conversations[0].unreadCount).toBe(0);
  });

  it("excludes the caller's own sent messages from unreadCount", async () => {
    const userA = await createUserAndToken(userAEmail, 'Chat User A');
    const userB = await createUserAndToken(userBEmail, 'Chat User B');

    const startRes = await request(app)
      .post('/api/conversations/start')
      .set('Authorization', `Bearer ${userA.token}`)
      .send({ otherUserId: userB.userId });
    const conversationId = startRes.body.id;

    await prisma.message.create({
      data: { conversationId, senderId: userA.userId, content: 'From A (caller)' },
    });
    await prisma.message.create({
      data: { conversationId, senderId: userB.userId, content: 'From B' },
    });
    await prisma.message.create({
      data: { conversationId, senderId: userB.userId, content: 'From B again' },
    });

    const response = await request(app)
      .get('/api/conversations')
      .set('Authorization', `Bearer ${userA.token}`);

    expect(response.status).toBe(200);
    expect(response.body.conversations[0].unreadCount).toBe(2);
  });
});

describe('GET /api/conversations/:id/messages', () => {
  afterEach(cleanupChatFixtures);

  afterAll(async () => {
    await prisma.$disconnect();
  });

  it('returns messages in ascending chronological order', async () => {
    const userA = await createUserAndToken(userAEmail, 'Chat User A');
    const userB = await createUserAndToken(userBEmail, 'Chat User B');

    const startRes = await request(app)
      .post('/api/conversations/start')
      .set('Authorization', `Bearer ${userA.token}`)
      .send({ otherUserId: userB.userId });
    const conversationId = startRes.body.id;

    await prisma.message.create({
      data: {
        conversationId,
        senderId: userA.userId,
        content: 'First',
        createdAt: new Date('2020-01-01T00:00:00.000Z'),
      },
    });
    await prisma.message.create({
      data: {
        conversationId,
        senderId: userB.userId,
        content: 'Second',
        createdAt: new Date('2020-01-01T00:01:00.000Z'),
      },
    });

    const response = await request(app)
      .get(`/api/conversations/${conversationId}/messages`)
      .set('Authorization', `Bearer ${userA.token}`);

    expect(response.status).toBe(200);
    expect(response.body.messages.map((m: { content: string }) => m.content)).toEqual(['First', 'Second']);
  });

  it('paginates older messages onto page 2', async () => {
    const userA = await createUserAndToken(userAEmail, 'Chat User A');
    const userB = await createUserAndToken(userBEmail, 'Chat User B');

    const startRes = await request(app)
      .post('/api/conversations/start')
      .set('Authorization', `Bearer ${userA.token}`)
      .send({ otherUserId: userB.userId });
    const conversationId = startRes.body.id;

    await prisma.message.create({
      data: {
        conversationId,
        senderId: userA.userId,
        content: 'Older',
        createdAt: new Date('2020-01-01T00:00:00.000Z'),
      },
    });
    await prisma.message.create({
      data: {
        conversationId,
        senderId: userB.userId,
        content: 'Newer',
        createdAt: new Date('2020-01-01T00:01:00.000Z'),
      },
    });

    const response = await request(app)
      .get(`/api/conversations/${conversationId}/messages?page=2&limit=1`)
      .set('Authorization', `Bearer ${userA.token}`);

    expect(response.status).toBe(200);
    expect(response.body.messages).toHaveLength(1);
    expect(response.body.messages[0].content).toBe('Older');
  });

  it('rejects a non-participant fetching messages', async () => {
    const userA = await createUserAndToken(userAEmail, 'Chat User A');
    const userB = await createUserAndToken(userBEmail, 'Chat User B');
    const userC = await createUserAndToken(userCEmail, 'Chat User C');

    const startRes = await request(app)
      .post('/api/conversations/start')
      .set('Authorization', `Bearer ${userA.token}`)
      .send({ otherUserId: userB.userId });

    const response = await request(app)
      .get(`/api/conversations/${startRes.body.id}/messages`)
      .set('Authorization', `Bearer ${userC.token}`);

    expect(response.status).toBe(403);
  });

  it('rejects fetching messages for a nonexistent conversation', async () => {
    const userA = await createUserAndToken(userAEmail, 'Chat User A');

    const response = await request(app)
      .get('/api/conversations/00000000-0000-0000-0000-000000000000/messages')
      .set('Authorization', `Bearer ${userA.token}`);

    expect(response.status).toBe(404);
  });
});

describe('POST /api/conversations/:id/messages', () => {
  afterEach(cleanupChatFixtures);

  afterAll(async () => {
    await prisma.$disconnect();
  });

  it('sends a message in an existing conversation', async () => {
    const userA = await createUserAndToken(userAEmail, 'Chat User A');
    const userB = await createUserAndToken(userBEmail, 'Chat User B');

    const startRes = await request(app)
      .post('/api/conversations/start')
      .set('Authorization', `Bearer ${userA.token}`)
      .send({ otherUserId: userB.userId });

    const response = await request(app)
      .post(`/api/conversations/${startRes.body.id}/messages`)
      .set('Authorization', `Bearer ${userA.token}`)
      .send({ content: 'Hello Marcus!' });

    expect(response.status).toBe(201);
    expect(response.body.content).toBe('Hello Marcus!');
    expect(response.body.senderId).toBe(userA.userId);
  });

  it('rejects an empty message', async () => {
    const userA = await createUserAndToken(userAEmail, 'Chat User A');
    const userB = await createUserAndToken(userBEmail, 'Chat User B');

    const startRes = await request(app)
      .post('/api/conversations/start')
      .set('Authorization', `Bearer ${userA.token}`)
      .send({ otherUserId: userB.userId });

    const response = await request(app)
      .post(`/api/conversations/${startRes.body.id}/messages`)
      .set('Authorization', `Bearer ${userA.token}`)
      .send({ content: '   ' });

    expect(response.status).toBe(400);
  });

  it('rejects a non-participant sending a message', async () => {
    const userA = await createUserAndToken(userAEmail, 'Chat User A');
    const userB = await createUserAndToken(userBEmail, 'Chat User B');
    const userC = await createUserAndToken(userCEmail, 'Chat User C');

    const startRes = await request(app)
      .post('/api/conversations/start')
      .set('Authorization', `Bearer ${userA.token}`)
      .send({ otherUserId: userB.userId });

    const response = await request(app)
      .post(`/api/conversations/${startRes.body.id}/messages`)
      .set('Authorization', `Bearer ${userC.token}`)
      .send({ content: 'Sneaky' });

    expect(response.status).toBe(403);
  });

  it('rejects sending to a nonexistent conversation', async () => {
    const userA = await createUserAndToken(userAEmail, 'Chat User A');

    const response = await request(app)
      .post('/api/conversations/00000000-0000-0000-0000-000000000000/messages')
      .set('Authorization', `Bearer ${userA.token}`)
      .send({ content: 'Hello?' });

    expect(response.status).toBe(404);
  });
});

describe('POST /api/conversations/:id/read', () => {
  afterEach(cleanupChatFixtures);

  afterAll(async () => {
    await prisma.$disconnect();
  });

  it("marks the other participant's unread messages as read and clears the inbox unread count", async () => {
    const userA = await createUserAndToken(userAEmail, 'Chat User A');
    const userB = await createUserAndToken(userBEmail, 'Chat User B');

    const startRes = await request(app)
      .post('/api/conversations/start')
      .set('Authorization', `Bearer ${userA.token}`)
      .send({ otherUserId: userB.userId });
    const conversationId = startRes.body.id;

    await request(app)
      .post(`/api/conversations/${conversationId}/messages`)
      .set('Authorization', `Bearer ${userB.token}`)
      .send({ content: 'Are you available tomorrow?' });
    await request(app)
      .post(`/api/conversations/${conversationId}/messages`)
      .set('Authorization', `Bearer ${userA.token}`)
      .send({ content: 'Yes, morning works' });

    const readResponse = await request(app)
      .post(`/api/conversations/${conversationId}/read`)
      .set('Authorization', `Bearer ${userA.token}`);

    expect(readResponse.status).toBe(200);
    expect(readResponse.body.markedRead).toBe(1);

    const ownMessage = await prisma.message.findFirst({ where: { conversationId, senderId: userA.userId } });
    expect(ownMessage?.readAt).toBeNull();

    const inboxResponse = await request(app)
      .get('/api/conversations')
      .set('Authorization', `Bearer ${userA.token}`);
    expect(inboxResponse.body.conversations[0].unreadCount).toBe(0);
  });

  it('rejects a non-participant marking a conversation read', async () => {
    const userA = await createUserAndToken(userAEmail, 'Chat User A');
    const userB = await createUserAndToken(userBEmail, 'Chat User B');
    const userC = await createUserAndToken(userCEmail, 'Chat User C');

    const startRes = await request(app)
      .post('/api/conversations/start')
      .set('Authorization', `Bearer ${userA.token}`)
      .send({ otherUserId: userB.userId });

    const response = await request(app)
      .post(`/api/conversations/${startRes.body.id}/read`)
      .set('Authorization', `Bearer ${userC.token}`);

    expect(response.status).toBe(403);
  });
});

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

  it('returns a clean error response instead of hanging when the upload service rejects', async () => {
    mockedUploadBuffer.mockRejectedValueOnce(new Error('Cloudinary is unreachable'));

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

    expect(response.status).toBe(500);
    expect(response.body).toEqual({ error: 'Internal server error' });
  });
});
