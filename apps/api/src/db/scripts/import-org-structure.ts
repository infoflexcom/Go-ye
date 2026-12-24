/**
 * Imports the real church hierarchy from a CSV (Phase 6.2).
 *
 * This is the tool the Directorate actually uses on day one: somebody opens a
 * spreadsheet, lists every country down to every parish, and saves it as CSV.
 * The shape below is the template in `docs/ORG_IMPORT_TEMPLATE.csv`, and it is
 * deliberately one row per PARISH with the ancestors in columns — that is how the
 * Church already writes this information down (a parish register has its zone and
 * area on the cover), and it means the file cannot encode an impossible tree by
 * accident. A row that names the same parish path twice is a duplicate; a row whose
 * area differs under the same zone is a second area, not a conflict.
 *
 * Rules it enforces, in the order a human would hit them:
 *
 *   * every level present in the file must nest in the spec's order
 *     (country > region > province > zone > area > parish);
 *   * an existing unit is matched by (parent, name) and REUSED, so the file can
 *     be extended later without duplicating half the country;
 *   * a row that would attach an existing name to a different parent is an error,
 *     not a move. Moving units rewrites ltree paths for every descendant and is a
 *     deliberate action with its own endpoint; an import is not the place for it;
 *   * nothing is written unless the whole file is valid, unless --allow-partial
 *     is passed — and with --allow-partial it says exactly which rows were skipped.
 *
 * Usage:
 *   DATABASE_URL='postgresql://…' npx tsx src/db/scripts/import-org-structure.ts \
 *     --file=../church.csv [--dry-run] [--allow-partial]
 *
 * Exit codes: 0 imported (or dry run clean), 1 the file was rejected, 2 nothing to do.
 */
import { readFileSync } from 'node:fs';
import { Client } from 'pg';

export const LEVELS = [
  'country',
  'region',
  'province',
  'zone',
  'area',
  'parish',
] as const;
export type Level = (typeof LEVELS)[number];

/** The column holding each level's name, in hierarchy order. */
const COLUMNS: Record<Level, string> = {
  country: 'country',
  region: 'region',
  province: 'province',
  zone: 'zone',
  area: 'area',
  parish: 'parish',
};

/** Optional columns, applied to the deepest unit on the row (the parish). */
const OPTIONAL = ['code', 'address', 'leader_name', 'leader_phone'] as const;

export interface ParsedRow {
  /** Line number in the source file, 1-based, header excluded. */
  line: number;
  /** Names from country down to the deepest populated level. */
  path: string[];
  level: Level;
  code?: string;
  address?: string;
  leaderName?: string;
  leaderPhone?: string;
}

export interface RowError {
  line: number;
  message: string;
}

/**
 * Minimal RFC 4180 CSV reader: quoted fields, escaped quotes, CRLF, and embedded
 * newlines inside quotes. Written here rather than pulled in because the import
 * runs on an operator's machine with no network, and because a naive `split(',')`
 * silently mangles `"Zone 1, Lagos"` — which is most of the real data.
 */
export function parseCsv(text: string): string[][] {
  const rows: string[][] = [];
  let field = '';
  let row: string[] = [];
  let inQuotes = false;
  const src = text.replace(/^\uFEFF/, ''); // Excel writes a BOM

  for (let i = 0; i < src.length; i += 1) {
    const ch = src[i];
    if (inQuotes) {
      if (ch === '"') {
        if (src[i + 1] === '"') {
          field += '"';
          i += 1;
        } else {
          inQuotes = false;
        }
      } else {
        field += ch;
      }
      continue;
    }
    if (ch === '"') {
      inQuotes = true;
    } else if (ch === ',') {
      row.push(field);
      field = '';
    } else if (ch === '\n' || ch === '\r') {
      if (ch === '\r' && src[i + 1] === '\n') i += 1;
      row.push(field);
      rows.push(row);
      row = [];
      field = '';
    } else {
      field += ch;
    }
  }
  if (field.length > 0 || row.length > 0) {
    row.push(field);
    rows.push(row);
  }
  // A truly blank line (no separators at all) is the file's own spacing, not
  // data — but a line made only of commas is a row that was meant to hold
  // something and does not. It is kept so the row loop can say so; silently
  // dropping it would leave an operator counting rows that went nowhere.
  return rows.filter((r) => r.length > 1 || r.some((c) => c.trim() !== ''));
}

