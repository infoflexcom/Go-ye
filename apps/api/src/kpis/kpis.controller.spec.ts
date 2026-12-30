/**
 * The export endpoint's format switch (A-29 withdrawn).
 *
 * `kpi-pdf.spec.ts` proves the document is a real PDF with the right figures. This
 * proves the *endpoint* chooses it — the part that can be wrong while the renderer
 * is perfect: a `format=pdf` that falls through to the CSV branch returns 200 with
 * CSV bytes and a CSV filename, and the only person who finds out is the one who
 * opens it.
 *
 * The response object is a minimal stand-in for Express's `Response`: the harness
 * records the status, headers and body, which is all the controller touches.
 */
import { Writable } from 'node:stream';

import { KpisController } from './kpis.controller';
import type { KpiReport } from './kpis.service';

const REPORT: KpiReport = {
  period: { from: '2026-01-01', to: '2026-03-31', label: '2026 Q1' },
  scope: 'global',
  countryId: null,
  countryName: null,
  unitId: null,
  unitName: null,
  unitLevel: null,
  totals: {
    tractsShared: 40,
    tractsOpened: 12,
    decisions: 16,
    contactedWithin24hPct: 38,
    followupCompletionPct: 75,
    baptisedWithin6MonthsPct: 15,
    plantedWithin6MonthsPct: 8,
    neglectedConverts: 0,
    activeSoulWinners: 1,
    parishesOnboarded: 2,
    parishesTotal: 2,
    totalConverts: 16,
    totalMembers: 18,
  },
  countries: [],
  targets: {
    followupCompletionPct: { target: 60, met: true, basis: 'brief' },
    contactedWithin24hPct: { target: null, met: null, basis: 'brief' },
    baptisedWithin6MonthsPct: { target: null, met: null, basis: 'brief' },
    plantedWithin6MonthsPct: { target: null, met: null, basis: 'brief' },
  } as KpiReport['targets'],
  generatedAt: '2026-04-01T09:00:00.000Z',
};

/**
 * A real `Writable`, not an object with a `pipe` stub.
 *
 * `doc.pipe(res)` calls `res.write` on every chunk. A stand-in whose `write` is
 * missing does not fail a test — it throws inside a stream `data` handler, which is
 * an uncaught exception that kills the Jest worker. The first version of this file
 * did exactly that and reported "0 tests". Extending `Writable` means the response
 * behaves like the thing it stands in for.
 */
class FakeResponse extends Writable {
  statusCode?: number;
  readonly headers: Record<string, string> = {};
  body?: unknown;
  readonly chunks: Buffer[] = [];

  constructor() {
    super();
    // Collect bytes without writing them anywhere.
    this.on('data', () => undefined);
  }

  override _write(
    chunk: Buffer,
    _enc: BufferEncoding,
    done: (error?: Error | null) => void,
  ): void {
    this.chunks.push(Buffer.from(chunk));
    done();
  }

  status(code: number): this {
    this.statusCode = code;
    return this;
  }

  setHeader(k: string, v: string): this {
    this.headers[k.toLowerCase()] = v;
    return this;
  }

  send(body: unknown): this {
    this.body = body;
    return this;
  }
}

function fakeRes(): FakeResponse {
  return new FakeResponse();
}

const service = {
  period: () => REPORT.period,
  report: async () => REPORT,
  toCsv: () => 'Country,Region\nNigeria,(total)\n',
  toSpreadsheetXml: () => '<?xml version="1.0"?><Workbook/>',
} as unknown as ConstructorParameters<typeof KpisController>[0];

const REQ = { user: { id: 'u-1', role: 'ADMIN' } } as never;

function controller(): KpisController {
  return new KpisController(service);
}

describe('KPI export formats', () => {
  it('CSV by default', async () => {
    const res = fakeRes();
    await controller().export(REQ, {} as never, res as never);
    expect(res.statusCode).toBe(200);
    expect(res.headers['content-type']).toContain('text/csv');
    expect(res.headers['content-disposition']).toContain('.csv');
    expect(res.body).toContain('Nigeria');
  });

  it('the spreadsheet format keeps its own extension and mime type', async () => {
    const res = fakeRes();
    await controller().export(REQ, { format: 'xlsx' } as never, res as never);
    expect(res.headers['content-type']).toContain('vnd.ms-excel');
    // `.xls`, not `.xlsx`: the file is SpreadsheetML 2003 (D-20), and a name that
    // says xlsx makes Excel open it with a warning.
    expect(res.headers['content-disposition']).toContain('.xls"');
  });

  it('PDF streams a PDF, not the CSV branch', async () => {
    const res = fakeRes();
    await controller().export(REQ, { format: 'pdf' } as never, res as never);
    expect(res.statusCode).toBe(200);
    expect(res.headers['content-type']).toBe('application/pdf');
    expect(res.headers['content-disposition']).toContain('.pdf');
    // It must not take the `send()` path, which is how a PDF would arrive as a CSV
    // string under a PDF filename.
    expect(res.body).toBeUndefined();
  });

  it('names the file after the period, not the request', async () => {
    const res = fakeRes();
    await controller().export(REQ, { format: 'pdf' } as never, res as never);
    expect(res.headers['content-disposition']).toContain('2026-Q1');
  });
});
