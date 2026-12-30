import { Injectable, NotFoundException } from '@nestjs/common';
import { DbService, RequestUser } from '../db/db.service';
import { OrgLevel } from '../org-units/org-units.dto';

export interface Dashboard {
  unitId: string;
  level: string;
  name: string;
  path: string;
  directConverts: number;
  totalConverts: number;
  directMembers: number;
  totalMembers: number;
  byStage: Array<{ stage: string; count: number }>;
  contactedWithin24h: number;
  followupCompletionRate: number;
  neglectedConverts: number;
  baptisedPct: number;
  plantedPct: number;
  newThisWeek: number;
  newThisMonth: number;
  tractsShared: number;
}

export interface RollupRow {
  unitId: string;
  name: string;
  level: string;
  path: string;
  /**
   * True for the one row that stands for the unit being drilled into, so the
   * client does not call it a child and cannot navigate into it again.
   */
  isSelf: boolean;
  directConverts: number;
  totalConverts: number;
  directMembers: number;
  totalMembers: number;
}

/**
 * Dashboard KPIs.
 *
 * Two rules keep these honest:
 *  - every figure is computed with SQL over the same tables the list endpoints
 *    read, so a number can never disagree with the rows behind it;
 *  - direct and total are always returned side by side, because the difference
 *    is the thing leaders actually argue about.
 *
 * `contactedWithin24h` counts converts with a follow-up log or a completed Day-1
 * task inside 24 hours of their decision; `neglected` is the remainder that is
 * older than seven days and has never been contacted.
 */
/**
 * How old a cached roll-up may be before the reader rebuilds it.
 *
 * The triggers keep `unit_stats` exact, so in normal traffic this never fires.
 * It exists for the ways a cache can legitimately go stale — a bulk import that
 * deferred the statistics pass, a restored backup, an interrupted refresh — where
 * the alternative is a leader seeing yesterday's total on today's screen.
 *
 * The window is an hour, not minutes, because the refresh is NOT cheap at scale:
 * measured on the 1,000,000-convert fixture, recomputing one country takes
 * 2.5-10s. A short window turns "the cache is a little old" into "every leader
 * pays ten seconds after lunch", which is the bug this whole change fixes. An
 * hour bounds the worst-case staleness for a human reading a dashboard while
 * keeping the rebuild off the request path in any normal day.
 */
const STALE_AFTER = '1 hour';

/** Rebuild this unit's roll-up if it is missing or older than STALE_AFTER. */
async function refreshIfStale(
  c: { query: (sql: string, params?: unknown[]) => Promise<unknown> },
  unitId: string,
): Promise<void> {
  const res = (await c.query(
    `SELECT COALESCE(s.refreshed_at < now() - $2::interval, TRUE) AS stale
       FROM org_units o
       LEFT JOIN unit_stats s ON s.unit_id = o.id
      WHERE o.id = $1`,
    [unitId, STALE_AFTER],
  )) as { rows: Array<{ stale: boolean }> };
  if (res.rows[0]?.stale) {
    await c.query('SELECT refresh_unit_stats($1)', [unitId]);
  }
}

@Injectable()
export class DashboardsService {
  constructor(private readonly db: DbService) {}

  async forUnit(user: RequestUser, unitId?: string): Promise<Dashboard> {
    return this.db.asUser(user.id, async (c) => {
      const targetId: string | null = unitId ?? user.orgUnitId;
      if (targetId) await refreshIfStale(c, targetId);
      // Admin has no unit of their own: /dashboards/me reports the global totals
      // for them, exactly like /stats/me does.
      const row = await c.query<Dashboard>(DASHBOARD_SQL, [targetId]);
      if (!row.rows[0]) throw new NotFoundException('Unit not found.');
      return row.rows[0];
    });
  }

  /**
   * The whole church as one dashboard.
   *
   * Admin's home screen asks for "my numbers" and the honest answer is the grand
   * total. Anchoring on a country would silently show one country's figures,
   * which is the kind of wrong number that gets repeated in a meeting.
   */
  async global(userId: string): Promise<Dashboard> {
    // Still under RLS: Admin's policy already grants every row, so the aggregate
    // is the whole church without a privileged connection. The identity must be
    // set, though — with no `app.user_id` the policies (correctly) hide all.
    return this.db.asUser(userId, async (c) => {
      const res = await c.query<Dashboard>(GLOBAL_DASHBOARD_SQL, []);
      if (!res.rows[0]) throw new NotFoundException('No units yet.');
      return res.rows[0];
    });
  }

