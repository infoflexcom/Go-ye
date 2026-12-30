/**
 * The PDF export (A-29, withdrawn).
 *
 * A-29 said PDF was absent because the build could not fetch a generation library.
 * That stopped being true, so the assumption is withdrawn rather than left standing —
 * but a PDF is the one export nobody can eyeball in a test, so these assertions are
 * about the three things that actually go wrong with generated documents:
 *
 *   1. **It is not a PDF.** A stream that failed half-way still returns 200 and a
 *      content-type. The `%PDF-` magic and the `%%EOF` trailer are the only honest
 *      evidence the document completed.
 *   2. **It is empty.** A four-page layout bug can produce a valid file with no text.
 *      The content stream is compressed, so this inflates it and looks for the
 *      figures.
 *   3. **It says the wrong thing.** The 60% target is the one number the brief
 *      states; a report that prints "55%" and leaves the reader to remember 60 lets a
 *      miss look like a pass. Both directions are asserted.
 *
 * What it does NOT prove: that the PDF *looks* right. Nobody can assert that in Jest.
 * `docs/PHASE_8_VERIFICATION.md` says so rather than implying this test covers it.
 */
import { inflateSync } from 'node:zlib';
import { renderKpiReportPdf } from '../kpis/kpi-pdf';
import type { KpiReport } from '../kpis/kpis.service';

const baseReport = (over: Partial<KpiReport['totals']> = {}): KpiReport => {
  const totals: KpiReport['totals'] = {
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
    ...over,
  };
  return {
    period: {
      from: '2026-01-01',
      to: '2026-03-31',
      label: '2026 Q1',
    },
    scope: 'global',
    countryId: null,
    countryName: null,
    unitId: null,
    unitName: null,
    unitLevel: null,
    totals,
    countries: [
      {
        ...totals,
        countryId: 'c-ng',
        countryName: 'Nigeria',
        regions: [
          {
            ...totals,
            regionId: 'r-1',
            regionName: 'Lagos',
            provinces: 1,
          },
        ],
      },
      {
        ...totals,
        countryId: 'c-gh',
        countryName: 'Ghana',
        regions: [],
      },
    ],
    targets: {
      followupCompletionPct: {
        target: 60,
        met:
          over.followupCompletionPct === undefined
            ? true
            : over.followupCompletionPct >= 60,
        basis:
          'Master spec, Module C: follow-up completion rate target 60% or more',
      },
      contactedWithin24hPct: {
        target: null,
        met: null,
        basis: 'no figure in the brief',
      },
      baptisedWithin6MonthsPct: {
        target: null,
        met: null,
        basis: 'no percentage in the brief',
      },
      plantedWithin6MonthsPct: {
        target: null,
        met: null,
        basis: 'no percentage in the brief',
      },
    } as KpiReport['targets'],
    generatedAt: '2026-04-01T09:00:00.000Z',
  };
};

