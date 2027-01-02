import { generateKeyPairSync, createVerify } from 'crypto';
import {
  buildServiceAccountAssertion,
  serviceAccountTokenProvider,
} from '../integrations/fcm-auth';

const { privateKey, publicKey } = generateKeyPairSync('rsa', {
  modulusLength: 2048,
  privateKeyEncoding: { type: 'pkcs8', format: 'pem' },
  publicKeyEncoding: { type: 'spki', format: 'pem' },
});
const account = { clientEmail: 'svc@goye.test', privateKey };

describe('FCM service-account auth', () => {
  it('signs an RS256 assertion that verifies and carries the FCM scope', () => {
    const jwt = buildServiceAccountAssertion(account, 1_700_000_000);
    const [h, c, sig] = jwt.split('.');
    const verifier = createVerify('RSA-SHA256');
    verifier.update(`${h}.${c}`);
    expect(verifier.verify(publicKey, Buffer.from(sig, 'base64url'))).toBe(
      true,
    );
    const claims = JSON.parse(Buffer.from(c, 'base64url').toString());
    expect(claims).toMatchObject({
      iss: 'svc@goye.test',
      aud: 'https://oauth2.googleapis.com/token',
      scope: 'https://www.googleapis.com/auth/firebase.messaging',
      iat: 1_700_000_000,
      exp: 1_700_003_600,
    });
  });

  it('accepts a key whose newlines were stored as literal \\n', () => {
    const escaped = {
      ...account,
      privateKey: privateKey.replace(/\n/g, '\\n'),
    };
    expect(() => buildServiceAccountAssertion(escaped, 1)).not.toThrow();
  });

  it('exchanges the assertion once and reuses the cached token until near expiry', async () => {
    let now = 1_700_000_000_000;
    const calls: string[] = [];
    const fetchImpl = async (url: string, init: { body: string }) => {
      calls.push(url + ' ' + init.body);
      return {
        ok: true,
        status: 200,
        json: async () => ({
          access_token: 'tok-' + calls.length,
          expires_in: 3600,
        }),
      };
    };
    const provider = serviceAccountTokenProvider(account, fetchImpl, () => now);
    expect(await provider()).toBe('tok-1');
    expect(await provider()).toBe('tok-1');
    expect(calls).toHaveLength(1);
    expect(calls[0]).toContain(
      'grant_type=urn%3Aietf%3Aparams%3Aoauth%3Agrant-type%3Ajwt-bearer',
    );
    now += 3600 * 1000; // past expiry minus the 60 s margin
    expect(await provider()).toBe('tok-2');
  });

  it('reports a failed exchange without leaking the assertion', async () => {
    const provider = serviceAccountTokenProvider(account, async () => ({
      ok: false,
      status: 401,
      json: async () => ({}),
    }));
    await expect(provider()).rejects.toThrow('FCM token exchange failed: 401');
  });
});
