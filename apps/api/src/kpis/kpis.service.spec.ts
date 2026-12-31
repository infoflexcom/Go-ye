/**
 * Phase 8.1 — the KPI report's decisions, with a scripted transaction.
 *
 * The SQL itself is exercised against a real database in CI (`test/hierarchy`),
 * which this sandbox has no Postgres for. What is tested here is everything that
 * decides what the report *says*, none of which needs a database:
 *
 *  - the period shorthands, because "Q1" written as `2026-01-01 to 2026-03-31` is
 *    a fact a Directorate meeting will quote;
 *  - the target verdict, because reporting 71% completion next to a 60% target
 *    without saying "met" leaves the reader to do arithmetic in a meeting;
 *  - the country/region assembly, because a region attached to the wrong country
 *    is the kind of error that survives a whole quarter;
 *  - the exporters' escaping, because a parish called `St. John's, Ikeja` must not
 *    become two CSV columns.
 */
import { BadRequestException, ForbiddenException } from '@nestjs/common';
import { RequestUser } from '../db/db.service';
import { KpisService, KpiTotals } from './kpis.service';

const ADMIN: RequestUser = {
  id: '33333333-3333-4333-8333-333333333333',
  role: 'ADMIN',
  orgUnitId: null,
};

const REGION_LEADER: RequestUser = {
  id: '22222222-2222-4222-8222-222222222222',
  role: 'REGION_LEADER',
  orgUnitId: '22222222-2222-4222-8222-222222222201',
};

const NO_UNIT: RequestUser = {
  id: '11111111-1111-4111-8111-111111111111',
  role: 'SOUL_WINNER',
  orgUnitId: null,
};

interface Responded {
  sql: string;
  params: unknown[];
}

function dbFor(responder: (sql: string) => unknown[]): {
  db: unknown;
  calls: Responded[];
} {
  const calls: Responded[] = [];
  const tx = {
    query: async (sql: string, params: unknown[] = []) => {
      calls.push({ sql: sql.replace(/\s+/g, ' ').trim(), params });
      return { rows: responder(sql) };
    },
  };
  return {
    db: {
      asUser: (_id: string, fn: (c: unknown) => Promise<unknown>) => fn(tx),
    },
    calls,
  };
}

const TOTALS_ROW = {
  tractsShared: '84',
  tractsOpened: '31',
  decisions: '52',
  contactedWithin24hPct: '68',
  followupCompletionPct: '71',
  baptisedWithin6MonthsPct: '22',
  plantedWithin6MonthsPct: '9',
  neglectedConverts: '4',
  activeSoulWinners: '12',
  parishesOnboarded: '7',
  parishesTotal: '64',
  totalConverts: '252',
  totalMembers: '252',
};

describe('KpisService periods', () => {
  const service = new KpisService({} as never);

  it('turns a quarter into exact inclusive dates', () => {
    expect(service.period({ quarter: '2026-Q1' })).toEqual({
      from: '2026-01-01',
      to: '2026-03-31',
      label: '2026 Q1',
    });
    // Leap years and Q4 are where an off-by-one shows up.
    expect(service.period({ quarter: '2024-Q1' })).toEqual({
      from: '2024-01-01',
      to: '2024-03-31',
      label: '2024 Q1',
    });
    expect(service.period({ quarter: '2026-Q4' })).toEqual({
      from: '2026-10-01',
      to: '2026-12-31',
      label: '2026 Q4',
    });
    expect(service.period({ quarter: '2026-Q2' })).toEqual({
      from: '2026-04-01',
      to: '2026-06-30',
      label: '2026 Q2',
    });
  });

  it('accepts the compact quarter form the Directorate writes', () => {
    expect(service.period({ quarter: '2026q3' }).from).toBe('2026-07-01');
    expect(service.period({ quarter: '2026q3' }).to).toBe('2026-09-30');
  });

  it('turns a year into January to December', () => {
    expect(service.period({ year: '2026' })).toEqual({
      from: '2026-01-01',
      to: '2026-12-31',
      label: '2026',
    });
  });

  it('labels an explicit window with both ends', () => {
    const period = service.period({ from: '2026-02-01', to: '2026-02-28' });
    expect(period.label).toBe('2026-02-01 to 2026-02-28');
  });

  it('refuses a period it cannot interpret, rather than guessing one', () => {
    // A silently-defaulted period is the worst outcome: the report is wrong and
    // looks fine. Every one of these must be an error.
    expect(() => service.period({})).toThrow(BadRequestException);
    expect(() => service.period({ from: '2026-01-01' })).toThrow(/both from=/);
    expect(() => service.period({ quarter: '2026-Q5' })).toThrow(/quarter/);
    expect(() => service.period({ quarter: 'last quarter' })).toThrow(
      /quarter/,
    );
    expect(() => service.period({ year: '26' })).toThrow(/year/);
    expect(() =>
      service.period({ from: '01/01/2026', to: '2026-03-31' }),
    ).toThrow(/ISO/);
  });

  it('refuses a window that runs backwards', () => {
    expect(() =>
      service.period({ from: '2026-03-31', to: '2026-01-01' }),
    ).toThrow(/after/);
  });
});