  /**
   * One row per child unit — the drill-down table.
   *
   * A null [unitId] means the caller's own scope: Admin has no unit row of their
   * own, and their dashboard's children are the countries. Without this the
   * global dashboard's table asked for `/dashboards/unit//children` and got a
   * 404, so the one screen Admin lands on was the one screen that could not
   * drill down.
   */
  /**
   * The drill-down table for one unit's children.
   *
   * `direct*` is what the child itself registered; `total*` is everything the
   * child is responsible for. The two are NOT the child's subtree alone: a
   * parent can register converts into its own unit (the spec allows every level
   * to do so), and those belong to the parent, not to any child. The response
   * therefore carries one extra row — the parent's own — whenever the parent
   * owns records. Without it the children's totals were one short of the
   * parent's dashboard total, which is exactly the "our numbers do not add up"
   * failure the pilot's success criteria name (Phase 5.1 found it: Country A
   * showed 14 on its own dashboard and 13 across its regions).
   */
  async childrenOf(
    user: RequestUser,
    unitId: string | null,
  ): Promise<RollupRow[]> {
    return this.db.asUser(user.id, async (c) => {
      const targetId = unitId ?? user.orgUnitId;
      if (targetId === null) {
        // Admin, no scope: every country is a top-level row. The Admin role has
        // no unit of its own, so there is no own-row to add.
        const res = await c.query<RollupRow>(ROOT_CHILDREN_SQL, []);
        return res.rows;
      }
      const parent = await c.query<{ path: string }>(
        'SELECT path::text AS path FROM org_units WHERE id = $1',
        [targetId],
      );
      if (!parent.rows[0]) throw new NotFoundException('Unit not found.');
      const res = await c.query<RollupRow>(CHILDREN_SQL, [targetId]);
      const own = await c.query<RollupRow>(OWN_ROW_SQL, [targetId]);
      // The own row goes first: it is the nearest thing to the unit the reader
      // is standing on, and putting it last reads as "one more child".
      return [...own.rows, ...res.rows];
    });
  }

  /**
   * Every unit strictly below the scope — not just the direct children.
   *
   * The drill-down table lists direct children because their totals add up to
   * the parent's dashboard. But a country leader also needs to see the
   * provinces, zones, areas and parishes under them in one place, and a region
   * leader the provinces/zones/areas/parishes below the region, and so on
   * down: each level sees every level beneath it, and nothing outside its
   * subtree. RLS already narrows the rows; the explicit path predicate is the
   * second line, so this can never widen a caller's scope.
   *
   * Ordered by path, so a parent always precedes its children and the client
   * can group by level without re-sorting. A null [unitId] is Admin's global
   * scope: every unit in the church, countries first.
   */
  async descendantsOf(
    user: RequestUser,
    unitId: string | null,
  ): Promise<RollupRow[]> {
    return this.db.asUser(user.id, async (c) => {
      const targetId = unitId ?? user.orgUnitId;
      if (targetId === null) {
        const res = await c.query<RollupRow>(ALL_UNITS_SQL, []);
        return res.rows;
      }
      const parent = await c.query<{ path: string }>(
        'SELECT path::text AS path FROM org_units WHERE id = $1',
        [targetId],
      );
      if (!parent.rows[0]) throw new NotFoundException('Unit not found.');
      const res = await c.query<RollupRow>(DESCENDANTS_SQL, [targetId]);
      return res.rows;
    });
  }

  /** Rows for the export: the unit and everything below it. */
  async exportRows(
    user: RequestUser,
    unitId?: string,
    level?: OrgLevel,
  ): Promise<RollupRow[]> {
    return this.db.asUser(user.id, async (c) => {
      const rootId = unitId ?? user.orgUnitId;
      // Admin with no scope uses the whole tree; a leader always has a unit.
      const rows = await c.query<RollupRow>(EXPORT_SQL, [
        rootId,
        level ?? null,
      ]);
      return rows.rows;
    });
  }

