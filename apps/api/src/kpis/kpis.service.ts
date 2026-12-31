import {
  BadRequestException,
  ForbiddenException,
  Injectable,
} from '@nestjs/common';
import { DbService, RequestUser } from '../db/db.service';

/**
 * Phase 8.1 — the Directorate's KPI report.
 *
 * The per-unit dashboard (`dashboards.service.ts`) answers "how is my unit doing
 * right now". This answers a different question: **"what did the country do in
 * this quarter"**, for a report that goes to a Directorate meeting and is printed.
 *
 * Three things make that a separate service rather than a flag on the dashboard:
 *
 *  1. **A period.** The dashboard is about today; a report is about a window
 *     (a quarter, a year). Everything here is filtered by `decision_date` and by
 *     activity timestamps, and the window is always returned with the numbers so
 *     a printed page says which window it is.
 *  2. **Roll-ups by country and region**, the two shapes the Directorate asks for.
 *     A non-Admin never receives that global shape: the service scopes the whole
 *     report to the caller's own unit (`scope: 'unit'`) and below, so a region
 *     leader sees their region's quarter, not the church's.
 *  3. **A target and a verdict.** The spec names one number with a target attached
 *     — follow-up completion at 60% or more — so the report says whether each
 *     figure met it rather than leaving a reader to remember which is which.
 *
 * Every figure is one SQL statement over the same tables the lists read, so a
 * report number cannot disagree with the rows behind it. The KPI definitions are
 * in `docs/KPI_DEFINITIONS.md`, and this file is where they are implemented; if
 * the two disagree, the document is wrong and should be corrected in the same
 * commit, because the Directorate quotes the document.
 */

/** The window a report covers. Inclusive of `to`, exclusive of nothing. */
export interface Period {
  /** ISO date, e.g. `2026-01-01`. */
  from: string;
  /** ISO date, e.g. `2026-03-31`. */
  to: string;
  /** A label for a printed cover page: `2026 Q1`, `2026`, `2026-01 to 2026-03`. */
  label: string;
}

export interface KpiTotals {
  /** Tracts shared (a share action, not an open). */
  tractsShared: number;
  /** Tracts opened from a trackable link — the second half of Module A analytics. */
  tractsOpened: number;
  /** Decisions recorded in the period. */
  decisions: number;
  /** Percentage of the period's converts contacted within 24 hours of deciding. */
  contactedWithin24hPct: number;
  /** Done ÷ (done + due) for tasks that fell due in the period. */
  followupCompletionPct: number;
  /** Converts who reached Baptised within six months of deciding. */
  baptisedWithin6MonthsPct: number;
  /** Converts who reached Planted within six months of deciding. */
  plantedWithin6MonthsPct: number;
  /** Active, never contacted, older than a week. A count, not a rate. */
  neglectedConverts: number;
  /** Distinct users who shared a tract or completed a follow-up in the period. */
  activeSoulWinners: number;
  /** Parishes with at least one convert registered in the period. */
  parishesOnboarded: number;
  /** Parishes that exist at all — the denominator for the line above. */
  parishesTotal: number;
  totalConverts: number;
  totalMembers: number;
}

export interface KpiTarget {
  /** The spec's figure, where it names one. Null where the Directorate has none. */
  target: number | null;
  met: boolean | null;
  basis: string;
}

export interface CountryKpi extends KpiTotals {
  countryId: string;
  countryName: string;
  regions: RegionKpi[];
}

export interface RegionKpi extends KpiTotals {
  regionId: string;
  regionName: string;
  /** Province and below, for the drill-down the Directorate asks for. */
  provinces: number;
}

export interface KpiReport {
  period: Period;
  scope: 'global' | 'country' | 'unit';
  countryId: string | null;
  countryName: string | null;
  /** The caller's own unit on a unit-scoped report; null for Admin scopes. */
  unitId: string | null;
  unitName: string | null;
  unitLevel: string | null;
  totals: KpiTotals;
  countries: CountryKpi[];
  targets: Record<string, KpiTarget>;
  generatedAt: string;
}

/**
 * The one target the brief states, and the reason each other figure has none:
 * inventing a target makes a report about the author, not the work.
 */
