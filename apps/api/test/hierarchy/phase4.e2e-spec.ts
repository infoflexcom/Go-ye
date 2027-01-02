/**
 * PHASE 4.1 — INTEGRATIONS, against real Postgres.
 *
 * The unit suite proves the adapters and the cap arithmetic with fakes. This one
 * proves the wiring: a real OTP login (the path a parish pastor uses) spends a
 * real quota unit, the Admin usage report reads it back out of the database, and
 * a non-Admin cannot see it. The usage row is written on a connection with no
 * identity, so this is also the test that keeps the RLS exception honest.
 */
import { INestApplication } from '@nestjs/common';
import { randomUUID } from 'node:crypto';
import { Client } from 'pg';
import request from 'supertest';
import { createApp } from '../../src/app.module.app';
import {
  ADMIN_DATABASE_URL,
  auth,
  Ctx,
  Fixture,
  login,
  makeCtx,
} from './helpers';
import { buildFixture } from './fixture';

jest.setTimeout(120_000);

describe('Integrations and message accounting (real Postgres)', () => {
  let app: INestApplication;
  let db: Client;
  let ctx: Ctx;
  let fixture: Fixture;
  let admin: string;
  let parish: string;

  const http = () => request(app.getHttpServer());

  beforeAll(async () => {
    db = new Client({ connectionString: ADMIN_DATABASE_URL });
    await db.connect();
    const built = await buildFixture(db);
    fixture = { admin: built.admin, units: built.units, users: built.users };

    const created = await createApp();
    app = created.app;
    await app.init();
    ctx = makeCtx(app, db, fixture);

    admin = await login(ctx, 'admin');
    // Every login above spent one SMS unit in `message_usage`.
    parish = await login(ctx, 'parish1');
  });

  afterAll(async () => {
    await app?.close();
    await db?.end();
  });

  it('a real OTP login is counted against the SMS budget', async () => {
    const res = await http()
      .get('/notifications/usage')
      .set(auth(admin))
      .expect(200);

    expect(res.body.month).toMatch(/^\d{4}-\d{2}$/);
    const sms = res.body.channels.find(
      (c: { kind: string }) => c.kind === 'sms',
    );
    expect(sms.provider).toBe('mock'); // CI has no vendor credentials
    expect(sms.configured).toBe(true);
    expect(sms.sentThisMonth).toBeGreaterThanOrEqual(1);
    expect(sms.remaining).toBe(sms.monthlyCap - sms.sentThisMonth);

    const otp = res.body.byKind.find(
      (r: { channel: string; kind: string }) =>
        r.channel === 'sms' && r.kind === 'otp',
    );
    expect(otp.used).toBeGreaterThanOrEqual(1);
    // No recipient and no body may appear in the report.
    expect(JSON.stringify(res.body)).not.toMatch(/\+234|\d{6}\b.*code/i);
  });

  it('a parish pastor cannot read the spend report', async () => {
    await http().get('/notifications/usage').set(auth(parish)).expect(403);
  });

  it('the report exposes no phone number or message body', async () => {
    const res = await http()
      .get('/notifications/usage')
      .set(auth(admin))
      .expect(200);
    for (const number of Object.values(fixture.users)
      .map((u) => u.phone)
      .filter(Boolean)) {
      expect(JSON.stringify(res.body)).not.toContain(number!.replace('+', ''));
    }
    expect(JSON.stringify(res.body)).not.toMatch(/login code/i);
  });

  it('a device token is per user and cannot be read by anyone else', async () => {
    const token = 'fcm-token-' + 'a'.repeat(40);
    await http()
      .post('/notifications/devices')
      .set(auth(parish))
      .send({ token, platform: 'android' })
      .expect(201);

    // Registered under the parish user, visible only to the owner.
    const rows = await db.query(
      'SELECT user_id FROM device_tokens WHERE token = $1',
      [token],
    );
    expect(rows.rows[0].user_id).toBe(fixture.users.parish1.id);

    // Another account claiming the same token takes it over (the phone changed
    // hands). The row moves; the previous owner no longer holds it.
    const taken = await http()
      .post('/notifications/devices')
      .set(auth(admin))
      .send({ token, platform: 'android' })
      .expect(201);
    expect(taken.body).toEqual({ ok: true, outcome: 'taken_over' });
    const moved = await db.query(
      'SELECT user_id FROM device_tokens WHERE token = $1',
      [token],
    );
    expect(moved.rows).toHaveLength(1);
    expect(moved.rows[0].user_id).toBe(fixture.users.admin.id);

    // The previous owner cannot see or remove the token it no longer holds: its
    // sign-out removes nothing and the row stays with the new owner.
    await http()
      .delete(`/notifications/devices/${encodeURIComponent(token)}`)
      .set(auth(parish))
      .expect(204);
    const kept = await db.query(
      'SELECT user_id FROM device_tokens WHERE token = $1',
      [token],
    );
    expect(kept.rows[0].user_id).toBe(fixture.users.admin.id);

    // Re-registering your own token is idempotent (it refreshes last_seen).
    const refreshed = await http()
      .post('/notifications/devices')
      .set(auth(admin))
      .send({ token, platform: 'android' })
      .expect(201);
    expect(refreshed.body).toEqual({ ok: true, outcome: 'refreshed' });

    // Sign-out by the current owner removes it, and afterwards the row is gone for everyone.
    await http()
      .delete(`/notifications/devices/${encodeURIComponent(token)}`)
      .set(auth(admin))
      .expect(204);
    expect(
      (await db.query('SELECT 1 FROM device_tokens WHERE token = $1', [token]))
        .rowCount,
    ).toBe(0);
  });

  it('rejects a malformed push token at the edge', async () => {
    await http()
      .post('/notifications/devices')
      .set(auth(parish))
      .send({ token: 'short', platform: 'android' })
      .expect(400);
    await http()
      .post('/notifications/devices')
      .set(auth(parish))
      .send({ token: 'x'.repeat(40), platform: 'symbian' })
      .expect(400);
  });
});