/** Collect the whole document, then pull out any readable text streams. */
async function render(
  report: KpiReport,
): Promise<{ raw: string; text: string }> {
  const doc = renderKpiReportPdf(report);
  const chunks: Buffer[] = [];
  await new Promise<void>((resolve, reject) => {
    doc.on('data', (c: Buffer) => chunks.push(c));
    doc.on('end', () => resolve());
    doc.on('error', reject);
  });
  const buf = Buffer.concat(chunks);
  const raw = buf.toString('latin1');

  // pdfkit compresses content streams, and for a standard font it writes each run of
  // glyphs as a **hex string** (`[<476f2d59> 80 <65> 0] TJ`) rather than as literal
  // text. So extracting the visible text means inflating each stream and decoding
  // the hex runs. A first version of this helper just inflated and searched for
  // "Nigeria" — it found nothing and four tests failed on a document that was
  // perfectly correct. That is exactly the class of false negative a generated-PDF
  // test must not have, so the decoding is done properly.
  let content = '';
  const re = /stream\r?\n([\s\S]*?)\r?\nendstream/g;
  let m: RegExpExecArray | null;
  while ((m = re.exec(raw)) !== null) {
    const body = Buffer.from(m[1], 'latin1');
    try {
      content += inflateSync(body).toString('latin1');
    } catch {
      content += body.toString('latin1');
    }
  }

  // Decode the text-showing operators. pdfkit writes a kerned run as
  // `[<Repor> 20 <t: > 40 <2026 Q1>] TJ`: hex glyph runs, separated by **kerning
  // adjustments** in thousandths of an em. The numbers are not text and must be
  // dropped — a first attempt replaced them with spaces and produced "Repor t: ",
  // which failed four assertions against a correct document. Only operators BETWEEN
  // `TJ` arrays become whitespace, so one array's words stay whole.
  let text = '';
  const showRe = /\[([^\]]*)\]\s*TJ/g;
  let showed = false;
  let show: RegExpExecArray | null;
  while ((show = showRe.exec(content)) !== null) {
    showed = true;
    for (const piece of show[1].matchAll(/<([0-9a-fA-F]*)>/g)) {
      const hex = piece[1];
      for (let i = 0; i + 1 < hex.length; i += 2) {
        text += String.fromCharCode(parseInt(hex.slice(i, i + 2), 16));
      }
    }
    text += ' ';
  }
  // If no `TJ` array was found the document was written differently than expected;
  // fall back to the raw content so a failure shows what is actually there.
  if (!showed) text = content.replace(/[^\x20-\x7e]/g, ' ');

  return { raw, text };
}

describe('KPI report PDF', () => {
  it('produces a complete PDF document, not a truncated stream', async () => {
    const { raw } = await render(baseReport());
    expect(raw.startsWith('%PDF-')).toBe(true);
    expect(raw.trimEnd().endsWith('%%EOF')).toBe(true);
    // A page tree with at least one page, or the file opens to nothing.
    expect(raw).toMatch(/\/Type\s*\/Page[^s]/);
  });

  it('draws the period, the scope and the decision count', async () => {
    const { text } = await render(baseReport());
    expect(text).toContain('2026 Q1');
    expect(text).toContain('All countries');
    expect(text).toContain('16');
    expect(text).toContain('Nigeria');
    expect(text).toContain('Ghana');
    expect(text).toContain('Lagos');
  });

  it('names the caller’s own unit on a unit-scoped report', async () => {
    const unit = {
      ...baseReport(),
      scope: 'unit' as const,
      unitId: 'r-1',
      unitName: 'Lagos Region',
      unitLevel: 'region',
      countries: [] as KpiReport['countries'],
    };
    const { text } = await render(unit);
    expect(text).toContain('Lagos Region');
    expect(text).toContain('and below');
    expect(text).not.toContain('All countries');
  });

  it('judges the 60% target when it is met', async () => {
    const { text } = await render(baseReport({ followupCompletionPct: 75 }));
    expect(text).toMatch(/75%/);
    expect(text).toMatch(/target 60%/);
    expect(text).toContain('met');
    expect(text).not.toContain('NOT met');
  });

  it('says NOT met when the target is missed, rather than leaving it to the reader', async () => {
    // The failure this prevents: a 55% report that looks fine because the reader is
    // expected to remember the target from a different document.
    const { text } = await render(baseReport({ followupCompletionPct: 55 }));
    expect(text).toContain('NOT met');
  });

  it('carries no personal data — the report is counts', async () => {
    // The report type has no field that could hold a name, phone or address; this
    // asserts the rendered text matches, so a future edit cannot add one quietly.
    const { text } = await render(baseReport());
    expect(text).not.toMatch(/\+234/);
    expect(text).not.toMatch(/@/);
  });

  it('survives a report with no countries at all', async () => {
    // An empty church is a legitimate state (a fresh database). It must produce a
    // valid document with the summary, not throw.
    const report = { ...baseReport(), countries: [] as KpiReport['countries'] };
    const { raw, text } = await render(report);
    expect(raw.startsWith('%PDF-')).toBe(true);
    expect(text).toContain('Summary');
  });
});
