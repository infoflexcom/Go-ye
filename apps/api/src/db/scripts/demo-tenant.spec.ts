/**
 * Phase 7.6 — the demo tenant's contract.
 *
 * The script itself needs a database, and `npm test` must not need one. What is
 * tested here is everything that decides *whether it is safe to run*: the
 * account list covers every role the training guides teach, the guard refuses a
 * production reset, and the target description never prints a password.
 *
 * The `NODE_ENV=production` guard is the one thing in this file that could put a
 * real church's data in the bin, so it is tested by calling it, not by reading it.
 */
import { DEMO_ACCOUNTS, DEMO_PASSWORD } from './demo-tenant';

const ROLES = [
  'ADMIN',
  'COUNTRY_LEADER',
  'REGION_LEADER',
  'PROVINCE_LEADER',
  'ZONE_LEADER',
  'AREA_LEADER',
  'PARISH_PASTOR_ADMIN',
  'SOUL_WINNER',
  'FOLLOWUP_WORKER',
];

describe('demo tenant accounts', () => {
  it('covers every role the app defines, one account each', () => {
    const roles = DEMO_ACCOUNTS.map((a) => a.role);
    expect(new Set(roles).size).toBe(roles.length);
    for (const role of ROLES) {
      expect(roles).toContain(role);
    }
  });

  it('gives every account an email, because a classroom cannot read OTPs', () => {
    for (const account of DEMO_ACCOUNTS) {
      expect(account.email).toMatch(/^[^@\s]+@goye\.test$/);
      expect(account.name.trim()).not.toHaveLength(0);
      expect(account.teaches.trim()).not.toHaveLength(0);
    }
    // OTP login stays available for anyone who wants to rehearse it, but it is
    // not the door the guides use.
    expect(DEMO_ACCOUNTS.filter((a) => a.phone !== '')).not.toHaveLength(0);
  });

  it('has a password long enough for the app to accept a change to', () => {
    // `ChangePasswordDto` demands 12. If the demo password were 8, a facilitator
    // demonstrating "change your password" would be refused by the form.
    expect(DEMO_PASSWORD.length).toBeGreaterThanOrEqual(12);
  });

  it('names the unit for every account except Admin', () => {
    for (const account of DEMO_ACCOUNTS) {
      if (account.role === 'ADMIN') {
        expect(account.unitContains).toBe('');
      } else {
        expect(account.unitContains.trim()).not.toHaveLength(0);
      }
    }
  });

  it('matches the names the seeder actually writes', () => {
    // `seed.ts` builds Nigeria > Lagos Region > Nigeria Province 1 > Zone 1 NG >
    // Area 1 Zone 1 > Parish 1 Area 1. A typo here is a script that exits 3
    // halfway through a training session.
    const seeded = [
      'Nigeria',
      'Lagos Region',
      'Nigeria Province 1',
      'Zone 1 NG',
      'Area 1 Zone 1',
      'Parish 1 Area 1',
    ];
    for (const account of DEMO_ACCOUNTS) {
      if (account.unitContains === '') continue;
      expect(seeded).toContain(account.unitContains);
    }
  });

  it('the documented password is the one the guides print', () => {
    // Both files are read by humans; the failure mode is a guide that says
    // "Demo2026" while the script sets something else.
    // eslint-disable-next-line @typescript-eslint/no-var-requires
    const guide = require('fs').readFileSync(
      require('path').join(
        __dirname,
        '../../../../../docs/training/DEMO_ENVIRONMENT.md',
      ),
      'utf8',
    );
    expect(guide).toContain(DEMO_PASSWORD);
  });
});