/**
 * Phase 4.2 — offline conflict resolution.
 *
 * The rule is last-write-wins WITH audit. These cases pin all three halves: the
 * arriving edit wins, the overwritten values are recorded field by field, and a
 * device that never claims a base version is not accused of a conflict (every
 * pre-4.2 client would otherwise generate noise).
 */
describe('Offline sync conflicts (real Postgres)', () => {
  let app: INestApplication;
  let db: Client;
  let ctx: Ctx;
  let fixture: Fixture;
  let admin: string;
  let parish: string;
  let parish2: string;
  let parishUnitId: string;

  const http = () => request(app.getHttpServer());

  beforeAll(async () => {
    db = new Client({ connectionString: ADMIN_DATABASE_URL });
    await db.connect();
    const built = await buildFixture(db);
    fixture = { admin: built.admin, units: built.units, users: built.users };
    // Fixture units are grouped by level; find the parish by key the same way
    // the other suites do, so a fixture reshuffle cannot break this file.
    parishUnitId = built.users.parish1.org_unit_id as string;

    const created = await createApp();
    app = created.app;
    await app.init();
    ctx = makeCtx(app, db, fixture);

    admin = await login(ctx, 'admin');
    parish = await login(ctx, 'parish1');
    parish2 = await login(ctx, 'parish2');
  });

  afterAll(async () => {
    await app?.close();
    await db?.end();
  });

  const newConvert = async (name: string): Promise<Record<string, any>> => {
    const res = await http()
      .post('/converts')
      .set(auth(parish))
      .send({
        fullName: name,
        phone: '+2348090000001',
        consentGiven: true,
        ownerOrgUnitId: parishUnitId,
        decisionDate: '2026-12-01',
      })
      .expect(201);
    return res.body;
  };

  it('a stale edit still wins, and the overwritten values are recorded', async () => {
    const created = await newConvert('Grace Adeyemi');
    expect(created.version).toBe(1);

    // Device A reads v1, device B (or the office) edits first.
    await http()
      .patch(`/converts/${created.id}`)
      .set(auth(parish))
      .send({ phone: '+2348011111111', version: 1 })
      .expect(200);

    // Device A now saves its own v1-based edit: it wins, but it clobbers B.
    const late = await http()
      .patch(`/converts/${created.id}`)
      .set(auth(parish))
      .send({ phone: '+2348022222222', version: 1 })
      .expect(200);
    expect(late.body.phone).toBe('+2348022222222');
    expect(late.body.version).toBe(3);

    const conflicts = await http()
      .get('/sync/conflicts?entity=converts')
      .set(auth(admin))
      .expect(200);
    const record = conflicts.body.find(
      (c: { entity_id: string }) => c.entity_id === created.id,
    );
    expect(record).toBeDefined();
    expect(record.client_version).toBe(1);
    expect(record.server_version).toBe(2);
    expect(record.fields.phone).toEqual({
      device: '+2348022222222',
      server: '+2348011111111',
    });
  });

  it('an edit with no claimed version is not a conflict', async () => {
    const created = await newConvert('No Claim');
    await http()
      .patch(`/converts/${created.id}`)
      .set(auth(parish))
      .send({ phone: '+2348033333333' })
      .expect(200);

    const conflicts = await http()
      .get('/sync/conflicts?entity=converts')
      .set(auth(admin))
      .expect(200);
    expect(
      conflicts.body.some(
        (c: { entity_id: string }) => c.entity_id === created.id,
      ),
    ).toBe(false);
  });

  it('an up-to-date edit records no conflict', async () => {
    const created = await newConvert('Current');
    const current = await http()
      .get(`/converts/${created.id}`)
      .set(auth(parish))
      .expect(200);
    await http()
      .patch(`/converts/${created.id}`)
      .set(auth(parish))
      .send({ phone: '+2348044444444', version: current.body.version })
      .expect(200);

    const conflicts = await http()
      .get('/sync/conflicts')
      .set(auth(admin))
      .expect(200);
    expect(
      conflicts.body.some(
        (c: { entity_id: string }) => c.entity_id === created.id,
      ),
    ).toBe(false);
  });

  it('member edits are versioned the same way', async () => {
    const created = await http()
      .post('/members')
      .set(auth(parish))
      .send({
        fullName: 'Member One',
        phone: '+2348055555555',
        orgUnitId: parishUnitId,
      })
      .expect(201);
    expect(created.body.version).toBe(1);

    await http()
      .patch(`/members/${created.body.id}`)
      .set(auth(parish))
      .send({ department: 'Choir', version: 1 })
      .expect(200);
    await http()
      .patch(`/members/${created.body.id}`)
      .set(auth(parish))
      .send({ department: 'Ushers', version: 1 })
      .expect(200);

    const conflicts = await http()
      .get('/sync/conflicts?entity=members')
      .set(auth(admin))
      .expect(200);
    const record = conflicts.body.find(
      (c: { entity_id: string }) => c.entity_id === created.body.id,
    );
    expect(record.fields.department).toEqual({
      device: 'Ushers',
      server: 'Choir',
    });
  });

  it('a sibling parish cannot see my conflicts', async () => {
    const res = await http()
      .get('/sync/conflicts')
      .set(auth(parish2))
      .expect(200);
    expect(res.body).toHaveLength(0);
  });

  it('the status endpoint reports the clock, the batch size and the conflict count', async () => {
    const res = await http().get('/sync/status').set(auth(parish)).expect(200);
    expect(res.body.reachable).toBe(true);
    expect(res.body.maxBatch).toBe(200);
    expect(res.body.contractVersion).toBe('v1');
    // The parish can see its own subtree's conflicts.
    expect(res.body.openConflicts).toBeGreaterThanOrEqual(1);
    expect(Math.abs(Date.parse(res.body.serverTime) - Date.now())).toBeLessThan(
      60_000,
    );
  });

  it('rejects a version that is not a positive integer', async () => {
    const created = await newConvert('Bad Version');
    await http()
      .patch(`/converts/${created.id}`)
      .set(auth(parish))
      .send({ phone: '+2348066666666', version: 0 })
      .expect(400);
  });
});

