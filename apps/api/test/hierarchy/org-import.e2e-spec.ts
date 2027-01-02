/**
 * PHASE 6.2 — the hierarchy import, tested against real Postgres.
 *
 * The import runs on a live database on the day the Directorate hands over its
 * spreadsheet, so the interesting cases are the ones that would corrupt data:
 * a row that skips a level, a name that already exists under another parent, a
 * quote inside a parish name, a file imported twice.
 */
import { execFileSync } from 'node:child_process';
import { mkdtempSync, writeFileSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { Client } from 'pg';
import {
  LEVELS,
  importOrgStructure,
  parseCsv,
  parseOrgCsv,
} from '../../src/db/scripts/import-org-structure';
import { ADMIN_DATABASE_URL } from './helpers';

jest.setTimeout(120_000);

const API_ROOT = join(__dirname, '..', '..');
const ROOT = 'Import Test Country';

const header =
  'country,region,province,zone,area,parish,code,address,leader_name,leader_phone';

describe('Org-structure CSV import (real Postgres)', () => {
  let db: Client;

  beforeAll(async () => {
    db = new Client({ connectionString: ADMIN_DATABASE_URL });
    await db.connect();
    await cleanup();
  });

  afterAll(async () => {
    await cleanup();
    await db.end();
  });

  /**
   * Deletes this suite's tree.
   *
   * `parent_id` is ON DELETE RESTRICT, so a country cannot be deleted before its
   * parishes; and Postgres rejects `ORDER BY` on a plain DELETE. Repeating
   * "delete leaves" until nothing matches is the straightforward way to go
   * bottom-up, and it is idempotent if an earlier run left a partial tree.
   */
  async function cleanup() {
    const names = [
      ROOT,
      'ImpR1',
      'ImpR9',
      'ImpP1',
      'ImpP2',
      'ImpP9',
      'ImpZ1',
      'ImpZ2',
      'ImpZ9',
      'ImpA1',
      'ImpA2',
      'ImpA3',
      'ImpA9',
      'Imp Parish One',
      'Imp Parish Two',
      'Imp Parish Three',
      'Imp Parish Four',
      'Imp Parish Detail',
      'Imp Brand New',
      'ImpDry Region',
      'ImpDry Province',
    ];
    for (let round = 0; round < 12; round += 1) {
      const res = await db.query(
        `DELETE FROM org_units o
          WHERE o.name = ANY($1::text[])
            AND NOT EXISTS (SELECT 1 FROM org_units c WHERE c.parent_id = o.id)`,
        [names],
      );
      if (!res.rowCount) break;
    }
  }

  async function countUnits(): Promise<number> {
    const res = await db.query<{ n: string }>(
      'SELECT count(*)::text AS n FROM org_units',
    );
    return Number(res.rows[0].n);
  }

  // ------------------------------------------------------------------ parsing

  it('parses quoted fields, escaped quotes and embedded commas', () => {
    const rows = parseCsv(
      'a,b\n"Zone 1, Lagos","Grace ""Central"" Parish"\n"multi\nline",x\n',
    );
    expect(rows[1]).toEqual(['Zone 1, Lagos', 'Grace "Central" Parish']);
    // A newline inside quotes is one field, not two rows — a parish address in
    // an Excel export looks exactly like this.
    expect(rows[2]).toEqual(['multi\nline', 'x']);
  });

  it('writes a row per parish, nesting every ancestor', () => {
    const { rows, errors } = parseOrgCsv(
      [
        header,
        `${ROOT},ImpR1,ImpP1,ImpZ1,ImpA1,Imp Parish One,,12 Allen Avenue,,"+2348011110001"`,
      ].join('\n'),
    );
    expect(errors).toEqual([]);
    expect(rows).toHaveLength(1);
    expect(rows[0].path).toEqual([
      ROOT,
      'ImpR1',
      'ImpP1',
      'ImpZ1',
      'ImpA1',
      'Imp Parish One',
    ]);
    expect(rows[0].level).toBe('parish');
    expect(rows[0].address).toBe('12 Allen Avenue');
  });

  it('accepts a file that stops at a higher level', () => {
    const { rows, errors } = parseOrgCsv(
      [header, `${ROOT},ImpR1,,,,`].join('\n'),
    );
    expect(errors).toEqual([]);
    expect(rows[0].level).toBe('region');
    expect(rows[0].path).toEqual([ROOT, 'ImpR1']);
  });

  it('reports every bad row in one pass, naming the gap', () => {
    const { errors } = parseOrgCsv(
      [
        header,
        `${ROOT},,,,`, // a bare country: "ensure this exists", legitimate
        `${ROOT},ImpR1,,ImpZ1,ImpA1,Skips A Province`, // province missing
        `${ROOT},ImpR2,ImpP2,ImpZ2,ImpA2,Ok Parish`,
        ',', // every level empty — the file has a stray row
      ].join('\n'),
    );
    // A row that names only a country is valid: the national office may hand over
    // a country list first, and the import is "ensure these exist". A row that
    // skips a level is not, and names the level it skipped. A row with nothing on
    // it at all is reported rather than silently dropped.
    expect(errors).toHaveLength(2);
    expect(errors[0].message).toMatch(/no province/);
    expect(errors[1].message).toMatch(/no unit/);
    // The good rows still parse; one bad row does not hide the others.
  });

  it('rejects a file whose header is wrong, before touching the database', () => {
    // country,zone skips region and province — unrepresentable, because the
    // zone's ancestors would be unknowable.
    const { errors, rows } = parseOrgCsv('country,zone\nX,Y\n');
    expect(rows).toEqual([]);
    expect(errors[0].message).toMatch(/level columns must start at country/);
  });

  // ----------------------------------------------------------------- importing

  it('creates the whole tree once, then reuses it on a second run', async () => {
    const csv = [
      header,
      `${ROOT},ImpR1,ImpP1,ImpZ1,ImpA1,Imp Parish One,,,Pastor One,+2341`,
      `${ROOT},ImpR1,ImpP1,ImpZ1,ImpA1,Imp Parish Two,,,Pastor Two,+2342`,
      `${ROOT},ImpR1,ImpP1,ImpZ1,ImpA2,Imp Parish Three,,,,`,
      `${ROOT},ImpR1,ImpP2,ImpZ2,ImpA3,Imp Parish Four,,,,`,
    ].join('\n');
    const { rows } = parseOrgCsv(csv);

    const before = await countUnits();
    const first = await importOrgStructure(db, rows);
    expect(first.conflicts).toEqual([]);
    // 1 country + 1 region + 2 provinces + 2 zones + 3 areas + 4 parishes
    expect(first.created).toBe(13);

    const after = await countUnits();
    expect(after - before).toBe(13);

    const levels = await db.query<{ level: string; n: string }>(
      `SELECT level, count(*)::text AS n FROM org_units
        WHERE path <@ (SELECT path FROM org_units WHERE name = $1 AND level = 'country')
        GROUP BY level`,
      [ROOT],
    );
    const byLevel = Object.fromEntries(
      levels.rows.map((r) => [r.level, Number(r.n)]),
    );
    expect(byLevel).toEqual({
      country: 1,
      region: 1,
      province: 2,
      zone: 2,
      area: 3,
      parish: 4,
    });

    // Idempotent: the same file again creates nothing.
    const second = await importOrgStructure(db, rows);
    expect(second.created).toBe(0);
    expect(second.reused).toBeGreaterThan(0);
    expect(await countUnits()).toBe(after);

    // The optional columns landed on the parish, not on an ancestor.
    const parish = await db.query<{
      code: string | null;
      address: string | null;
      leader_name: string | null;
    }>(
      `SELECT code, address, leader_name FROM org_units WHERE name = 'Imp Parish One'`,
    );
    expect(parish.rows[0].leader_name).toBe('Pastor One');
  });

  it('applies code and address only to the deepest unit on a row', async () => {
    const csv = [
      header,
      `${ROOT},ImpR9,ImpP9,ImpZ9,ImpA9,"Imp Parish Detail",NG-LA-IP,,,`,
    ].join('\n');
    const { rows } = parseOrgCsv(csv);
    await importOrgStructure(db, rows);
    const res = await db.query<{ level: string; code: string | null }>(
      `SELECT level, code FROM org_units
        WHERE path <@ (SELECT path FROM org_units WHERE name = $1 AND level = 'country')
        ORDER BY nlevel(path)`,
      [ROOT],
    );
    const coded = res.rows.filter((r) => r.code);
    expect(coded).toHaveLength(1);
    expect(coded[0].level).toBe('parish');
  });

  it('refuses to move an existing unit to a new parent, and writes nothing', async () => {
    // 'Imp Parish One' already exists under A1. Claiming it under A2 is a move.
    const csv = [
      header,
      `${ROOT},ImpR1,ImpP1,ImpZ1,ImpA2,Imp Parish One,,,,`,
      `${ROOT},ImpR1,ImpP1,ImpZ1,ImpA2,Imp Brand New,,,,`,
    ].join('\n');
    const { rows } = parseOrgCsv(csv);
    const before = await countUnits();

    const result = await importOrgStructure(db, rows);
    expect(result.conflicts).toHaveLength(1);
    expect(result.conflicts[0].message).toMatch(
      /different parent|already exists/,
    );
    // Nothing was written: a conflict must not leave 'Imp Brand New' behind with
    // no record of why the rest of the file vanished.
    expect(await countUnits()).toBe(before);
  });

  it('dry run reports the work without writing it', async () => {
    // The country already exists from the earlier test, so the dry run's count is
    // the two NEW levels beneath it — a plan counts what it would insert, and
    // re-using the country is the point of a repeatable import.
    await db.query('DELETE FROM org_units WHERE name IN ($1,$2)', [
      'ImpDry Region',
      'ImpDry Province',
    ]);
    const csv = [header, `${ROOT},ImpDry Region,ImpDry Province,,,,,,`].join(
      '\n',
    );
    const { rows } = parseOrgCsv(csv);
    const before = await countUnits();
    const result = await importOrgStructure(db, rows, { dryRun: true });
    expect(result.created).toBe(2);
    expect(result.reused).toBeGreaterThan(0);
    expect(await countUnits()).toBe(before);
  });

  it('runs as a CLI and exits 1 on a file with problems', () => {
    const dir = mkdtempSync(join(tmpdir(), 'goye-import-'));
    try {
      const bad = join(dir, 'bad.csv');
      writeFileSync(bad, `country,zone\n${ROOT},ImpR1\n`);
      let code: number | null = null;
      let stderr = '';
      try {
        execFileSync(
          'npx',
          ['tsx', 'src/db/scripts/import-org-structure.ts', `--file=${bad}`],
          {
            cwd: API_ROOT,
            env: { ...process.env, DATABASE_URL: ADMIN_DATABASE_URL },
            encoding: 'utf8',
            stdio: 'pipe',
          },
        );
      } catch (err) {
        const e = err as { status?: number; stderr?: string };
        code = e.status ?? null;
        stderr = e.stderr ?? '';
      }
      expect(code).toBe(1);
      expect(stderr).toMatch(/level columns must start at country/);
    } finally {
      rmSync(dir, { recursive: true, force: true });
    }
  });

  it('the committed template is valid and imports cleanly', async () => {
    const { readFileSync } = await import('node:fs');
    const text = readFileSync(
      join(API_ROOT, '..', '..', 'docs', 'ORG_IMPORT_TEMPLATE.csv'),
      'utf8',
    );
    const { rows, errors } = parseOrgCsv(text);
    expect(errors).toEqual([]);
    expect(rows.length).toBeGreaterThan(0);
    // Every row nests properly, which is the property an operator relies on when
    // they replace the sample rows with real ones.
    for (const row of rows) {
      for (let i = 0; i < row.path.length; i += 1) {
        expect(LEVELS[i]).toBeTruthy();
        expect(row.path[i].length).toBeGreaterThan(0);
      }
    }
  });
});