  toCsv(rows: RollupRow[]): string {
    const header = [
      'Level',
      'Unit',
      'Direct converts',
      'Total converts',
      'Direct members',
      'Total members',
      'Path',
    ];
    const escape = (value: unknown): string => {
      const text = value === null || value === undefined ? '' : String(value);
      // A unit name can contain a comma or a quote; Excel needs both handled.
      return /[",\n]/.test(text) ? `"${text.replace(/"/g, '""')}"` : text;
    };
    const lines = [header.join(',')];
    for (const r of rows) {
      lines.push(
        [
          r.level,
          r.name,
          r.directConverts,
          r.totalConverts,
          r.directMembers,
          r.totalMembers,
          r.path,
        ]
          .map(escape)
          .join(','),
      );
    }
    // BOM so Excel opens UTF-8 names (Yorùbá, Igbo diacritics) correctly.
    return `\uFEFF${lines.join('\r\n')}\r\n`;
  }

  /**
   * SpreadsheetML 2003 workbook. Chosen over a binary .xlsx writer so the API
   * has no new dependency and the output is diffable; Excel and LibreOffice both
   * open it. Recorded as D-20.
   */
  toSpreadsheetXml(rows: RollupRow[]): string {
    const esc = (value: unknown): string =>
      String(value ?? '')
        .replace(/&/g, '&amp;')
        .replace(/</g, '&lt;')
        .replace(/>/g, '&gt;')
        .replace(/"/g, '&quot;');
    const cell = (value: unknown, type: 'String' | 'Number'): string =>
      `<Cell><Data ss:Type="${type}">${esc(value)}</Data></Cell>`;
    const body = rows
      .map(
        (r) =>
          '<Row>' +
          cell(r.level, 'String') +
          cell(r.name, 'String') +
          cell(r.directConverts, 'Number') +
          cell(r.totalConverts, 'Number') +
          cell(r.directMembers, 'Number') +
          cell(r.totalMembers, 'Number') +
          cell(r.path, 'String') +
          '</Row>',
      )
      .join('');
    const header =
      '<Row>' +
      [
        'Level',
        'Unit',
        'Direct converts',
        'Total converts',
        'Direct members',
        'Total members',
        'Path',
      ]
        .map((h) => cell(h, 'String'))
        .join('') +
      '</Row>';
    return (
      '<?xml version="1.0" encoding="UTF-8"?>\n' +
      '<?mso-application progid="Excel.Sheet"?>\n' +
      '<Workbook xmlns="urn:schemas-microsoft-com:office:spreadsheet"\n' +
      ' xmlns:ss="urn:schemas-microsoft-com:office:spreadsheet">\n' +
      '<Worksheet ss:Name="Go-Ye units"><Table>' +
      header +
      body +
      '</Table></Worksheet></Workbook>\n'
    );
  }
}

/**
 * Every figure comes from `unit_stats`, which the triggers keep current.
 *
 * This used to count live from converts/members on every load. Under Phase 5.2's
 * 1,000,000-convert fixture that cost 4.4-8.2s per country dashboard against a
 * 2s budget: the subtree is ~475,000 rows and the query touched it six separate
 * times. No index fixes six scans of half a million rows.
 *
 * `unit_stats` is the cache migration 004 built for exactly this, and migration
 * 017 widened it to carry the remaining fields. Its correctness is not taken on
 * trust: `/stats/unit/:id/verify` recomputes live and the hierarchy suite asserts
 * cache == live, so a roll-up bug shows up as a failing test.
 *
 * `tractsShared` is the one figure still counted live. It is a small table, the
 * index makes it cheap, and shares change for reasons unrelated to a registration.
 */
const STAGE_ORDER = `(VALUES ('New Convert',1), ('Believers'' Class',2),
                            ('Baptismal Class',3), ('Baptised',4), ('Planted in Parish',5))`;

/**
 * The unit's cached dashboard. Admin with no unit of their own gets the global
 * row, which `global()` serves from a separate query.
 */
const DASHBOARD_SQL = `
WITH target AS (
  SELECT ou.id, ou.path
    FROM org_units ou
   WHERE ($1::uuid IS NOT NULL AND ou.id = $1::uuid)
      OR ($1::uuid IS NULL AND ou.parent_id IS NULL)
   ORDER BY ou.path
   LIMIT 1
)
SELECT t.id AS "unitId",
       COALESCE(u.level::text, 'global') AS level,
       COALESCE(u.name, 'All units') AS name,
       COALESCE(u.path::text, '') AS path,
       COALESCE(s.direct_converts, 0) AS "directConverts",
       COALESCE(s.total_converts, 0) AS "totalConverts",
       COALESCE(s.direct_members, 0) AS "directMembers",
       COALESCE(s.total_members, 0) AS "totalMembers",
       COALESCE((
         SELECT jsonb_agg(jsonb_build_object('stage', st.stage, 'count', COALESCE(s.by_stage->>st.stage, '0')::int) ORDER BY st.ord)
           FROM ${STAGE_ORDER} AS st(stage, ord)
       ), '[]'::jsonb) AS "byStage",
       COALESCE(s.contacted_24h, 0) AS "contactedWithin24h",
       -- Completion rate still needs the task table: it is per-task, not a count
       -- of converts, so it has no place in a convert roll-up. The subtree's task
       -- count is small even when its convert count is not.
       COALESCE((
         -- Tasks hang off converts, not units, so the subtree comes in through the
         -- convert's owner. Only for units that exist (Admin's global row has no
         -- row here, and uses GLOBAL_DASHBOARD_SQL instead).
         SELECT round(100.0 * count(*) FILTER (WHERE ft.status = 'done') / NULLIF(count(*), 0))::int
           FROM followup_tasks ft
           JOIN converts fc ON fc.id = ft.convert_id
           JOIN org_units ftu ON ftu.id = fc.owner_org_unit_id
          WHERE ftu.path <@ u.path
       ), 0) AS "followupCompletionRate",
       -- Never contacted and older than a week. Cache-backed like the rest:
       -- computing it live scanned the whole subtree for 9.9s (migration 019).
       COALESCE(s.neglected_count, 0) AS "neglectedConverts",
       COALESCE(round(100.0 * COALESCE(s.baptised_count, 0) / NULLIF(s.total_converts, 0))::int, 0) AS "baptisedPct",
       COALESCE(round(100.0 * COALESCE((s.by_stage->>'Planted in Parish')::int, 0) / NULLIF(s.total_converts, 0))::int, 0) AS "plantedPct",
       COALESCE(s.new_this_week, 0) AS "newThisWeek",
       COALESCE(s.new_this_month, 0) AS "newThisMonth",
       (SELECT count(*)::int FROM tract_shares ts
         WHERE ts.org_unit_id IN (SELECT o3.id FROM org_units o3, target t2 WHERE o3.path <@ t2.path)) AS "tractsShared"
  FROM target t
  LEFT JOIN org_units u ON u.id = t.id
  LEFT JOIN unit_stats s ON s.unit_id = t.id
`;

/**
 * The whole church, for Admin's home screen.
 *
 * Summed from the top-level country rows rather than from the raw tables: every
 * convert belongs to exactly one unit, so the countries' totals partition the
 * database exactly. The `followupCompletionRate` is the only figure that needs
 * the task table, and it is uncached for the same reason as above.
 */
const GLOBAL_DASHBOARD_SQL = `
WITH root AS (
  SELECT id, path FROM org_units WHERE level = 'country'
)
SELECT ''::text AS "unitId",
       'global' AS level,
       'All units' AS name,
       '' AS path,
       COALESCE((SELECT sum(s.direct_converts)::int FROM root r JOIN unit_stats s ON s.unit_id = r.id), 0) AS "directConverts",
       COALESCE((SELECT sum(s.total_converts)::int FROM root r JOIN unit_stats s ON s.unit_id = r.id), 0) AS "totalConverts",
       COALESCE((SELECT sum(s.direct_members)::int FROM root r JOIN unit_stats s ON s.unit_id = r.id), 0) AS "directMembers",
       COALESCE((SELECT sum(s.total_members)::int FROM root r JOIN unit_stats s ON s.unit_id = r.id), 0) AS "totalMembers",
       COALESCE((
         SELECT jsonb_agg(jsonb_build_object('stage', st.stage, 'count', COALESCE(t.n, 0)) ORDER BY st.ord)
           FROM ${STAGE_ORDER} AS st(stage, ord)
           LEFT JOIN (
             -- root is a CTE, not a table: there is no stage column to group by,
             -- so the stage name comes from the values list and the count from
             -- each country's by_stage object. (No backticks in a template string.)
             SELECT st2.stage,
                    sum(COALESCE((s.by_stage->>st2.stage)::int, 0))::int AS n
               FROM ${STAGE_ORDER} AS st2(stage, ord)
               JOIN root r ON TRUE
               JOIN unit_stats s ON s.unit_id = r.id
              GROUP BY st2.stage
           ) t ON t.stage = st.stage
       ), '[]'::jsonb) AS "byStage",
       COALESCE((SELECT sum(s.contacted_24h)::int FROM root r JOIN unit_stats s ON s.unit_id = r.id), 0) AS "contactedWithin24h",
       COALESCE((SELECT round(100.0 * count(*) FILTER (WHERE status = 'done') / NULLIF(count(*), 0))::int FROM followup_tasks), 0) AS "followupCompletionRate",
       0 AS "neglectedConverts",
       COALESCE(round(100.0 * (SELECT sum(s.baptised_count) FROM root r JOIN unit_stats s ON s.unit_id = r.id)
                       / NULLIF((SELECT sum(s.total_converts) FROM root r JOIN unit_stats s ON s.unit_id = r.id), 0))::int, 0) AS "baptisedPct",
       COALESCE(round(100.0 * (SELECT sum((s.by_stage->>'Planted in Parish')::int) FROM root r JOIN unit_stats s ON s.unit_id = r.id)
                       / NULLIF((SELECT sum(s.total_converts) FROM root r JOIN unit_stats s ON s.unit_id = r.id), 0))::int, 0) AS "plantedPct",
       COALESCE((SELECT sum(s.new_this_week)::int FROM root r JOIN unit_stats s ON s.unit_id = r.id), 0) AS "newThisWeek",
       COALESCE((SELECT sum(s.new_this_month)::int FROM root r JOIN unit_stats s ON s.unit_id = r.id), 0) AS "newThisMonth",
       (SELECT count(*)::int FROM tract_shares) AS "tractsShared"
`;

/**
 * Drill-down rows, read from `unit_stats`.
 *
 * These used to count each child's subtree live, which cost the same as a
 * dashboard — a drill-down is a dashboard per row. Migration 017 gives the cache
 * every column needed here, so each row is one index lookup.
 */
const ROLLUP_SELECT = `
SELECT o.id AS "unitId", o.name, o.level::text AS level, o.path::text AS path,
       COALESCE(s.direct_converts, 0) AS "directConverts",
       COALESCE(s.total_converts, 0)  AS "totalConverts",
       COALESCE(s.direct_members, 0)  AS "directMembers",
       COALESCE(s.total_members, 0)   AS "totalMembers"
`;

const CHILDREN_SQL = `${ROLLUP_SELECT}, FALSE AS "isSelf"
  FROM org_units o
  LEFT JOIN unit_stats s ON s.unit_id = o.id
 WHERE o.parent_id = $1
 ORDER BY o.name
`;

/**
 * The unit itself, in the same shape as a child row: what it registered (direct)
 * and everything it is responsible for (total). Only emitted when the unit
 * actually owns something — an empty row on every drill-down is noise.
 */
const OWN_ROW_SQL = `${ROLLUP_SELECT}, TRUE AS "isSelf"
  FROM org_units o
  LEFT JOIN unit_stats s ON s.unit_id = o.id
 WHERE o.id = $1
   AND (COALESCE(s.direct_converts, 0) > 0 OR COALESCE(s.direct_members, 0) > 0)
`;

const ROOT_CHILDREN_SQL = `${ROLLUP_SELECT}, FALSE AS "isSelf"
  FROM org_units o
  LEFT JOIN unit_stats s ON s.unit_id = o.id
 WHERE o.level = 'country'
 ORDER BY o.name
`;

/**
 * Every descendant of one unit (strictly below it), path-ordered. The ltree
 * containment is the scope rule in SQL: a region's descendants are its
 * provinces, zones, areas and parishes — never its country, a sibling region,
 * or another country.
 */
const DESCENDANTS_SQL = `${ROLLUP_SELECT}, FALSE AS "isSelf"
  FROM org_units o
  LEFT JOIN unit_stats s ON s.unit_id = o.id
 WHERE o.id <> $1
   AND o.path <@ (SELECT path FROM org_units WHERE id = $1)
 ORDER BY o.path
`;

/** Admin's global scope: the whole tree, countries first (path order). */
const ALL_UNITS_SQL = `${ROLLUP_SELECT}, FALSE AS "isSelf"
  FROM org_units o
  LEFT JOIN unit_stats s ON s.unit_id = o.id
 ORDER BY o.path
`;

/**
 * Rows for the export. Written out rather than composed from ROLLUP_SELECT: the
 * FROM clause carries a CTE and a cross join, so the two queries do not share a
 * shape and a string-replace to force one is how you get "invalid reference to
 * FROM-clause entry".
 */
const EXPORT_SQL = `
WITH root AS (
  SELECT path FROM org_units
   WHERE ($1::uuid IS NULL AND level = 'country') OR id = $1::uuid
   LIMIT 1
)
SELECT o.id AS "unitId", o.name, o.level::text AS level, o.path::text AS path,
       FALSE AS "isSelf",
       COALESCE(s.direct_converts, 0) AS "directConverts",
       COALESCE(s.total_converts, 0)  AS "totalConverts",
       COALESCE(s.direct_members, 0)  AS "directMembers",
       COALESCE(s.total_members, 0)   AS "totalMembers"
  FROM org_units o
  CROSS JOIN root r
  LEFT JOIN unit_stats s ON s.unit_id = o.id
 WHERE ($1::uuid IS NULL OR o.path <@ r.path)
   AND ($2::text IS NULL OR o.level::text = $2::text)
 ORDER BY o.path
`;
