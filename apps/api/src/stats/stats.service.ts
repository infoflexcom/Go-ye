import { Injectable, NotFoundException } from '@nestjs/common';
import { DbService, RequestUser } from '../db/db.service';

export interface UnitStats {
  unitId: string;
  level: string;
  name: string;
  path: string;
  directConverts: number;
  totalConverts: number;
  directMembers: number;
  totalMembers: number;
  byStage: Record<string, number>;
}

/**
 * Every number here is computed from converts/members with the same `path <@`
 * rule as the RLS policies, so a dashboard can never disagree with what the
 * list endpoints return. unit_stats is only used as a cross-check.
 */
const STATS_SQL = `
  WITH target AS (SELECT id, level, name, path FROM org_units WHERE id = $1),
  subtree AS (
    SELECT o.id FROM org_units o, target t WHERE o.path <@ t.path
  )
  SELECT t.id AS "unitId",
         t.level::text AS level,
         t.name,
         t.path::text AS path,
         (SELECT count(*)::int FROM converts WHERE owner_org_unit_id = t.id AND status = 'active')
           AS "directConverts",
         (SELECT count(*)::int FROM converts
           WHERE owner_org_unit_id IN (SELECT id FROM subtree) AND status = 'active')
           AS "totalConverts",
         (SELECT count(*)::int FROM members WHERE org_unit_id = t.id AND is_active)
           AS "directMembers",
         (SELECT count(*)::int FROM members
           WHERE org_unit_id IN (SELECT id FROM subtree) AND is_active)
           AS "totalMembers",
         COALESCE((
           SELECT jsonb_object_agg(stage, n) FROM (
             SELECT stage::text AS stage, count(*)::int AS n
               FROM converts
              WHERE owner_org_unit_id IN (SELECT id FROM subtree) AND status = 'active'
              GROUP BY stage
           ) s
         ), '{}'::jsonb) AS "byStage"
    FROM target t
`;

const COUNTRIES_SQL = `
  WITH country AS (SELECT id, name, path FROM org_units WHERE level = 'country' ORDER BY name)
  SELECT co.id AS "countryId", co.name,
         (SELECT count(*)::int FROM converts
           WHERE owner_org_unit_id = co.id AND status = 'active') AS "directConverts",
         (SELECT count(*)::int FROM converts c2
            JOIN org_units o2 ON o2.id = c2.owner_org_unit_id
           WHERE o2.path <@ co.path AND c2.status = 'active') AS "totalConverts",
         (SELECT count(*)::int FROM members m
            JOIN org_units o3 ON o3.id = m.org_unit_id
           WHERE o3.path <@ co.path AND m.is_active) AS "totalMembers",
         (SELECT count(*)::int FROM members m2
           WHERE m2.org_unit_id = co.id AND m2.is_active) AS "directMembers",
         (SELECT count(*)::int FROM org_units o4 WHERE o4.path <@ co.path AND o4.level = 'region')
           AS "regionCount"
    FROM country co
`;

@Injectable()
export class StatsService {
  constructor(private readonly db: DbService) {}

  /** GET /stats/unit/:id — direct + subtree for any unit in scope. */
  async forUnit(user: RequestUser, unitId: string): Promise<UnitStats> {
    return this.db.asUser(user.id, async (c) => {
      const res = await c.query<UnitStats>(STATS_SQL, [unitId]);
      if (!res.rows[0])
        throw new NotFoundException('Unit not found, or not in your scope.');
      return res.rows[0];
    });
  }

  /** GET /stats/me — the caller's own unit. Admin gets the global picture. */
  async forMe(user: RequestUser) {
    if (user.role === 'ADMIN' || !user.orgUnitId) {
      return this.globalSummary(user);
    }
    return this.forUnit(user, user.orgUnitId);
  }

  /** GET /admin/countries — each country with its own totals. */
  async countries(user: RequestUser) {
    return this.db.asUser(user.id, async (c) => {
      const res = await c.query(COUNTRIES_SQL);
      return res.rows;
    });
  }