export const TARGETS: Record<string, { target: number | null; basis: string }> =
  {
    followupCompletionPct: {
      target: 60,
      basis:
        'Master spec, Module C: follow-up completion rate target 60% or more',
    },
    contactedWithin24hPct: {
      target: null,
      basis:
        'No figure in the brief. Reported as a trend; the Directorate sets its own.',
    },
    baptisedWithin6MonthsPct: {
      target: null,
      basis: 'The brief names a six-month window but no percentage.',
    },
    plantedWithin6MonthsPct: {
      target: null,
      basis: 'The brief names a six-month window but no percentage.',
    },
  };

interface Row extends Record<string, unknown> {
  country_id?: string;
  country_name?: string;
  region_id?: string;
  region_name?: string;
  province_count?: string;
}

const num = (value: unknown): number => {
  if (value === null || value === undefined) return 0;
  const parsed = Number(value);
  return Number.isFinite(parsed) ? parsed : 0;
};

/**
 * The KPI query, parameterised by scope.
 *
 * Written as one statement with CTEs rather than a dozen round trips: a report
 * that takes eleven queries can disagree with itself when a convert is added
 * between the third and the fourth. `$1`/`$2` are the period, `$3` is an optional
 * Admin country id, and `$4` is the non-Admin caller's own unit id. RLS narrows
 * everything again to what the caller may see — the explicit scope predicates
 * here are the first line, RLS the second, so the report never widens a user's
 * visibility even if a policy is later loosened.
 *
 * `direct` figures are deliberately absent. The Directorate's report is about
 * results in a country, and "converts head office registered itself" is a detail
 * that produced confusion every time it was printed (D-52's sibling problem).
 * The per-unit dashboard retains direct-vs-total for leaders.
 */
