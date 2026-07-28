import nodemailer from 'nodemailer';
import { env } from '../config/env';

export async function sendPasswordResetEmail(toEmail: string, code: string): Promise<boolean> {
  const smtpUser = process.env.SMTP_USER || env.smtpUser;
  const smtpPass = process.env.SMTP_PASS || env.smtpPass;

  if (!smtpUser || !smtpPass) {
    console.log(`[dev] Password reset code for ${toEmail}: ${code}`);
    return false;
  }

  const transporter = nodemailer.createTransport({
    host: process.env.SMTP_HOST || env.smtpHost,
    port: Number(process.env.SMTP_PORT || env.smtpPort),
    secure: Number(process.env.SMTP_PORT || env.smtpPort) === 465,
    auth: {
      user: smtpUser,
      pass: smtpPass,
    },
  });

  // Ensure From header matches authenticated Gmail user to bypass Gmail anti-spoof spam filters
  const fromHeader = `ServLocal Support <${smtpUser}>`;

  const textBody = `Your ServLocal account verification code is: ${code}\n\nEnter this 6-digit code in the app to reset your password. This code expires in 5 minutes.\n\nIf you did not request this, please ignore this email.`;

  const htmlBody = `
    <div style="font-family: 'Segoe UI', -apple-system, BlinkMacSystemFont, Roboto, sans-serif; max-width: 520px; margin: 0 auto; padding: 28px 24px; background-color: #ffffff; border-radius: 16px; border: 1px solid #e5e7eb;">
      <div style="text-align: center; margin-bottom: 24px;">
        <h1 style="color: #008080; margin: 0; font-size: 26px; font-weight: 800; letter-spacing: -0.5px;">ServLocal</h1>
        <p style="color: #6b7280; margin-top: 4px; font-size: 13.5px;">Local Services Marketplace</p>
      </div>
      
      <div style="padding: 20px; background-color: #f4fafa; border-radius: 12px; border-left: 4px solid #008080; margin-bottom: 24px;">
        <h2 style="color: #111827; font-size: 17px; margin: 0 0 6px 0;">Reset Your Account Password</h2>
        <p style="color: #374151; font-size: 13.5px; line-height: 1.5; margin: 0;">Use the 6-digit verification code below to reset your ServLocal password:</p>
      </div>

      <div style="text-align: center; margin: 26px 0;">
        <div style="display: inline-block; padding: 16px 36px; background-color: #008080; color: #ffffff; font-size: 32px; font-weight: 800; letter-spacing: 8px; border-radius: 14px; box-shadow: 0 4px 14px rgba(0, 128, 128, 0.25);">
          ${code}
        </div>
      </div>

      <p style="color: #6b7280; font-size: 13px; text-align: center; margin-bottom: 24px;">
        This verification code is valid for <strong>5 minutes</strong>.
      </p>

      <hr style="border: none; border-top: 1px solid #e5e7eb; margin: 24px 0;" />
      
      <p style="color: #9ca3af; font-size: 12px; text-align: center; margin: 0;">
        © 2026 ServLocal Marketplace. All rights reserved.
      </p>
    </div>
  `;

  try {
    const info = await transporter.sendMail({
      from: fromHeader,
      to: toEmail,
      subject: `Your ServLocal verification code: ${code}`,
      text: textBody,
      html: htmlBody,
    });
    console.log(`[email] Sent password reset code email to ${toEmail}. Message ID: ${info.messageId}`);
    return true;
  } catch (err) {
    console.error(`[email-error] Failed to send email to ${toEmail}:`, err);
    return false;
  }
}