  /**
   * GET /admin/countries/:id/regions — totals per region under one country,
   * plus the country's own DIRECT converts (registered at country level).
   */
  async regionsOfCountry(user: RequestUser, countryId: string) {
    return this.db.asUser(user.id, async (c) => {
      const country = await c.query<{ id: string; name: string; path: string }>(
        "SELECT id, name, path::text AS path FROM org_units WHERE id = $1 AND level = 'country'",
        [countryId],
      );
      if (!country.rows[0]) throw new NotFoundException('Country not found.');

      const regions = await c.query(
        `SELECT r.id AS "regionId", r.name,
                (SELECT count(*)::int FROM converts WHERE owner_org_unit_id = r.id AND status = 'active')
                  AS "directConverts",
                (SELECT count(*)::int FROM converts c2 JOIN org_units o2 ON o2.id = c2.owner_org_unit_id
                  WHERE o2.path <@ r.path AND c2.status = 'active') AS "totalConverts",
                (SELECT count(*)::int FROM members m JOIN org_units o3 ON o3.id = m.org_unit_id
                  WHERE o3.path <@ r.path AND m.is_active) AS "totalMembers",
                (SELECT count(*)::int FROM org_units o4
                  WHERE o4.path <@ r.path AND o4.parent_id = r.id) AS "provinceCount"
           FROM org_units r
          WHERE r.parent_id = $1 AND r.level = 'region'
          ORDER BY r.name`,
        [countryId],
      );

      const totals = await c.query(
        `SELECT (SELECT count(*)::int FROM converts WHERE owner_org_unit_id = $1 AND status = 'active')
                  AS "directConverts",
                (SELECT count(*)::int FROM converts c2 JOIN org_units o2 ON o2.id = c2.owner_org_unit_id
                  WHERE o2.path <@ $2::ltree AND c2.status = 'active') AS "totalConverts",
                (SELECT count(*)::int FROM members m JOIN org_units o3 ON o3.id = m.org_unit_id
                  WHERE o3.path <@ $2::ltree AND m.is_active) AS "totalMembers"`,
        [countryId, country.rows[0].path],
      );

      // The country row carries its own totals so a drill-down screen has the
      // per-country figure without a second request (spec 2.4).
      const countryTotals = {
        id: country.rows[0].id,
        name: country.rows[0].name,
        ...totals.rows[0],
      };

      return {
        country: countryTotals,
        regions: regions.rows,
        totals: totals.rows[0],
      };
    });
  }

  /** GET /admin/summary — per-country totals plus the global grand total. */
  async globalSummary(user: RequestUser) {
    return this.db.asUser(user.id, async (c) => {
      // In one transaction: calling countries() here would nest transactions.
      const countries = (await c.query(COUNTRIES_SQL)).rows;

      const grand = await c.query(
        `SELECT (SELECT count(*)::int FROM converts WHERE status = 'active') AS "totalConverts",
                (SELECT count(*)::int FROM members WHERE is_active) AS "totalMembers",
                (SELECT count(*)::int FROM org_units) AS "totalUnits",
                (SELECT count(*)::int FROM users WHERE is_active) AS "totalUsers",
                (SELECT count(*)::int FROM converts
                  WHERE status = 'active' AND created_at > now() - interval '7 days') AS "convertsThisWeek"`,
      );

      const byStage = await c.query<{ stage: string; n: number }>(
        `SELECT stage::text AS stage, count(*)::int AS n
           FROM converts WHERE status = 'active' GROUP BY stage ORDER BY stage`,
      );

      // Region totals across the whole church, for the global chart.
      const regions = await c.query(
        `SELECT r.id AS "regionId", r.name,
                co.name AS "countryName",
                (SELECT count(*)::int FROM converts c2 JOIN org_units o2 ON o2.id = c2.owner_org_unit_id
                  WHERE o2.path <@ r.path AND c2.status = 'active') AS "totalConverts"
           FROM org_units r
           JOIN org_units co ON co.id = r.parent_id
          WHERE r.level = 'region'
          ORDER BY co.name, r.name`,
      );

      return {
        countries,
        regions: regions.rows,
        // rows, not the pg QueryResult: shipping the driver object put
        // `command`/`fields`/`_types` on the wire.
        byStage: byStage.rows.map((r) => ({ stage: r.stage, count: r.n })),
        ...grand.rows[0],
      };
    });
  }

  /**
   * Consistency probe used by the hierarchy test suite (and the dashboard's
   * "refreshed" tooltip): live counts vs the unit_stats cache.
   */
  async verifyCache(user: RequestUser, unitId: string) {
    return this.db.asUser(user.id, async (c) => {
      const live = await c.query<UnitStats>(STATS_SQL, [unitId]);
      const cached = await c.query(
        `SELECT direct_converts AS "directConverts", total_converts AS "totalConverts",
                direct_members AS "directMembers", total_members AS "totalMembers"
           FROM unit_stats WHERE unit_id = $1`,
        [unitId],
      );
      return { live: live.rows[0], cached: cached.rows[0] ?? null };
    });
  }
}