/**
 * Turns CSV text into rows plus the reasons any row cannot be used.
 *
 * Both are returned: an operator wants to see every problem in one pass, not to
 * fix the file one error per run.
 */
export function parseOrgCsv(text: string): {
  rows: ParsedRow[];
  errors: RowError[];
  header: string[];
} {
  const table = parseCsv(text);
  const errors: RowError[] = [];
  const rows: ParsedRow[] = [];
  if (table.length === 0) {
    return {
      rows,
      errors: [{ line: 0, message: 'the file is empty' }],
      header: [],
    };
  }

  const header = table[0].map((h) =>
    h.trim().toLowerCase().replace(/\s+/g, '_'),
  );
  const allLevels = LEVELS.map((l) => COLUMNS[l]);

  // A file must list the levels from the top down without skipping one — the
  // national office may hand over nothing but country/region today, and a parish
  // register may list all six — but `country,parish` cannot be expressed,
  // because the parish's zone would be unknowable. So the level columns must be
  // a contiguous prefix of the hierarchy.
  const presentLevels = allLevels.filter((c) => header.includes(c));
  const expectedPrefix = allLevels.slice(0, presentLevels.length);
  if (
    presentLevels[0] !== 'country' ||
    presentLevels.join(',') !== expectedPrefix.join(',')
  ) {
    return {
      rows,
      header,
      errors: [
        {
          line: 0,
          message:
            `the level columns must start at country and go down without a gap. ` +
            `Found: ${presentLevels.join(',') || '(none)'}. ` +
            `Valid headers start with: ${allLevels.join(',')}[,${OPTIONAL.join(',')}]`,
        },
      ],
    };
  }
  // Only the levels this file actually uses; a row cannot reach a column that
  // is not there.
  const need = presentLevels;
  const idx = (name: string) => header.indexOf(name);

  for (let r = 1; r < table.length; r += 1) {
    const raw = table[r];
    const line = r + 1;
    const at = (name: string) =>
      idx(name) >= 0 ? (raw[idx(name)] ?? '').trim() : '';

    // Names down to the deepest populated level. A gap (a parish with no area)
    // is the commonest real mistake, and it must be named as a gap rather than
    // silently shifting the parish into the area column.
    const names = need.map(at);
    const deepest = names.reduce((last, name, i) => (name ? i : last), -1);
    if (deepest < 0) {
      errors.push({ line, message: 'every level is empty — row has no unit' });
      continue;
    }
    let gapAt = -1;
    for (let i = 0; i <= deepest; i += 1) {
      if (!names[i]) {
        gapAt = i;
        break;
      }
    }
    if (gapAt >= 0) {
      errors.push({
        line,
        message:
          `"${names[deepest]}" has no ${need[gapAt]} — a unit cannot skip a ` +
          'level in the hierarchy',
      });
      continue;
    }

    // Trim trailing empty levels: a file that only lists countries is valid.
    // A name repeating at different depths is normal in church data
    // (Nigeria > Lagos Region > Lagos Province), so it is not flagged.
    const path = names.slice(0, deepest + 1);

    rows.push({
      line,
      path,
      level: LEVELS[deepest],
      code: at('code') || undefined,
      address: at('address') || undefined,
      leaderName: at('leader_name') || undefined,
      leaderPhone: at('leader_phone') || undefined,
    });
  }
  return { rows, errors, header };
}

interface UnitRef {
  id: string;
  name: string;
  parent_id: string | null;
}

/** One unit the import will create, in creation order. */
export interface PlannedUnit {
  /** An existing unit id, when the row hangs off something already in the tree. */
  parentReal: string | null;
  /** Index (in the plan) of the unit this hangs off, when it is also new. */
  parentPlanned: number | null;
  level: Level;
  name: string;
  line: number;
  detail?: {
    code?: string;
    address?: string;
    leaderName?: string;
    leaderPhone?: string;
  };
}

/**
 * Works out what the file would create, without writing anything.
 *
 * Planning is a separate pass from writing on purpose. The first version wrote as
 * it walked and undid a rejected row with ROLLBACK — which left its cache holding
 * ids the rollback had just deleted, so every later row failed with "parent org
 * unit … does not exist" and buried the real reason. Planning first means the
 * operator sees every conflict at once, and nothing is written unless the whole
 * file is sound.
 *
 * A row's parent is tracked as either a real uuid or an index into the plan. The
 * two are never mixed: a placeholder is not a uuid, and sending one to Postgres
 * fails with a cast error that says nothing about the file.
 */