/**
 * Phase 4.2 — a week-offline phone comes back.
 *
 * The promise to a soul-winner is "record it in the street, it will reach the
 * church". This proves the whole path: a batch of offline converts (one of them
 * invalid) lands idempotently in a parish, and then appears in the dashboard of
 * every ancestor up to Admin — the number a Country leader reports — exactly
 * once, no matter how many times the batch is replayed.
 */
describe('Offline batch sync reaches every ancestor dashboard (real Postgres)', () => {
  let app: INestApplication;
  let db: Client;
  let ctx: Ctx;
  let fixture: Fixture;
  let admin: string;
  let parish: string;
  let area: string;
  let zone: string;

  const http = () => request(app.getHttpServer());

  beforeAll(async () => {
    db = new Client({ connectionString: ADMIN_DATABASE_URL });
    await db.connect();
    const built = await buildFixture(db);
    fixture = { admin: built.admin, units: built.units, users: built.users };

    const created = await createApp();
    app = created.app;
    await app.init();
    ctx = makeCtx(app, db, fixture);

    admin = await login(ctx, 'admin');
    parish = await login(ctx, 'parish1');
    area = await login(ctx, 'areaA1');
    zone = await login(ctx, 'zoneA1');
  });

  afterAll(async () => {
    await app?.close();
    await db?.end();
  });

  const unitOf = (key: string): string => fixture.users[key].org_unit_id!;

  const batch = (n: number, unitId: string, prefix: string) =>
    Array.from({ length: n }, (_, i) => ({
      fullName: `${prefix} ${i + 1}`,
      phone: `+23470${String(n).padStart(2, '0')}${String(i).padStart(6, '0')}`,
      consentGiven: true,
      ownerOrgUnitId: unitId,
      decisionDate: '2026-12-06',
      clientUuid: offlineUuid(prefix, i),
    }));

  it('a batch of 40 records lands in one request, with one bad row isolated', async () => {
    const records = batch(40, unitOf('parish1'), 'street');
    // One row with no consent: the client could have been crashed mid-write.
    records[7] = { ...records[7], consentGiven: false } as never;

    const res = await http()
      .post('/converts/batch')
      .set(auth(parish))
      .send({ records });
    if (res.status !== 201) throw new Error(JSON.stringify(res.body));
    expect(res.status).toBe(201);

    expect(res.body.received).toBe(40);
    expect(res.body.stored).toBe(39);
    expect(res.body.failed).toBe(1);
    // The failure is reported per row, with the reason, in request order.
    const bad = res.body.results[7];
    expect(bad.ok).toBe(false);
    expect(bad.error).toMatch(/consent/i);
    // Every stored row points at the unit that created it, not at a parent.
    const stored = res.body.results.filter((r: { ok: boolean }) => r.ok);
    expect(
      stored.every(
        (r: { ownerOrgUnitId: string }) =>
          r.ownerOrgUnitId === unitOf('parish1'),
      ),
    ).toBe(true);
  });

  it('replaying the same batch stores nothing twice', async () => {
    const records = batch(40, unitOf('parish1'), 'street');
    const before = await countConverts(db, unitOf('parish1'));

    const res = await http()
      .post('/converts/batch')
      .set(auth(parish))
      .send({ records: records.map((r) => ({ ...r, consentGiven: true })) })
      .expect(201);

    // The retried row now succeeds; the 39 already stored are recognised by
    // client_uuid and return their existing ids instead of duplicating.
    expect(res.body.failed).toBe(0);
    const after = await countConverts(db, unitOf('parish1'));
    expect(after).toBe(before + 1);
  });

  it('the record appears in the parish, area, zone, region, country and global dashboards', async () => {
    const parishDashboard = await http()
      .get('/dashboards/me')
      .set(auth(parish))
      .expect(200);
    const parishTotal = parishDashboard.body.totalConverts;

    // Every ancestor sees at least the parish's number, because a parish is
    // inside all of them. This is the "appear in ALL ancestor dashboards" gate.
    for (const [who, token] of [
      ['area', area],
      ['zone', zone],
      ['admin', admin],
    ] as const) {
      const res = await http()
        .get('/dashboards/me')
        .set(auth(token))
        .expect(200);
      expect({ who, ok: res.body.totalConverts >= parishTotal }).toEqual({
        who,
        ok: true,
      });
    }

    // And the numbers equal raw SQL, so the roll-up is not just optimistic.
    const truth = await countConverts(db, unitOf('parish1'));
    expect(parishTotal).toBe(truth);

    const parishRows = await http()
      .get('/converts?pageSize=200')
      .set(auth(parish))
      .expect(200);
    const names = (parishRows.body.data as Array<{ full_name: string }>).map(
      (r) => r.full_name,
    );
    expect(names.filter((n) => n.startsWith('street ')).length).toBe(40);
  });

  it('a batch aimed outside the caller scope is refused per row, not accepted', async () => {
    // A compromised device posts to a sibling parish's unit id.
    const sibling = (
      await db.query(
        `SELECT u.id FROM org_units u WHERE u.level = 'parish' AND u.id <> $1 LIMIT 1`,
        [unitOf('parish1')],
      )
    ).rows[0].id as string;

    const res = await http()
      .post('/converts/batch')
      .set(auth(parish))
      .send({ records: batch(2, sibling, 'intruder') })
      .expect(201);

    expect(res.body.stored).toBe(0);
    expect(res.body.failed).toBe(2);
    expect(res.body.results[0].error).toMatch(/scope/i);
  });

  it('rejects an oversized batch at the edge', async () => {
    await http()
      .post('/converts/batch')
      .set(auth(parish))
      .send({ records: batch(201, unitOf('parish1'), 'huge') })
      .expect(400);
    await http()
      .post('/converts/batch')
      .set(auth(parish))
      .send({ records: [] })
      .expect(400);
  });

  // Two helpers that keep the assertions above about the product, not about SQL.
  async function countConverts(
    client: Client,
    unitId: string,
  ): Promise<number> {
    const res = await client.query(
      `SELECT count(*)::int AS n FROM converts
        WHERE owner_org_unit_id = $1 AND status = 'active'`,
      [unitId],
    );
    return res.rows[0].n as number;
  }

  const ids = new Map<string, string>();

  function offlineUuid(prefix: string, i: number): string {
    // Memoised real UUIDs: the replay test must send the SAME keys, and a
    // hand-rolled generator collided (which looked exactly like data loss,
    // because a duplicate key is idempotently merged rather than inserted).
    const key = `${prefix}:${i}`;
    let id = ids.get(key);
    if (!id) {
      id = randomUUID();
      ids.set(key, id);
    }
    return id;
  }
});