const REPORT_SQL = `
WITH bounds AS (
  SELECT $1::date AS from_date, $2::date AS to_date
), scope_roots AS (
  -- The unit(s) whose cached total columns already roll up the whole scope: the
  -- caller's own unit for a unit report, one country for an Admin country
  -- report, or every country root for a global report. Summing total columns over
  -- every descendant would count the same converts once per ancestor.
  SELECT u.id, u.level, u.path, u.name
    FROM org_units u
   WHERE ($4::uuid IS NOT NULL AND u.id = $4)
      OR ($4::uuid IS NULL AND $3::uuid IS NOT NULL AND u.id = $3)
      OR ($4::uuid IS NULL AND $3::uuid IS NULL AND u.level = 'country')
), scope_units AS (
  -- Every unit whose rows belong to the scope: the roots and all below them.
  SELECT u.id, u.level, u.path, u.name
    FROM org_units u
    JOIN scope_roots r ON u.path <@ r.path
), period_converts AS (
  SELECT c.id, c.decision_date, c.owner_org_unit_id, c.assigned_parish_id, c.stage
    FROM converts c, bounds b
   WHERE c.status = 'active'
     AND c.decision_date >= b.from_date
     AND c.decision_date <= b.to_date
     AND c.owner_org_unit_id IN (SELECT id FROM scope_units)
), s AS (
  -- The per-unit cached statistics for the scope roots only. This is the same
  -- cache the dashboards read, refreshed by triggers, so the report and the screen
  -- agree by construction.
  SELECT su.id, su.level, su.path, st.*
    FROM scope_roots su
    JOIN unit_stats st ON st.unit_id = su.id
)
SELECT
  (SELECT COALESCE(sum(tracts_shared), 0) FROM (
     SELECT count(*)::int AS tracts_shared FROM tract_shares ts, bounds b
      WHERE ts.created_at::date >= b.from_date AND ts.created_at::date <= b.to_date
        AND ts.org_unit_id IN (SELECT id FROM scope_units)
   ) x) AS "tractsShared",
  (SELECT COALESCE(sum(opens), 0) FROM tract_shares ts, bounds b
    WHERE ts.created_at::date >= b.from_date AND ts.created_at::date <= b.to_date
      AND ts.org_unit_id IN (SELECT id FROM scope_units)) AS "tractsOpened",
  (SELECT count(*) FROM period_converts) AS "decisions",
  (SELECT COALESCE(round(100.0 * count(*) FILTER (WHERE EXISTS (
            SELECT 1 FROM followup_logs fl
             WHERE fl.convert_id = pc.id
               -- The decision day, or the day after. Only a *date* is recorded,
               -- so a window of exactly 24h from midnight would quietly demand
               -- same-day contact; the day after is the honest reading of
               -- "within 24 hours" when the time of decision is unknown.
               AND fl.created_at < pc.decision_date::timestamp + interval '2 days'
          ) OR EXISTS (
            SELECT 1 FROM followup_tasks ft
             WHERE ft.convert_id = pc.id AND ft.kind = 'call' AND ft.status = 'done'
               AND ft.completed_at < pc.decision_date::timestamp + interval '2 days'
          )) / NULLIF(count(*), 0))::int, 0)
     FROM period_converts pc) AS "contactedWithin24hPct",
  (SELECT COALESCE(round(100.0 * count(*) FILTER (WHERE ft.status = 'done')
            / NULLIF(count(*), 0))::int, 0)
     FROM followup_tasks ft, bounds b
    WHERE ft.due_at::date >= b.from_date AND ft.due_at::date <= b.to_date
      AND EXISTS (SELECT 1 FROM converts c
                   WHERE c.id = ft.convert_id
                     AND c.owner_org_unit_id IN (SELECT id FROM scope_units))) AS "followupCompletionPct",
  (SELECT COALESCE(round(100.0 * count(DISTINCT sh.convert_id)
            / NULLIF((SELECT count(*) FROM period_converts), 0))::int, 0)
     FROM stage_history sh
    WHERE sh.to_stage = 'Baptised'
      AND sh.convert_id IN (SELECT id FROM period_converts)
      -- Not bounded by the period: for a decision on 28 March the six months
      -- ends in September, so bounding the stage change to the quarter would
      -- undercount every late-quarter convert by construction.
      AND sh.created_at <= (SELECT decision_date FROM converts c2 WHERE c2.id = sh.convert_id)::timestamp + interval '6 months'
  ) AS "baptisedWithin6MonthsPct",
  (SELECT COALESCE(round(100.0 * count(DISTINCT sh.convert_id)
            / NULLIF((SELECT count(*) FROM period_converts), 0))::int, 0)
     FROM stage_history sh
    WHERE sh.to_stage = 'Planted in Parish'
      AND sh.convert_id IN (SELECT id FROM period_converts)
      -- Not bounded by the period: for a decision on 28 March the six months
      -- ends in September, so bounding the stage change to the quarter would
      -- undercount every late-quarter convert by construction.
      AND sh.created_at <= (SELECT decision_date FROM converts c2 WHERE c2.id = sh.convert_id)::timestamp + interval '6 months'
  ) AS "plantedWithin6MonthsPct",
  (SELECT count(*) FROM converts c
    WHERE c.status = 'active'
      AND c.owner_org_unit_id IN (SELECT id FROM scope_units)
      AND c.decision_date < now() - interval '7 days'
      AND NOT EXISTS (SELECT 1 FROM followup_logs fl WHERE fl.convert_id = c.id)
      AND NOT EXISTS (SELECT 1 FROM followup_tasks ft
                       WHERE ft.convert_id = c.id AND ft.status = 'done')) AS "neglectedConverts",
  (SELECT count(DISTINCT u.id) FROM users u, bounds b
    WHERE u.is_active
      AND (
        EXISTS (SELECT 1 FROM tract_shares ts WHERE ts.shared_by_user_id = u.id
                 AND ts.created_at::date >= b.from_date AND ts.created_at::date <= b.to_date
                 AND ts.org_unit_id IN (SELECT id FROM scope_units))
        OR EXISTS (SELECT 1 FROM followup_tasks ft
                    JOIN converts c ON c.id = ft.convert_id
                   WHERE ft.assigned_user_id = u.id
                     AND ft.status = 'done'
                     AND ft.completed_at::date >= b.from_date AND ft.completed_at::date <= b.to_date
                     AND c.owner_org_unit_id IN (SELECT id FROM scope_units))
      )) AS "activeSoulWinners",
  -- A parish "onboarded" in the period means it registered somebody itself. A
  -- convert registered by an area leader is that area's, not a parish's, so this
  -- counts owner units that are parishes — not "the parish a convert was sent to".
  (SELECT count(DISTINCT c.owner_org_unit_id)
     FROM period_converts c
     JOIN org_units u ON u.id = c.owner_org_unit_id AND u.level = 'parish') AS "parishesOnboarded",
  (SELECT count(*) FROM org_units u
    WHERE u.level = 'parish' AND u.is_active
      AND u.id IN (SELECT id FROM scope_units)) AS "parishesTotal",
  (SELECT COALESCE(sum(total_converts), 0) FROM s) AS "totalConverts",
  (SELECT COALESCE(sum(total_members), 0) FROM s) AS "totalMembers"
`;