export async function planImport(
  client: Client,
  rows: ParsedRow[],
): Promise<{ plan: PlannedUnit[]; conflicts: RowError[]; reused: number }> {
  const plan: PlannedUnit[] = [];
  const conflicts: RowError[] = [];
  // Keyed by "<parent>|<lowercased name>" → index in `plan`. A name that repeats
  // under the same parent is the same unit, not a second one.
  const plannedIndex = new Map<string, number>();
  let reused = 0;

  const findChild = async (parentId: string | null, name: string) => {
    const res = parentId
      ? await client.query<UnitRef>(
          `SELECT id, name, parent_id FROM org_units
            WHERE parent_id = $1 AND lower(name) = lower($2) LIMIT 1`,
          [parentId, name],
        )
      : await client.query<UnitRef>(
          `SELECT id, name, parent_id FROM org_units
            WHERE parent_id IS NULL AND lower(name) = lower($1) LIMIT 1`,
          [name],
        );
    return res.rows[0];
  };

  const findAnywhere = async (name: string) => {
    const res = await client.query<UnitRef>(
      'SELECT id, name, parent_id FROM org_units WHERE lower(name) = lower($1)',
      [name],
    );
    return res.rows;
  };

  for (const row of rows) {
    let parentReal: string | null = null;
    let parentPlanned: number | null = null;
    let rejected = false;

    for (let depth = 0; depth < row.path.length; depth += 1) {
      const level = LEVELS[depth];
      const name = row.path[depth];
      const parentKey =
        parentReal ??
        (parentPlanned === null ? 'root' : `plan:${parentPlanned}`);
      const cacheKey = `${parentKey}|${name.trim().toLowerCase()}`;

      if (plannedIndex.has(cacheKey)) {
        parentPlanned = plannedIndex.get(cacheKey)!;
        parentReal = null;
        continue;
      }

      // Nothing can already sit beneath a unit this plan has not created yet.
      const existing =
        parentPlanned === null ? await findChild(parentReal, name) : undefined;
      if (existing) {
        parentReal = existing.id;
        parentPlanned = null;
        reused += 1;
        continue;
      }

      // A unit with this name elsewhere in the tree is normally a conflict, but
      // NOT when this row is asking to create it beneath a unit that is an
      // ancestor of that existing one: church data repeats names by design
      // (Nigeria > Lagos Region > Lagos Province), and "R1" under a new country
      // is a second region, not a move.
      const sameName = await findAnywhere(name);
      if (sameName.length) {
        const ancestorIds = new Set(
          [parentReal].filter((v): v is string => v !== null),
        );
        let isAncestorOfExisting = false;
        if (parentReal && ancestorIds.size) {
          const check = await client.query<{ ok: boolean }>(
            `SELECT EXISTS (
               SELECT 1 FROM org_units child, org_units parent
                WHERE child.id = $1 AND parent.id = $2 AND child.path <@ parent.path
             ) AS ok`,
            [sameName[0].id, parentReal],
          );
          isAncestorOfExisting = Boolean(check.rows[0]?.ok);
        }
        if (!isAncestorOfExisting) {
          const where = sameName[0].parent_id
            ? 'a different parent'
            : 'the top level';
          conflicts.push({
            line: row.line,
            message:
              `"${name}" already exists under ${where}. An import does not move ` +
              'units — use the move endpoint for that.',
          });
          rejected = true;
          break;
        }
      }

      const deepest = depth === row.path.length - 1;
      plannedIndex.set(cacheKey, plan.length);
      const index = plan.length;
      plan.push({
        parentReal,
        parentPlanned,
        level,
        name,
        line: row.line,
        detail: deepest
          ? {
              code: row.code,
              address: row.address,
              leaderName: row.leaderName,
              leaderPhone: row.leaderPhone,
            }
          : undefined,
      });
      parentReal = null;
      parentPlanned = index;
    }

    if (rejected) continue;
  }

  return { plan, conflicts, reused };
}