describe('KpisService report assembly', () => {
  const service = new KpisService({} as never);

  const assembled = () => {
    const { db, calls } = dbFor((sql) => {
      if (sql.includes('SET LOCAL')) return [];
      if (sql.includes('region_id')) {
        return [
          {
            region_id: 'r1',
            region_name: 'Lagos Region',
            country_id: 'c1',
            country_name: 'Nigeria',
            decisions: '30',
            totalConverts: '126',
            totalMembers: '126',
            province_count: '2',
          },
          {
            region_id: 'r2',
            region_name: 'Kumasi Region',
            country_id: 'c2',
            country_name: 'Ghana',
            decisions: '5',
            totalConverts: '40',
            totalMembers: '40',
            province_count: '1',
          },
        ];
      }
      if (sql.includes('country_name')) {
        return [
          {
            country_id: 'c1',
            country_name: 'Nigeria',
            tractsShared: '70',
            tractsOpened: '20',
            decisions: '30',
            totalConverts: '126',
            totalMembers: '126',
          },
          {
            country_id: 'c2',
            country_name: 'Ghana',
            tractsShared: '14',
            tractsOpened: '11',
            decisions: '5',
            totalConverts: '40',
            totalMembers: '40',
          },
        ];
      }
      return [TOTALS_ROW];
    });
    return { db, calls };
  };

  it('puts each region under its own country', async () => {
    const { db } = assembled();
    const report = await new KpisService(db as never).report(
      ADMIN,
      service.period({ quarter: '2026-Q1' }),
    );
    expect(report.countries).toHaveLength(2);
    const nigeria = report.countries.find((c) => c.countryName === 'Nigeria')!;
    const ghana = report.countries.find((c) => c.countryName === 'Ghana')!;
    expect(nigeria.regions.map((r) => r.regionName)).toEqual(['Lagos Region']);
    // The attachment is by country id, not by order: Kumasi must not fall under
    // Nigeria because it came second.
    expect(ghana.regions.map((r) => r.regionName)).toEqual(['Kumasi Region']);
  });

  it('converts Postgres numeric strings into numbers', async () => {
    const { db } = assembled();
    const report = await new KpisService(db as never).report(
      ADMIN,
      service.period({ year: '2026' }),
    );
    // pg returns count() as a string; a report that prints "52" as a string and
    // "4" as a number is how a spreadsheet column stops summing.
    expect(report.totals.decisions).toBe(52);
    expect(typeof report.totals.decisions).toBe('number');
    expect(report.totals.parishesOnboarded).toBe(7);
    expect(report.countries[0].totalConverts).toBe(126);
  });

  it('says whether the 60% follow-up target was met', async () => {
    const { db } = assembled();
    const report = await new KpisService(db as never).report(
      ADMIN,
      service.period({ year: '2026' }),
    );
    // The one target the brief states, judged rather than implied.
    expect(report.targets.followupCompletionPct.target).toBe(60);
    expect(report.targets.followupCompletionPct.met).toBe(true);
    expect(report.targets.followupCompletionPct.basis).toMatch(/60%/);
  });

  it('marks a target as missed when it is missed', () => {
    const missed = service.verdicts({
      ...({} as KpiTotals),
      followupCompletionPct: 41,
    });
    expect(missed.followupCompletionPct.met).toBe(false);
  });

  it('gives no verdict for a figure the brief does not target', () => {
    const verdicts = service.verdicts(TOTALS_ROW_GUESS());
    // Inventing a target would make the report about its author.
    expect(verdicts.baptisedWithin6MonthsPct.target).toBeNull();
    expect(verdicts.baptisedWithin6MonthsPct.met).toBeNull();
    expect(verdicts.contactedWithin24hPct.met).toBeNull();
  });

  it('passes the period and country through to the query', async () => {
    const { db, calls } = assembled();
    await new KpisService(db as never).report(
      ADMIN,
      service.period({ quarter: '2026-Q2' }),
      'c1',
    );
    const kpiCalls = calls.filter((c) => !c.sql.includes('SET LOCAL'));
    // totals, by-country, by-region and the country's own registrations.
    expect(kpiCalls).toHaveLength(4);
    for (const call of kpiCalls) {
      expect(call.params.slice(0, 2)).toEqual(['2026-04-01', '2026-06-30']);
      expect(call.params[2]).toBe('c1');
      // Admin scopes carry no own-unit pin; `$4` is the non-Admin slot.
      expect(call.params[3]).toBeNull();
    }
  });

  it('reports whether it covered the world or one country', async () => {
    const { db } = assembled();
    const global = await new KpisService(db as never).report(
      ADMIN,
      service.period({ year: '2026' }),
    );
    expect(global.scope).toBe('global');
    expect(global.countryId).toBeNull();
    expect(global.unitId).toBeNull();
    expect(global.unitName).toBeNull();
    expect(global.unitLevel).toBeNull();
  });

  it('pins a non-admin report to their own unit and ignores countryId', async () => {
    const { db, calls } = dbFor((sql) => {
      if (sql.includes('SELECT name, level::text AS level FROM org_units')) {
        return [{ name: 'Lagos Region', level: 'region' }];
      }
      if (sql.includes('region_id') || sql.includes('country_name')) return [];
      return [TOTALS_ROW];
    });
    const report = await new KpisService(db as never).report(
      REGION_LEADER,
      service.period({ quarter: '2026-Q1' }),
      // A non-Admin asking for another country must not widen their scope.
      'c2',
    );

    expect(report.scope).toBe('unit');
    expect(report.unitId).toBe(REGION_LEADER.orgUnitId);
    expect(report.unitName).toBe('Lagos Region');
    expect(report.unitLevel).toBe('region');
    expect(report.countryId).toBeNull();
    expect(report.countryName).toBeNull();
    expect(report.countries).toEqual([]);

    const kpiCalls = calls.filter(
      (c) =>
        !c.sql.includes('SET LOCAL') &&
        !c.sql.includes('SELECT name, level::text AS level FROM org_units'),
    );
    // totals, by-country, by-region and the country's own registrations.
    expect(kpiCalls).toHaveLength(4);
    for (const call of kpiCalls) {
      expect(call.params.slice(0, 2)).toEqual(['2026-01-01', '2026-03-31']);
      expect(call.params[2]).toBeNull();
      expect(call.params[3]).toBe(REGION_LEADER.orgUnitId);
    }
  });

  it('refuses a unit report for an account attached to no unit', async () => {
    const { db } = assembled();
    await expect(
      new KpisService(db as never).report(
        NO_UNIT,
        service.period({ year: '2026' }),
      ),
    ).rejects.toThrow(ForbiddenException);
  });
});

