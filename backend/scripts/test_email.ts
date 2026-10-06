import * as process from 'node:process';
import dotenv from 'dotenv';
dotenv.config();

import { sendPasswordResetEmail } from '../src/services/email.service';

async function run() {
  console.log('Testing SMTP Email send to awaishaneeef@gmail.com...');
  console.log('SMTP_USER:', process.env.SMTP_USER);
  const success = await sendPasswordResetEmail('awaishaneeef@gmail.com', '849201');
  console.log('Email send result:', success);
}

run();