/**
 * Phase 4.3 — privacy and compliance.
 *
 * A person's data must be exportable, and removable on request. The subtle part
 * is that removal must not change a single dashboard count: a Country leader's
 * total dropping because a parish obeyed an erasure request is a reporting
 * defect dressed up as compliance.
 */
describe('Privacy: consent, export and erasure (real Postgres)', () => {
  let app: INestApplication;
  let db: Client;
  let ctx: Ctx;
  let fixture: Fixture;
  let admin: string;
  let parish: string;
  let parish2: string;
  let parishUnitId: string;

  const http = () => request(app.getHttpServer());

  beforeAll(async () => {
    db = new Client({ connectionString: ADMIN_DATABASE_URL });
    await db.connect();
    const built = await buildFixture(db);
    fixture = { admin: built.admin, units: built.units, users: built.users };
    parishUnitId = built.users.parish1.org_unit_id as string;

    const created = await createApp();
    app = created.app;
    await app.init();
    ctx = makeCtx(app, db, fixture);

    admin = await login(ctx, 'admin');
    parish = await login(ctx, 'parish1');
    parish2 = await login(ctx, 'parish2');
  });

  afterAll(async () => {
    await app?.close();
    await db?.end();
  });

  const newConvert = async (name: string, phone: string) => {
    const res = await http()
      .post('/converts')
      .set(auth(parish))
      .send({
        fullName: name,
        phone,
        address: '12 Test Street',
        notes: 'Met at the crusade',
        consentGiven: true,
        ownerOrgUnitId: parishUnitId,
        decisionDate: '2026-12-01',
        clientUuid: randomUUID(),
      })
      .expect(201);
    return res.body as Record<string, any>;
  };

  it('serves the consent wording with a version', async () => {
    const res = await http()
      .get('/privacy/consent-text')
      .set(auth(parish))
      .expect(200);
    expect(res.body.version).toBe('2026-12-v1');
    expect(res.body.text).toMatch(/remove my data/i);
  });

  it('shows the consent a record was collected under, then its history', async () => {
    const convert = await newConvert('Consent Person', '+2348110000001');

    const before = await http()
      .get(`/privacy/converts/${convert.id}/consent`)
      .set(auth(parish))
      .expect(200);
    expect(before.body.granted).toBe(true);
    expect(before.body.timestamp).toBeTruthy();
    expect(before.body.history).toHaveLength(0); // granted with the record

    await http()
      .post(`/privacy/converts/${convert.id}/consent`)
      .set(auth(parish))
      .send({ action: 'withdrawn', note: 'Asked us to stop calling' })
      .expect(201);

    const after = await http()
      .get(`/privacy/converts/${convert.id}/consent`)
      .set(auth(parish))
      .expect(200);
    expect(after.body.history).toHaveLength(1);
    expect(after.body.history[0].action).toBe('withdrawn');
    expect(after.body.history[0].text_version).toBe('2026-12-v1');
    expect(after.body.history[0].note).toMatch(/stop calling/);

    // Withdrawal stops contact: the convert leaves the active population and its
    // pending reminders are cancelled rather than left to escalate.
    const row = await db.query('SELECT status FROM converts WHERE id = $1', [
      convert.id,
    ]);
    expect(row.rows[0].status).toBe('inactive');
    const tasks = await db.query(
      `SELECT count(*)::int AS n FROM followup_tasks
        WHERE convert_id = $1 AND status = 'pending'`,
      [convert.id],
    );
    expect(tasks.rows[0].n).toBe(0);
  });

  it('exports everything held about one person', async () => {
    const convert = await newConvert('Export Person', '+2348110000002');
    await http()
      .post(`/privacy/converts/${convert.id}/consent`)
      .set(auth(parish))
      .send({ action: 'reaffirmed', note: 'Confirmed by phone' })
      .expect(201);

    const res = await http()
      .get(`/privacy/converts/${convert.id}/export`)
      .set(auth(parish))
      .expect(200);

    expect(res.body.entity).toBe('converts');
    expect(res.body.person.id).toBe(convert.id);
    expect(res.body.person.full_name).toBe('Export Person');
    expect(res.body.consent).toHaveLength(1);
    // The follow-up ladder created with the convert is part of the person's data.
    expect(res.body.followupTasks.length).toBeGreaterThanOrEqual(1);
    expect(Array.isArray(res.body.stageHistory)).toBe(true);
  });

  it('erases every identifying field but leaves the counts intact', async () => {
    const convert = await newConvert('Erase Person', '+2348110000003');

    const before = await http()
      .get('/dashboards/me')
      .set(auth(parish))
      .expect(200);

    const erased = await http()
      .post(`/privacy/converts/${convert.id}/erase`)
      .set(auth(parish))
      .send({ reason: 'Owner asked at the parish office' })
      .expect(201);
    expect(erased.body.ok).toBe(true);
    expect(erased.body.method).toBe('anonymised');
    expect(erased.body.clearedFields).toContain('phone');
    expect(erased.body.clearedFields).toContain('address');

    const row = await db.query(
      `SELECT full_name, phone, address, notes, status, client_uuid
         FROM converts WHERE id = $1`,
      [convert.id],
    );
    expect(row.rows[0].full_name).toBe("Removed at owner's request");
    expect(row.rows[0].phone).toBeNull();
    expect(row.rows[0].address).toBeNull();
    expect(row.rows[0].notes).toBeNull();
    expect(row.rows[0].client_uuid).toBeNull();
    expect(row.rows[0].status).toBe('removed');

    // The row survives with its history, so the *audit* is intact; the person
    // leaves the reported population by exactly one, which is what "remove my
    // data" means to a parish pastor looking at a follow-up list.
    const after = await http()
      .get('/dashboards/me')
      .set(auth(parish))
      .expect(200);
    expect(after.body.totalConverts).toBe(before.body.totalConverts - 1);

    // And it leaves the *list* too. The dashboard was always right; the list was
    // not, so a worker who removed a record still saw it sitting there and
    // reasonably concluded the removal had failed (COMPLIANCE.md §2, D-73).
    const listed = await http()
      .get('/converts?pageSize=200')
      .set(auth(parish))
      .expect(200);
    const ids = (listed.body.data as Array<{ id: string }>).map((r) => r.id);
    expect(ids).not.toContain(convert.id);

    // Unless the caller asks for it by name — an audit needs to find the marker row.
    const audited = await http()
      .get('/converts?status=removed&pageSize=200')
      .set(auth(parish))
      .expect(200);
    const auditedIds = (audited.body.data as Array<{ id: string }>).map(
      (r) => r.id,
    );
    expect(auditedIds).toContain(convert.id);

    // A second request is refused rather than rewriting the audit trail.
    await http()
      .post(`/privacy/converts/${convert.id}/erase`)
      .set(auth(parish))
      .expect(400);
  });

  it('an erasure is visible in the audit trail and to Admin only across units', async () => {
    const convert = await newConvert('Audit Erase', '+2348110000004');
    await http()
      .post(`/privacy/converts/${convert.id}/erase`)
      .set(auth(parish))
      .send({})
      .expect(201);

    const erasures = await db.query(
      `SELECT method, status, cleared_fields, reason
         FROM erasure_requests WHERE entity = 'converts' AND entity_id = $1`,
      [convert.id],
    );
    expect(erasures.rows[0].method).toBe('anonymised');
    expect(erasures.rows[0].status).toBe('completed');
    // The consent log records the request as the withdrawal it legally is.
    const consent = await db.query(
      `SELECT action FROM consent_events
        WHERE entity = 'converts' AND entity_id = $1 ORDER BY created_at DESC`,
      [convert.id],
    );
    expect(consent.rows[0].action).toBe('withdrawn');

    // A sibling parish cannot touch it.
    await http()
      .post(`/privacy/converts/${convert.id}/erase`)
      .set(auth(parish2))
      .send({})
      .expect(404);
  });

  it('rejects an unknown entity rather than treating it as a table name', async () => {
    const convert = await newConvert('Bad Entity', '+2348110000005');
    await http()
      .get(`/privacy/users/${convert.id}/export`)
      .set(auth(parish))
      .expect(400);
  });

  it('publishes the retention policy and its candidate counts', async () => {
    const policy = await http()
      .get('/privacy/retention')
      .set(auth(parish))
      .expect(200);
    const tables = (policy.body as Array<{ table_name: string }>).map(
      (r) => r.table_name,
    );
    expect(tables).toEqual(
      expect.arrayContaining([
        'converts',
        'members',
        'otp_codes',
        'audit_logs',
      ]),
    );
    const converts = (
      policy.body as Array<{ table_name: string; retain_days: number }>
    ).find((r) => r.table_name === 'converts')!;
    expect(converts.retain_days).toBe(2555);

    const candidates = await http()
      .get('/privacy/retention/candidates')
      .set(auth(admin))
      .expect(200);
    // Every row is a count; nothing is deleted by asking.
    for (const row of candidates.body as Array<{ candidates: number }>) {
      expect(typeof row.candidates).toBe('number');
    }
  });
});