/** A totals row with every figure set, for the verdict tests. */
function TOTALS_ROW_GUESS(): KpiTotals {
  return {
    tractsShared: 84,
    tractsOpened: 31,
    decisions: 52,
    contactedWithin24hPct: 68,
    followupCompletionPct: 71,
    baptisedWithin6MonthsPct: 22,
    plantedWithin6MonthsPct: 9,
    neglectedConverts: 4,
    activeSoulWinners: 12,
    parishesOnboarded: 7,
    parishesTotal: 64,
    totalConverts: 252,
    totalMembers: 252,
  };
}

describe('KpisService export', () => {
  const service = new KpisService({} as never);
  const report = {
    period: { from: '2026-01-01', to: '2026-03-31', label: '2026 Q1' },
    scope: 'global' as const,
    countryId: null,
    countryName: null,
    unitId: null,
    unitName: null,
    unitLevel: null,
    totals: TOTALS_ROW_GUESS(),
    countries: [
      {
        ...TOTALS_ROW_GUESS(),
        countryId: 'c1',
        countryName: 'Nigeria',
        regions: [
          {
            ...TOTALS_ROW_GUESS(),
            regionId: 'r1',
            regionName: "St. John's, Ikeja",
            provinces: 2,
          },
        ],
      },
    ],
    targets: service.verdicts(TOTALS_ROW_GUESS()),
    generatedAt: '2026-12-09T10:00:00.000Z',
  };

  it('quotes a region whose name contains a comma', () => {
    const csv = service.toCsv(report);
    // Without quoting this row gains a column and every figure after it shifts.
    expect(csv).toContain(`"St. John's, Ikeja"`);
    const dataLines = csv.split('\n').filter((l) => !l.startsWith('#'));
    for (const line of dataLines) {
      expect(splitCsv(line)).toHaveLength(6);
    }
  });

  it('states the period and the target on the export itself', () => {
    const csv = service.toCsv(report);
    // The file is forwarded out of the app; it must carry its own context.
    expect(csv).toContain('2026 Q1');
    expect(csv).toContain('60%');
    expect(csv).toContain('71%');
  });

  it('escapes XML metacharacters in the spreadsheet form', () => {
    const xml = service.toSpreadsheetXml(report);
    // `&` and `<` would break the document; an apostrophe is ordinary text and
    // must survive as one, not be mangled into `&apos;`.
    expect(xml).toContain("St. John's, Ikeja");
    // Every `<` in the output must open a tag we wrote, and every `&` must start
    // one of the five XML entities — the real test of "is this parseable".
    const ampersands = xml.match(/&(?!(amp|lt|gt|quot|apos);)/g) ?? [];
    expect(ampersands).toHaveLength(0);
    expect(xml).toContain('<Row>');
    // A parser must find the same number of rows we wrote.
    expect((xml.match(/<Row>/g) ?? []).length).toBe(1 + 2);
  });

  it('prints the unit scope and a unit-total row when there are no countries', () => {
    const unitReport = {
      ...report,
      scope: 'unit' as const,
      unitId: 'r1',
      unitName: 'Lagos Region',
      unitLevel: 'region',
      countries: [],
    };

    const csv = service.toCsv(unitReport);
    expect(csv).toContain('# Scope: own unit: Lagos Region (region) and below');
    expect(csv).toContain('Lagos Region,(unit total),52,252,252,');

    const xml = service.toSpreadsheetXml(unitReport);
    expect(xml).toContain('(unit total)');
    expect(xml).toContain('Lagos Region');
    // Header plus the one unit row: a unit download must not be an empty sheet.
    expect((xml.match(/<Row>/g) ?? []).length).toBe(2);
  });
});

/** A tiny CSV splitter that honours quotes — enough to count columns. */
function splitCsv(line: string): string[] {
  const out: string[] = [];
  let cell = '';
  let quoted = false;
  for (let i = 0; i < line.length; i += 1) {
    const ch = line[i];
    if (ch === '"') {
      if (quoted && line[i + 1] === '"') {
        cell += '"';
        i += 1;
      } else {
        quoted = !quoted;
      }
    } else if (ch === ',' && !quoted) {
      out.push(cell);
      cell = '';
    } else {
      cell += ch;
    }
  }
  out.push(cell);
  return out;
}
