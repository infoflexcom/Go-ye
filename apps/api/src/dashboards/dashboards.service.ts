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
@Injectable()
export class DashboardsService {
  constructor(private readonly db: DbService) {}

  async forUnit(user: RequestUser, unitId?: string): Promise<Dashboard> {
    return this.db.asUser(user.id, async (c) => {
      const targetId: string | null = unitId ?? user.orgUnitId;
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

const DASHBOARD_SQL = `
WITH target AS (
  -- No unit id means an Admin asking for the whole church: anchor on a synthetic
  -- root whose path contains every country.
  SELECT ou.id, ou.path
    FROM org_units ou
   WHERE ($1::uuid IS NOT NULL AND ou.id = $1::uuid)
      OR ($1::uuid IS NULL AND ou.parent_id IS NULL)
   ORDER BY ou.path
   LIMIT 1
),
subtree AS (SELECT o.id FROM org_units o, target t WHERE o.path <@ t.path),
conv AS (
  SELECT c.* FROM converts c
   WHERE c.owner_org_unit_id IN (SELECT id FROM subtree) AND c.status = 'active'
),
mem AS (
  SELECT m.* FROM members m
   WHERE m.org_unit_id IN (SELECT id FROM subtree) AND m.is_active
),
contacted AS (
  SELECT DISTINCT c.id
    FROM conv c
    LEFT JOIN followup_logs l ON l.convert_id = c.id
    LEFT JOIN followup_tasks t ON t.convert_id = c.id AND t.status = 'done'
   WHERE COALESCE(l.created_at, t.completed_at, t.due_at) IS NOT NULL
     AND COALESCE(l.created_at, t.completed_at, t.due_at) <= c.decision_date + interval '24 hours'
),
tasks AS (
  SELECT t.* FROM followup_tasks t WHERE t.convert_id IN (SELECT id FROM conv)
)
SELECT t.id AS "unitId",
       t.unit_level AS level,
       t.unit_name AS name,
       t.unit_path AS path,
       (SELECT count(*)::int FROM conv WHERE owner_org_unit_id = t.id) AS "directConverts",
       (SELECT count(*)::int FROM conv) AS "totalConverts",
       (SELECT count(*)::int FROM mem WHERE org_unit_id = t.id) AS "directMembers",
       (SELECT count(*)::int FROM mem) AS "totalMembers",
       COALESCE((
         SELECT jsonb_agg(jsonb_build_object('stage', s.stage, 'count', s.n) ORDER BY s.ord)
           FROM (
             SELECT st.stage::text AS stage, count(*)::int AS n, st.ord
               FROM (VALUES ('New Convert',1), ('Believers'' Class',2),
                            ('Baptismal Class',3), ('Baptised',4), ('Planted in Parish',5))
                    AS st(stage, ord)
               LEFT JOIN conv c ON c.stage::text = st.stage
              GROUP BY st.stage, st.ord
           ) s
       ), '[]'::jsonb) AS "byStage",
       (SELECT count(*)::int FROM contacted) AS "contactedWithin24h",
       COALESCE((
         SELECT round(100.0 * count(*) FILTER (WHERE status = 'done')
                      / NULLIF(count(*), 0))::int FROM tasks
       ), 0) AS "followupCompletionRate",
       (SELECT count(*)::int FROM conv c2
         WHERE c2.decision_date < now() - interval '7 days'
           AND c2.id NOT IN (SELECT id FROM contacted)
           AND NOT EXISTS (SELECT 1 FROM followup_logs l WHERE l.convert_id = c2.id)) AS "neglectedConverts",
       COALESCE((SELECT round(100.0 * count(*) FILTER (WHERE stage IN ('Baptised','Planted in Parish'))
                              / NULLIF(count(*), 0))::int FROM conv), 0) AS "baptisedPct",
       COALESCE((SELECT round(100.0 * count(*) FILTER (WHERE stage = 'Planted in Parish')
                              / NULLIF(count(*), 0))::int FROM conv), 0) AS "plantedPct",
       (SELECT count(*)::int FROM conv WHERE created_at > now() - interval '7 days') AS "newThisWeek",
       (SELECT count(*)::int FROM conv WHERE created_at > now() - interval '30 days') AS "newThisMonth",
       (SELECT count(*)::int FROM tract_shares s
         WHERE s.org_unit_id IN (SELECT id FROM subtree)) AS "tractsShared"
  FROM (
    SELECT COALESCE(u.id, t.id) AS id,
           COALESCE(u.level::text, 'global') AS unit_level,
           COALESCE(u.name, 'All units') AS unit_name,
           COALESCE(u.path::text, '') AS unit_path
      FROM target t
      LEFT JOIN org_units u ON u.id = t.id
  ) t
`;

const GLOBAL_DASHBOARD_SQL = `
WITH conv AS (SELECT c.* FROM converts c WHERE c.status = 'active'),
mem AS (SELECT m.* FROM members m WHERE m.is_active),
contacted AS (
  SELECT DISTINCT c.id
    FROM conv c
    LEFT JOIN followup_logs l ON l.convert_id = c.id
    LEFT JOIN followup_tasks t ON t.convert_id = c.id AND t.status = 'done'
   WHERE COALESCE(l.created_at, t.completed_at, t.due_at) IS NOT NULL
     AND COALESCE(l.created_at, t.completed_at, t.due_at) <= c.decision_date + interval '24 hours'
),
tasks AS (SELECT * FROM followup_tasks)
SELECT ''::text AS "unitId",
       'global' AS level,
       'All units' AS name,
       '' AS path,
       (SELECT count(*)::int FROM conv) AS "directConverts",
       (SELECT count(*)::int FROM conv) AS "totalConverts",
       (SELECT count(*)::int FROM mem) AS "directMembers",
       (SELECT count(*)::int FROM mem) AS "totalMembers",
       COALESCE((
         SELECT jsonb_agg(jsonb_build_object('stage', s.stage, 'count', s.n) ORDER BY s.ord)
           FROM (
             SELECT st.stage::text AS stage, count(*)::int AS n, st.ord
               FROM (VALUES ('New Convert',1), ('Believers'' Class',2),
                            ('Baptismal Class',3), ('Baptised',4), ('Planted in Parish',5))
                    AS st(stage, ord)
               LEFT JOIN conv c ON c.stage::text = st.stage
              GROUP BY st.stage, st.ord
           ) s
       ), '[]'::jsonb) AS "byStage",
       (SELECT count(*)::int FROM contacted) AS "contactedWithin24h",
       COALESCE((SELECT round(100.0 * count(*) FILTER (WHERE status = 'done')
                            / NULLIF(count(*), 0))::int FROM tasks), 0) AS "followupCompletionRate",
       (SELECT count(*)::int FROM conv c2
         WHERE c2.decision_date < now() - interval '7 days'
           AND c2.id NOT IN (SELECT id FROM contacted)
           AND NOT EXISTS (SELECT 1 FROM followup_logs l WHERE l.convert_id = c2.id)) AS "neglectedConverts",
       COALESCE((SELECT round(100.0 * count(*) FILTER (WHERE stage IN ('Baptised','Planted in Parish'))
                              / NULLIF(count(*), 0))::int FROM conv), 0) AS "baptisedPct",
       COALESCE((SELECT round(100.0 * count(*) FILTER (WHERE stage = 'Planted in Parish')
                              / NULLIF(count(*), 0))::int FROM conv), 0) AS "plantedPct",
       (SELECT count(*)::int FROM conv WHERE created_at > now() - interval '7 days') AS "newThisWeek",
       (SELECT count(*)::int FROM conv WHERE created_at > now() - interval '30 days') AS "newThisMonth",
       (SELECT count(*)::int FROM tract_shares) AS "tractsShared"
`;

const CHILDREN_SQL = `
SELECT o.id AS "unitId", o.name, o.level::text AS level, o.path::text AS path,
       FALSE AS "isSelf",
       (SELECT count(*)::int FROM converts c
         WHERE c.owner_org_unit_id = o.id AND c.status = 'active') AS "directConverts",
       (SELECT count(*)::int FROM converts c2 JOIN org_units o2 ON o2.id = c2.owner_org_unit_id
         WHERE o2.path <@ o.path AND c2.status = 'active') AS "totalConverts",
       (SELECT count(*)::int FROM members m
         WHERE m.org_unit_id = o.id AND m.is_active) AS "directMembers",
       (SELECT count(*)::int FROM members m2 JOIN org_units o3 ON o3.id = m2.org_unit_id
         WHERE o3.path <@ o.path AND m2.is_active) AS "totalMembers"
  FROM org_units o
 WHERE o.parent_id = $1
 ORDER BY o.name
`;

/**
 * The unit itself, in the same shape as a child row: what it registered (direct)
 * and everything it is responsible for (total). Only emitted when the unit
 * actually owns something — an empty row on every drill-down is noise.
 */
const OWN_ROW_SQL = `
SELECT o.id AS "unitId", o.name, o.level::text AS level, o.path::text AS path,
       TRUE AS "isSelf",
       (SELECT count(*)::int FROM converts c
         WHERE c.owner_org_unit_id = o.id AND c.status = 'active') AS "directConverts",
       (SELECT count(*)::int FROM converts c2 JOIN org_units o2 ON o2.id = c2.owner_org_unit_id
         WHERE o2.path <@ o.path AND c2.status = 'active') AS "totalConverts",
       (SELECT count(*)::int FROM members m
         WHERE m.org_unit_id = o.id AND m.is_active) AS "directMembers",
       (SELECT count(*)::int FROM members m2 JOIN org_units o3 ON o3.id = m2.org_unit_id
         WHERE o3.path <@ o.path AND m2.is_active) AS "totalMembers"
  FROM org_units o
 WHERE o.id = $1
   AND (EXISTS (SELECT 1 FROM converts c3 WHERE c3.owner_org_unit_id = o.id)
        OR EXISTS (SELECT 1 FROM members m3 WHERE m3.org_unit_id = o.id))
`;

const ROOT_CHILDREN_SQL = `
SELECT o.id AS "unitId", o.name, o.level::text AS level, o.path::text AS path,
       FALSE AS "isSelf",
       (SELECT count(*)::int FROM converts c
         WHERE c.owner_org_unit_id = o.id AND c.status = 'active') AS "directConverts",
       (SELECT count(*)::int FROM converts c2 JOIN org_units o2 ON o2.id = c2.owner_org_unit_id
         WHERE o2.path <@ o.path AND c2.status = 'active') AS "totalConverts",
       (SELECT count(*)::int FROM members m
         WHERE m.org_unit_id = o.id AND m.is_active) AS "directMembers",
       (SELECT count(*)::int FROM members m2 JOIN org_units o3 ON o3.id = m2.org_unit_id
         WHERE o3.path <@ o.path AND m2.is_active) AS "totalMembers"
  FROM org_units o
 WHERE o.level = 'country'
 ORDER BY o.name
`;

const EXPORT_SQL = `
WITH root AS (
  SELECT path FROM org_units
   WHERE ($1::uuid IS NULL AND level = 'country') OR id = $1::uuid
   LIMIT 1
)
SELECT o.id AS "unitId", o.name, o.level::text AS level, o.path::text AS path,
       FALSE AS "isSelf",
       (SELECT count(*)::int FROM converts c
         WHERE c.owner_org_unit_id = o.id AND c.status = 'active') AS "directConverts",
       (SELECT count(*)::int FROM converts c2 JOIN org_units o2 ON o2.id = c2.owner_org_unit_id
         WHERE o2.path <@ o.path AND c2.status = 'active') AS "totalConverts",
       (SELECT count(*)::int FROM members m
         WHERE m.org_unit_id = o.id AND m.is_active) AS "directMembers",
       (SELECT count(*)::int FROM members m2 JOIN org_units o3 ON o3.id = m2.org_unit_id
         WHERE o3.path <@ o.path AND m2.is_active) AS "totalMembers"
  FROM org_units o, root r
 WHERE ($1::uuid IS NULL OR o.path <@ r.path)
   AND ($2::text IS NULL OR o.level::text = $2::text)
 ORDER BY o.path
`;
