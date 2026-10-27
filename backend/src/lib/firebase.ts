import * as admin from 'firebase-admin';

if (!admin.apps.length) {
  const serviceAccount = process.env.FIREBASE_SERVICE_ACCOUNT_KEY;
  const projectId = process.env.FIREBASE_PROJECT_ID || 'servlocal-85256';
  if (serviceAccount) {
    try {
      admin.initializeApp({
        credential: admin.credential.cert(JSON.parse(serviceAccount)),
        projectId,
      });
    } catch (_) {
      admin.initializeApp({ projectId });
    }
  } else {
    admin.initializeApp({ projectId });
  }
}

export interface VerifiedFirebaseToken {
  uid: string;
  phone_number?: string;
  email?: string;
  email_verified?: boolean;
  name?: string;
  picture?: string;
  sign_in_provider?: string;
}

// Sends one push to many devices; returns the tokens FCM says are dead so the caller can drop them.
// Needs FIREBASE_SERVICE_ACCOUNT_KEY.
export async function sendPush(
  tokens: string[],
  title: string,
  body: string,
  data: Record<string, string> = {}
): Promise<string[]> {
  const res = await admin.messaging().sendEachForMulticast({ tokens, notification: { title, body }, data });
  const dead: string[] = [];
  res.responses.forEach((r, i) => {
    const code = r.error?.code;
    if (code === 'messaging/registration-token-not-registered' || code === 'messaging/invalid-registration-token') {
      dead.push(tokens[i]);
    }
  });
  return dead;
}

// Needs FIREBASE_SERVICE_ACCOUNT_KEY; without it the Admin SDK can only verify tokens.
export async function deleteFirebaseUser(uid: string): Promise<void> {
  await admin.auth().deleteUser(uid);
}

export async function verifyFirebaseIdToken(idToken: string): Promise<VerifiedFirebaseToken> {
  const decoded = await admin.auth().verifyIdToken(idToken);
  return {
    uid: decoded.uid,
    phone_number: decoded.phone_number,
    email: decoded.email,
    email_verified: decoded.email_verified,
    name: decoded.name,
    picture: decoded.picture,
    sign_in_provider: decoded.firebase?.sign_in_provider,
  };
}