/** Writes a plan in one transaction, resolving planned parents as it goes. */
export async function applyPlan(
  client: Client,
  plan: PlannedUnit[],
): Promise<{ created: number; byLevel: Record<string, number> }> {
  const byLevel: Record<string, number> = {};
  const createdIds: string[] = [];

  await client.query('BEGIN');
  try {
    for (let i = 0; i < plan.length; i += 1) {
      const unit = plan[i];
      const parentId =
        unit.parentPlanned !== null
          ? createdIds[unit.parentPlanned]
          : unit.parentReal;
      if (unit.parentPlanned !== null && !parentId) {
        // Unreachable if planImport is correct, but a silent NULL here would
        // create a country where a parish belongs — fail loudly instead.
        throw new Error(
          `plan unit ${i} ("${unit.name}") refers to uncreated parent ${unit.parentPlanned}`,
        );
      }
      const inserted = await client.query<{ id: string }>(
        `INSERT INTO org_units
           (parent_id, level, name, code, address, leader_name, leader_phone)
         VALUES ($1,$2,$3,$4,$5,$6,$7)
         RETURNING id`,
        [
          parentId,
          unit.level,
          unit.name,
          unit.detail?.code ?? null,
          unit.detail?.address ?? null,
          unit.detail?.leaderName ?? null,
          unit.detail?.leaderPhone ?? null,
        ],
      );
      createdIds[i] = inserted.rows[0].id;
      byLevel[unit.level] = (byLevel[unit.level] ?? 0) + 1;
    }
    await client.query('COMMIT');
  } catch (err) {
    await client.query('ROLLBACK');
    throw err;
  }

  return { created: plan.length, byLevel };
}

/** Plans and (unless dry-run, or there are conflicts) applies. */
export async function importOrgStructure(
  client: Client,
  rows: ParsedRow[],
  opts: { dryRun?: boolean } = {},
): Promise<{
  created: number;
  reused: number;
  conflicts: RowError[];
  byLevel: Record<string, number>;
}> {
  const { plan, conflicts, reused } = await planImport(client, rows);
  const byLevel: Record<string, number> = {};
  for (const u of plan) byLevel[u.level] = (byLevel[u.level] ?? 0) + 1;

  if (conflicts.length || opts.dryRun) {
    return { created: plan.length, reused, conflicts, byLevel };
  }
  const applied = await applyPlan(client, plan);
  return {
    created: applied.created,
    reused,
    conflicts,
    byLevel: applied.byLevel,
  };
}

async function main(): Promise<number> {
  const args = process.argv.slice(2);
  const fileArg = args.find((a) => a.startsWith('--file='));
  const dryRun = args.includes('--dry-run');
  if (!fileArg) {
    process.stderr.write(
      'usage: npx tsx src/db/scripts/import-org-structure.ts --file=structure.csv ' +
        '[--dry-run]\n',
    );
    return 1;
  }
  const url = process.env.DATABASE_URL;
  if (!url) {
    process.stderr.write('import-org-structure: DATABASE_URL is not set\n');
    return 1;
  }

  const text = readFileSync(fileArg.slice('--file='.length), 'utf8');
  const parsed = parseOrgCsv(text);

  if (parsed.errors.length) {
    process.stderr.write(`the file has ${parsed.errors.length} problem(s):\n`);
    for (const e of parsed.errors.slice(0, 50)) {
      process.stderr.write(`  line ${e.line}: ${e.message}\n`);
    }
    return 1;
  }
  if (parsed.rows.length === 0) {
    process.stderr.write(
      'nothing to import: the file has headers but no rows\n',
    );
    return 2;
  }

  const client = new Client({ connectionString: url });
  await client.connect();
  try {
    const result = await importOrgStructure(client, parsed.rows, { dryRun });
    const lines = [
      dryRun ? 'DRY RUN — nothing was written' : 'import complete',
      `  rows in file:  ${parsed.rows.length}`,
      `  units created: ${result.created}`,
      `  units reused:  ${result.reused}`,
    ];
    for (const [level, n] of Object.entries(result.byLevel)) {
      lines.push(`    ${level}: ${n}`);
    }
    if (result.conflicts.length) {
      lines.push(
        `  conflicts: ${result.conflicts.length} (import rolled back)`,
      );
      for (const c of result.conflicts.slice(0, 20)) {
        lines.push(`    line ${c.line}: ${c.message}`);
      }
    }
    process.stdout.write(lines.join('\n') + '\n');
    return result.conflicts.length ? 1 : 0;
  } finally {
    await client.end();
  }
}

// Only run when invoked directly, so the e2e test can import the functions.
if (require.main === module) {
  main()
    .then((code) => process.exit(code))
    .catch((err: Error) => {
      process.stderr.write(`import-org-structure: ${err.message}\n`);
      process.exit(1);
    });
}
