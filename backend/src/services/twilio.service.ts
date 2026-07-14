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
