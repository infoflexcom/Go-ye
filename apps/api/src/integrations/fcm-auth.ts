import { createPrivateKey, createSign } from 'crypto';

/**
 * OAuth2 access token for Firebase Cloud Messaging, minted from a service account.
 *
 * FCM's HTTP v1 API takes a short-lived Bearer token, not the service account
 * key itself. This signs the service-account JWT (RS256, node:crypto; no Google
 * client library) and exchanges it at Google's token endpoint. The token is
 * cached until shortly before it expires. Nothing is minted unless the
 * credentials are present: the caller decides when to use this.
 */
const TOKEN_URL = 'https://oauth2.googleapis.com/token';
const SCOPE = 'https://www.googleapis.com/auth/firebase.messaging';

export interface ServiceAccount {
  clientEmail: string;
  /** PEM. Literal "\n" sequences (as stored in an environment variable) are accepted. */
  privateKey: string;
}

export function buildServiceAccountAssertion(
  account: ServiceAccount,
  nowSeconds: number,
): string {
  const b64 = (o: object) =>
    Buffer.from(JSON.stringify(o)).toString('base64url');
  const header = b64({ alg: 'RS256', typ: 'JWT' });
  const claims = b64({
    iss: account.clientEmail,
    scope: SCOPE,
    aud: TOKEN_URL,
    iat: nowSeconds,
    exp: nowSeconds + 3600,
  });
  const signer = createSign('RSA-SHA256');
  signer.update(`${header}.${claims}`);
  const key = createPrivateKey(account.privateKey.replace(/\\n/g, '\n'));
  return `${header}.${claims}.${signer.sign(key).toString('base64url')}`;
}

type FetchLike = (
  url: string,
  init: { method: string; headers: Record<string, string>; body: string },
) => Promise<{ ok: boolean; status: number; json(): Promise<unknown> }>;

/** A token provider for FcmPushChannel. Caches the token and mints a new one near expiry. */
export function serviceAccountTokenProvider(
  account: ServiceAccount,
  fetchImpl: FetchLike = (url, init) =>
    fetch(url, init) as unknown as ReturnType<FetchLike>,
  now: () => number = () => Date.now(),
): () => Promise<string> {
  let cached: { value: string; expiresAt: number } | null = null;
  return async () => {
    if (cached && cached.expiresAt > now()) return cached.value;
    const assertion = buildServiceAccountAssertion(
      account,
      Math.floor(now() / 1000),
    );
    const res = await fetchImpl(TOKEN_URL, {
      method: 'POST',
      headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
      body: new URLSearchParams({
        grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
        assertion,
      }).toString(),
    });
    if (!res.ok) throw new Error(`FCM token exchange failed: ${res.status}`);
    const body = (await res.json()) as {
      access_token: string;
      expires_in: number;
    };
    cached = {
      value: body.access_token,
      expiresAt: now() + (body.expires_in - 60) * 1000,
    };
    return body.access_token;
  };
}