/** Per country: the same figures, grouped. */
const BY_COUNTRY_SQL = `
WITH bounds AS (SELECT $1::date AS from_date, $2::date AS to_date),
 countries AS (
   -- Admin scopes list countries. A unit-scoped caller gets a row only when
   -- their own unit IS the country; below that, a country total would be a
   -- wider scope than the one they asked for, so the list stays empty and the
   -- report's totals carry their unit's figures.
   SELECT u.id, u.name, u.path FROM org_units u
    WHERE u.level = 'country'
      AND (($4::uuid IS NULL AND ($3::uuid IS NULL OR u.id = $3))
           OR ($4::uuid IS NOT NULL AND u.id = $4))
 )
SELECT co.id AS country_id, co.name AS country_name,
  (SELECT count(*) FROM tract_shares ts, bounds b
    WHERE ts.created_at::date >= b.from_date AND ts.created_at::date <= b.to_date
      AND ts.org_unit_id IN (SELECT id FROM org_units o WHERE o.path <@ co.path)) AS "tractsShared",
  (SELECT COALESCE(sum(ts.opens), 0) FROM tract_shares ts, bounds b
    WHERE ts.created_at::date >= b.from_date AND ts.created_at::date <= b.to_date
      AND ts.org_unit_id IN (SELECT id FROM org_units o WHERE o.path <@ co.path)) AS "tractsOpened",
  (SELECT count(*) FROM converts c, bounds b
    WHERE c.status = 'active' AND c.decision_date >= b.from_date AND c.decision_date <= b.to_date
      AND c.owner_org_unit_id IN (SELECT id FROM org_units o WHERE o.path <@ co.path)) AS "decisions",
  -- The country root's cached totals already include everything below it;
  -- summing every descendant's total columns would count each convert once per
  -- ancestor (the probe fixture makes the difference visible: 10, not 40).
  (SELECT COALESCE(st.total_converts, 0) FROM unit_stats st WHERE st.unit_id = co.id) AS "totalConverts",
  (SELECT COALESCE(st.total_members, 0) FROM unit_stats st WHERE st.unit_id = co.id) AS "totalMembers"
  FROM countries co ORDER BY co.name
`;

/** One row per region, so the Directorate sees which region is behind. */
const BY_REGION_SQL = `
WITH bounds AS (SELECT $1::date AS from_date, $2::date AS to_date)
SELECT r.id AS region_id, r.name AS region_name,
       p.id AS country_id, p.name AS country_name,
  (SELECT count(*) FROM converts c, bounds b
    WHERE c.status = 'active' AND c.decision_date >= b.from_date AND c.decision_date <= b.to_date
      AND c.owner_org_unit_id IN (SELECT id FROM org_units o WHERE o.path <@ r.path)) AS "decisions",
  (SELECT COALESCE(st.total_converts, 0) FROM unit_stats st WHERE st.unit_id = r.id) AS "totalConverts",
  (SELECT COALESCE(st.total_members, 0) FROM unit_stats st WHERE st.unit_id = r.id) AS "totalMembers",
  (SELECT count(*) FROM org_units o WHERE o.level = 'province' AND o.path <@ r.path) AS province_count
  FROM org_units r
  JOIN org_units p ON p.id = r.parent_id AND p.level = 'country'
 WHERE r.level = 'region'
   AND (($4::uuid IS NULL AND ($3::uuid IS NULL OR p.id = $3))
        OR ($4::uuid IS NOT NULL AND (r.id = $4 OR p.id = $4)))
 ORDER BY p.name, r.name
`;

/**
 * What is registered DIRECTLY to a country (owner is the country unit itself,
 * not one of its regions). The country total already contains these; no region
 * row does, so without this line the regions would not add up to the country.
 */
