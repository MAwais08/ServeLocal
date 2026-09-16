import request from 'supertest';
import { createApp } from '../src/app';
import { prisma } from '../src/lib/prisma';

const app = createApp();
const clientEmail = 'address-client@example.com';
const otherClientEmail = 'address-other-client@example.com';
const workerEmail = 'address-worker@example.com';

async function cleanup(): Promise<void> {
  await prisma.client.deleteMany({ where: { email: { in: [clientEmail, otherClientEmail] } } });
  await prisma.worker.deleteMany({ where: { email: workerEmail } });
}

async function signupClient(email: string): Promise<string> {
  const res = await request(app).post('/api/auth/signup').send({
    email,
    password: 'supersecret123',
    fullName: 'Address Test Client',
    phone: email === clientEmail ? '+15555550070' : '+15555550071',
    role: 'CLIENT',
  });
  return res.body.token;
}

describe('Address book (/api/addresses)', () => {
  let clientToken: string;

  beforeEach(async () => {
    await cleanup();
    clientToken = await signupClient(clientEmail);
  });

  afterEach(cleanup);

  afterAll(async () => {
    await prisma.$disconnect();
  });

  it('rejects requests without a token', async () => {
    const res = await request(app).get('/api/addresses');
    expect(res.status).toBe(401);
  });

  it('rejects a worker from reading or creating addresses', async () => {
    const workerSignup = await request(app).post('/api/auth/signup').send({
      email: workerEmail,
      password: 'supersecret123',
      fullName: 'Address Test Worker',
      phone: '+15555550072',
      role: 'WORKER',
    });
    const workerToken = workerSignup.body.token;

    const listRes = await request(app).get('/api/addresses').set('Authorization', `Bearer ${workerToken}`);
    expect(listRes.status).toBe(403);

    const createRes = await request(app)
      .post('/api/addresses')
      .set('Authorization', `Bearer ${workerToken}`)
      .send({ label: 'Shop', line: '1 Main St' });
    expect(createRes.status).toBe(403);
  });

  it('the first saved address becomes the default automatically', async () => {
    const res = await request(app)
      .post('/api/addresses')
      .set('Authorization', `Bearer ${clientToken}`)
      .send({ kind: 'HOME', label: 'Home', line: '142 Market St' });

    expect(res.status).toBe(201);
    expect(res.body.isDefault).toBe(true);
  });

  it('a second address does not become default unless requested', async () => {
    await request(app)
      .post('/api/addresses')
      .set('Authorization', `Bearer ${clientToken}`)
      .send({ kind: 'HOME', label: 'Home', line: '142 Market St' });

    const second = await request(app)
      .post('/api/addresses')
      .set('Authorization', `Bearer ${clientToken}`)
      .send({ kind: 'WORK', label: 'Work', line: '55 Kearny St' });

    expect(second.body.isDefault).toBe(false);

    const list = await request(app).get('/api/addresses').set('Authorization', `Bearer ${clientToken}`);
    expect(list.body.addresses.length).toBe(2);
    expect(list.body.addresses.find((a: any) => a.label === 'Home').isDefault).toBe(true);
  });

  it('creating with isDefault: true switches the default to the new address', async () => {
    await request(app)
      .post('/api/addresses')
      .set('Authorization', `Bearer ${clientToken}`)
      .send({ kind: 'HOME', label: 'Home', line: '142 Market St' });

    const second = await request(app)
      .post('/api/addresses')
      .set('Authorization', `Bearer ${clientToken}`)
      .send({ kind: 'WORK', label: 'Work', line: '55 Kearny St', isDefault: true });

    expect(second.body.isDefault).toBe(true);

    const list = await request(app).get('/api/addresses').set('Authorization', `Bearer ${clientToken}`);
    expect(list.body.addresses.find((a: any) => a.label === 'Home').isDefault).toBe(false);
    expect(list.body.addresses.find((a: any) => a.label === 'Work').isDefault).toBe(true);
  });

  it('updates label, line and kind', async () => {
    const created = await request(app)
      .post('/api/addresses')
      .set('Authorization', `Bearer ${clientToken}`)
      .send({ kind: 'HOME', label: 'Home', line: '142 Market St' });

    const updated = await request(app)
      .patch(`/api/addresses/${created.body.id}`)
      .set('Authorization', `Bearer ${clientToken}`)
      .send({ label: 'Mum\'s place', line: '9 Oak Ave', kind: 'OTHER' });

    expect(updated.status).toBe(200);
    expect(updated.body.label).toBe('Mum\'s place');
    expect(updated.body.line).toBe('9 Oak Ave');
    expect(updated.body.kind).toBe('OTHER');
  });

  it('rejects editing or deleting another client\'s address', async () => {
    const created = await request(app)
      .post('/api/addresses')
      .set('Authorization', `Bearer ${clientToken}`)
      .send({ kind: 'HOME', label: 'Home', line: '142 Market St' });

    const otherToken = await signupClient(otherClientEmail);

    const editRes = await request(app)
      .patch(`/api/addresses/${created.body.id}`)
      .set('Authorization', `Bearer ${otherToken}`)
      .send({ label: 'Hijacked' });
    expect(editRes.status).toBe(403);

    const deleteRes = await request(app)
      .delete(`/api/addresses/${created.body.id}`)
      .set('Authorization', `Bearer ${otherToken}`);
    expect(deleteRes.status).toBe(403);
  });

  it('deleting the default address promotes the next-oldest remaining one', async () => {
    const first = await request(app)
      .post('/api/addresses')
      .set('Authorization', `Bearer ${clientToken}`)
      .send({ kind: 'HOME', label: 'Home', line: '142 Market St' });
    await request(app)
      .post('/api/addresses')
      .set('Authorization', `Bearer ${clientToken}`)
      .send({ kind: 'WORK', label: 'Work', line: '55 Kearny St' });

    const del = await request(app)
      .delete(`/api/addresses/${first.body.id}`)
      .set('Authorization', `Bearer ${clientToken}`);
    expect(del.status).toBe(200);

    const list = await request(app).get('/api/addresses').set('Authorization', `Bearer ${clientToken}`);
    expect(list.body.addresses.length).toBe(1);
    expect(list.body.addresses[0].label).toBe('Work');
    expect(list.body.addresses[0].isDefault).toBe(true);
  });

  it('deleting the only address leaves an empty list, no error', async () => {
    const created = await request(app)
      .post('/api/addresses')
      .set('Authorization', `Bearer ${clientToken}`)
      .send({ kind: 'HOME', label: 'Home', line: '142 Market St' });

    const del = await request(app)
      .delete(`/api/addresses/${created.body.id}`)
      .set('Authorization', `Bearer ${clientToken}`);
    expect(del.status).toBe(200);

    const list = await request(app).get('/api/addresses').set('Authorization', `Bearer ${clientToken}`);
    expect(list.body.addresses).toEqual([]);
  });

  it('POST /:id/default switches the default explicitly', async () => {
    const first = await request(app)
      .post('/api/addresses')
      .set('Authorization', `Bearer ${clientToken}`)
      .send({ kind: 'HOME', label: 'Home', line: '142 Market St' });
    const second = await request(app)
      .post('/api/addresses')
      .set('Authorization', `Bearer ${clientToken}`)
      .send({ kind: 'WORK', label: 'Work', line: '55 Kearny St' });

    const setDefault = await request(app)
      .post(`/api/addresses/${second.body.id}/default`)
      .set('Authorization', `Bearer ${clientToken}`);
    expect(setDefault.status).toBe(200);
    expect(setDefault.body.isDefault).toBe(true);

    const list = await request(app).get('/api/addresses').set('Authorization', `Bearer ${clientToken}`);
    expect(list.body.addresses.find((a: any) => a.id === first.body.id).isDefault).toBe(false);
    expect(list.body.addresses.find((a: any) => a.id === second.body.id).isDefault).toBe(true);
  });
});
