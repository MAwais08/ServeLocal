import { v2 as cloudinary } from 'cloudinary';
import { env } from '../config/env';

// Prefix marking a DB value as a reference to a private (authenticated) asset
// rather than a public URL: `cld-private:<public_id>.<format>`.
const PRIVATE_PREFIX = 'cld-private:';

function configureCloudinary(): boolean {
  const cloudName = process.env.CLOUDINARY_CLOUD_NAME || env.cloudinaryCloudName;
  const apiKey = process.env.CLOUDINARY_API_KEY || env.cloudinaryApiKey;
  const apiSecret = process.env.CLOUDINARY_API_SECRET || env.cloudinaryApiSecret;

  if (!cloudName || !apiKey || !apiSecret) {
    return false;
  }

  cloudinary.config({
    cloud_name: cloudName,
    api_key: apiKey,
    api_secret: apiSecret,
  });
  return true;
}

// Local-dev fallback only: production must never store a base64 blob in place of a file.
function devFallback(buffer: Buffer, reason: unknown): string {
  if (env.nodeEnv === 'production') {
    throw reason instanceof Error ? reason : new Error(String(reason));
  }
  console.warn('[Cloudinary] Upload unavailable, using base64 fallback:', reason);
  return `data:image/jpeg;base64,${buffer.toString('base64')}`;
}

export async function uploadBuffer(buffer: Buffer, folder: string): Promise<string> {
  if (!configureCloudinary()) {
    return devFallback(buffer, new Error('Cloudinary credentials are not configured'));
  }

  return new Promise((resolve, reject) => {
    const stream = cloudinary.uploader.upload_stream({ folder }, (error, result) => {
      if (error || !result) {
        console.error('[Cloudinary Error]:', error);
        try {
          resolve(devFallback(buffer, error ?? new Error('Cloudinary returned no result')));
        } catch (fallbackError) {
          reject(fallbackError);
        }
        return;
      }
      console.log('[Cloudinary Upload Success]:', result.secure_url);
      resolve(result.secure_url);
    });
    stream.end(buffer);
  });
}

// Verification documents (government ID, insurance) are uploaded as
// `authenticated` assets: no public URL exists, so the returned value is a
// reference for the DB, and only admins get short-lived links via signedDocumentUrl.
export async function uploadPrivateBuffer(buffer: Buffer, folder: string): Promise<string> {
  if (!configureCloudinary()) {
    return devFallback(buffer, new Error('Cloudinary credentials are not configured'));
  }

  return new Promise((resolve, reject) => {
    const stream = cloudinary.uploader.upload_stream({ folder, type: 'authenticated' }, (error, result) => {
      if (error || !result) {
        console.error('[Cloudinary Error]:', error);
        try {
          resolve(devFallback(buffer, error ?? new Error('Cloudinary returned no result')));
        } catch (fallbackError) {
          reject(fallbackError);
        }
        return;
      }
      resolve(`${PRIVATE_PREFIX}${result.public_id}.${result.format}`);
    });
    stream.end(buffer);
  });
}

// Permanently removes a private document (account deletion). Non-private values are ignored.
export async function deletePrivateDocument(ref: string | null): Promise<void> {
  if (!ref || !ref.startsWith(PRIVATE_PREFIX) || !configureCloudinary()) return;
  const path = ref.slice(PRIVATE_PREFIX.length);
  await cloudinary.uploader.destroy(path.slice(0, path.lastIndexOf('.')), { type: 'authenticated', invalidate: true });
}

// Turns a stored document reference into a link that expires after ttlSeconds.
// Values without the private prefix (legacy public URLs, dev base64) pass through.
export function signedDocumentUrl(ref: string | null, ttlSeconds = 600): string | null {
  if (!ref || !ref.startsWith(PRIVATE_PREFIX)) return ref;
  if (!configureCloudinary()) return null;

  const path = ref.slice(PRIVATE_PREFIX.length);
  const dot = path.lastIndexOf('.');
  return cloudinary.utils.private_download_url(path.slice(0, dot), path.slice(dot + 1), {
    type: 'authenticated',
    expires_at: Math.floor(Date.now() / 1000) + ttlSeconds,
  });
}