const DIRECT_COUNTRY_SQL = `
WITH bounds AS (SELECT $1::date AS from_date, $2::date AS to_date),
 countries AS (
   SELECT u.id, u.name FROM org_units u
    WHERE u.level = 'country'
      AND (($4::uuid IS NULL AND ($3::uuid IS NULL OR u.id = $3))
           OR ($4::uuid IS NOT NULL AND u.id = $4))
 )
SELECT co.id AS country_id,
  (SELECT count(*) FROM converts c, bounds b
    WHERE c.status = 'active' AND c.decision_date >= b.from_date AND c.decision_date <= b.to_date
      AND c.owner_org_unit_id = co.id) AS "decisions",
  (SELECT count(*) FROM converts c
    WHERE c.status = 'active' AND c.owner_org_unit_id = co.id) AS "totalConverts",
  (SELECT count(*) FROM members m
    WHERE m.is_active AND m.org_unit_id = co.id) AS "totalMembers"
  FROM countries co
`;

@Injectable()
export class KpisService {
  constructor(private readonly db: DbService) {}

  /**
   * The period from a query, with the quarter/year shorthands the Directorate
   * actually uses. Returns a label, because a printed report must say what it
   * covers on the cover page rather than leave a reader to work it out.
   */
  period(query: {
    from?: string;
    to?: string;
    quarter?: string;
    year?: string;
  }): Period {
    const iso = (d: Date): string => d.toISOString().slice(0, 10);

    if (query.quarter) {
      const match = /^(\d{4})-?Q([1-4])$/i.exec(query.quarter.trim());
      if (!match) {
        throw new BadRequestException(
          'quarter must look like 2026-Q1 or 2026Q1',
        );
      }
      const year = Number(match[1]);
      const q = Number(match[2]);
      const startMonth = (q - 1) * 3;
      return {
        from: iso(new Date(Date.UTC(year, startMonth, 1))),
        to: iso(new Date(Date.UTC(year, startMonth + 3, 0))),
        label: `${year} Q${q}`,
      };
    }

    if (query.year) {
      const year = Number(query.year);
      if (!Number.isInteger(year) || year < 2000 || year > 2100) {
        throw new BadRequestException('year must be four digits, e.g. 2026');
      }
      return {
        from: `${year}-01-01`,
        to: `${year}-12-31`,
        label: `${year}`,
      };
    }

    if (!query.from || !query.to) {
      throw new BadRequestException(
        'Give a period: quarter=2026-Q1, year=2026, or both from= and to=',
      );
    }
    const dateRe = /^\d{4}-\d{2}-\d{2}$/;
    if (!dateRe.test(query.from) || !dateRe.test(query.to)) {
      throw new BadRequestException(
        'from and to must be ISO dates (YYYY-MM-DD)',
      );
    }
    if (query.from > query.to) {
      throw new BadRequestException('from must not be after to');
    }
    return {
      from: query.from,
      to: query.to,
      label: `${query.from} to ${query.to}`,
    };
  }

