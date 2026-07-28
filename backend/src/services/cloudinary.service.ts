import { v2 as cloudinary } from 'cloudinary';
import { env } from '../config/env';

export async function uploadBuffer(buffer: Buffer, folder: string): Promise<string> {
  const cloudName = process.env.CLOUDINARY_CLOUD_NAME || env.cloudinaryCloudName;
  const apiKey = process.env.CLOUDINARY_API_KEY || env.cloudinaryApiKey;
  const apiSecret = process.env.CLOUDINARY_API_SECRET || env.cloudinaryApiSecret;

  if (!cloudName || !apiKey || !apiSecret) {
    console.warn('[Cloudinary] Missing credentials in .env, using base64 fallback');
    return `data:image/jpeg;base64,${buffer.toString('base64')}`;
  }

  cloudinary.config({
    cloud_name: cloudName,
    api_key: apiKey,
    api_secret: apiSecret,
  });

  return new Promise((resolve, reject) => {
    const stream = cloudinary.uploader.upload_stream({ folder }, (error, result) => {
      if (error || !result) {
        console.error('[Cloudinary Error]:', error);
        resolve(`data:image/jpeg;base64,${buffer.toString('base64')}`);
        return;
      }
      console.log('[Cloudinary Upload Success]:', result.secure_url);
      resolve(result.secure_url);
    });
    stream.end(buffer);
  });
}