  async report(
    user: RequestUser,
    period: Period,
    countryId?: string,
  ): Promise<KpiReport> {
    // Scope is decided by WHO is asking, not by a query parameter a caller can
    // widen. Admin keeps the Directorate shapes (global, or one country). Every
    // other signed-in user is pinned to their own unit and below: a `countryId`
    // in their request is ignored, because honouring it could only ever widen
    // the report past the unit they lead.
    const isAdmin = user.role === 'ADMIN';
    const unitId = isAdmin ? null : (user.orgUnitId ?? null);
    if (!isAdmin && !unitId) {
      throw new ForbiddenException(
        'This account is not attached to an org unit, so it has no unit KPI report.',
      );
    }
    const effectiveCountryId = isAdmin ? (countryId ?? null) : null;
    const params: Array<string | null> = [
      period.from,
      period.to,
      effectiveCountryId,
      unitId,
    ];

    return this.db.asUser(user.id, async (c) => {
      let unitName: string | null = null;
      let unitLevel: string | null = null;
      if (unitId) {
        const unit = await c.query<{ name: string; level: string }>(
          'SELECT name, level::text AS level FROM org_units WHERE id = $1',
          [unitId],
        );
        if (!unit.rows[0]) {
          throw new ForbiddenException(
            'Your org unit could not be found, so there is no unit KPI report to show.',
          );
        }
        unitName = String(unit.rows[0].name);
        unitLevel = String(unit.rows[0].level);
      }

      const totals = await c.query(REPORT_SQL, params);
      const byCountry = await c.query(BY_COUNTRY_SQL, params);
      const byRegion = await c.query(BY_REGION_SQL, params);
      const direct = await c.query(DIRECT_COUNTRY_SQL, params);
      const directByCountry = new Map<string, Row>(
        direct.rows.map((r) => [String((r as Row).country_id), r as Row]),
      );

      const t = totals.rows[0] as Row;
      const countries: CountryKpi[] = byCountry.rows.map((raw) => {
        const row = raw as Row;
        const regions = byRegion.rows
          .filter((r) => (r as Row).country_id === row.country_id)
          .map((r): RegionKpi => {
            const reg = r as Row;
            return {
              regionId: String(reg.region_id),
              regionName: String(reg.region_name),
              provinces: num(reg.province_count),
              ...this.totalsFrom(reg),
            };
          });
        // The country's own registrations, as one more line, so the regions add
        // up to the country. Counts only: the percentage columns have no meaning
        // for a slice that is not a unit.
        const own = directByCountry.get(String(row.country_id));
        if (own && (num(own.decisions) > 0 || num(own.totalConverts) > 0)) {
          regions.unshift({
            regionId: String(row.country_id),
            // The name is the country's; the screen labels this row itself, in the
            // reader's language, by seeing regionId === countryId.
            regionName: String(row.country_name),
            provinces: 0,
            ...this.totalsFrom({
              decisions: own.decisions,
              totalConverts: own.totalConverts,
              totalMembers: own.totalMembers,
            }),
          });
        }
        return {
          countryId: String(row.country_id),
          countryName: String(row.country_name),
          regions,
          ...this.totalsFrom(row),
        };
      });

      const figure: KpiTotals = this.totalsFrom(t);
      const isCountryUnit = unitLevel === 'country';
      return {
        period,
        scope: isAdmin ? (effectiveCountryId ? 'country' : 'global') : 'unit',
        countryId: isAdmin ? effectiveCountryId : isCountryUnit ? unitId : null,
        countryName: isAdmin
          ? effectiveCountryId
            ? (countries[0]?.countryName ?? null)
            : null
          : isCountryUnit
            ? unitName
            : null,
        unitId: isAdmin ? null : unitId,
        unitName: isAdmin ? null : unitName,
        unitLevel: isAdmin ? null : unitLevel,
        totals: figure,
        countries,
        targets: this.verdicts(figure),
        generatedAt: new Date().toISOString(),
      };
    });
  }

  /**
   * A row of SQL into a [KpiTotals], with a zero for every figure the row does
   * not carry. The by-country and by-region queries are deliberately narrower
   * than the global one (a region's "active soul-winners" is not a number the
   * Directorate asked for), and a missing figure must read as "not reported",
   * which a zero does not do. `undefined` is therefore left undefined for the
   * optional ones — but the interface has them as numbers, so 0 is the honest
   * answer for a roll-up: a region with no rows has none of it.
   */
  private totalsFrom(row: Row): KpiTotals {
    return {
      tractsShared: num(row.tractsShared),
      tractsOpened: num(row.tractsOpened),
      decisions: num(row.decisions),
      contactedWithin24hPct: num(row.contactedWithin24hPct),
      followupCompletionPct: num(row.followupCompletionPct),
      baptisedWithin6MonthsPct: num(row.baptisedWithin6MonthsPct),
      plantedWithin6MonthsPct: num(row.plantedWithin6MonthsPct),
      neglectedConverts: num(row.neglectedConverts),
      activeSoulWinners: num(row.activeSoulWinners),
      parishesOnboarded: num(row.parishesOnboarded),
      parishesTotal: num(row.parishesTotal),
      totalConverts: num(row.totalConverts),
      totalMembers: num(row.totalMembers),
    };
  }

  /** Target, met, and the sentence that justifies the target being what it is. */
  verdicts(totals: KpiTotals): Record<string, KpiTarget> {
    const out: Record<string, KpiTarget> = {};
    for (const [key, spec] of Object.entries(TARGETS)) {
      const value = totals[key as keyof KpiTotals];
      out[key] = {
        target: spec.target,
        met: spec.target === null ? null : value >= spec.target,
        basis: spec.basis,
      };
    }
    return out;
  }

  // ------------------------------------------------------------------ export

  /** What the report covers, in words a forwarded file can carry on its face. */
  private scopeLabel(report: KpiReport): string {
    if (report.unitId) {
      const name = report.unitName ?? report.unitId;
      return report.unitLevel
        ? `own unit: ${name} (${report.unitLevel}) and below`
        : `own unit: ${name} and below`;
    }
    return report.countryName ?? 'all countries (global)';
  }

  /** A CSV of the country/region table, for a Directorate pack. */
  toCsv(report: KpiReport): string {
    const rows: string[][] = [
      [
        'Country',
        'Region',
        'Decisions',
        'Total converts',
        'Total members',
        'Provinces',
      ],
    ];
    for (const country of report.countries) {
      rows.push([
        country.countryName,
        '(country total)',
        String(country.decisions),
        String(country.totalConverts),
        String(country.totalMembers),
        '',
      ]);
      for (const region of country.regions) {
        rows.push([
          country.countryName,
          region.regionName,
          String(region.decisions),
          String(region.totalConverts),
          String(region.totalMembers),
          String(region.provinces),
        ]);
      }
    }
    // A unit report below country level has no country rows to print; without
    // this row the download would be a header over nothing, with the real
    // figures only in the comment lines. The totals row is the report.
    if (report.unitId && report.countries.length === 0) {
      rows.push([
        report.unitName ?? report.unitId,
        '(unit total)',
        String(report.totals.decisions),
        String(report.totals.totalConverts),
        String(report.totals.totalMembers),
        '',
      ]);
    }
    const head = [
      `# Go-Ye KPI report — ${report.period.label}`,
      `# ${report.period.from} to ${report.period.to}; generated ${report.generatedAt}`,
      `# Scope: ${this.scopeLabel(report)}`,
      `# Follow-up completion target: ${TARGETS.followupCompletionPct.target}% ` +
        `(actual ${report.totals.followupCompletionPct}%)`,
    ];
    return [...head, ...rows.map((r) => r.map(escapeCsv).join(','))].join('\n');
  }

  /** SpreadsheetML 2003, the same choice as the dashboard export (D-20). */
  toSpreadsheetXml(report: KpiReport): string {
    const header = [
      'Country',
      'Region',
      'Decisions',
      'Total converts',
      'Total members',
      'Provinces',
    ];
    const cells = (values: Array<string | number>): string =>
      values
        .map((v) =>
          typeof v === 'number'
            ? `<Cell><Data ss:Type="Number">${v}</Data></Cell>`
            : `<Cell><Data ss:Type="String">${escapeXml(String(v))}</Data></Cell>`,
        )
        .join('');

    const body: string[] = [];
    if (report.unitId && report.countries.length === 0) {
      body.push(
        `<Row>${cells([
          report.unitName ?? report.unitId,
          '(unit total)',
          report.totals.decisions,
          report.totals.totalConverts,
          report.totals.totalMembers,
          '',
        ])}</Row>`,
      );
    }
    for (const country of report.countries) {
      body.push(
        `<Row>${cells([
          country.countryName,
          '(country total)',
          country.decisions,
          country.totalConverts,
          country.totalMembers,
          '',
        ])}</Row>`,
      );
      for (const region of country.regions) {
        body.push(
          `<Row>${cells([
            country.countryName,
            region.regionName,
            region.decisions,
            region.totalConverts,
            region.totalMembers,
            region.provinces,
          ])}</Row>`,
        );
      }
    }
    return `<?xml version="1.0"?>
<Workbook xmlns="urn:schemas-microsoft-com:office:spreadsheet"
 xmlns:ss="urn:schemas-microsoft-com:office:spreadsheet">
 <Worksheet ss:Name="KPI ${escapeXml(report.period.label)}">
  <Table>
   <Row>${cells(header)}</Row>
   ${body.join('\n   ')}
  </Table>
 </Worksheet>
</Workbook>`;
  }
}

function escapeCsv(value: string): string {
  return /[",\n]/.test(value) ? `"${value.replace(/"/g, '""')}"` : value;
}

function escapeXml(value: string): string {
  return value
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;');
}
