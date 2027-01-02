import PDFDocument from 'pdfkit';
import type { KpiReport } from './kpis.service';

/**
 * The KPI report as a PDF, for a Directorate meeting where nobody wants a CSV.
 *
 * A-29 recorded PDF as absent because "generation needs a library the build cannot
 * fetch". That was true of the sandbox at the time; it is not true now, and the honest
 * thing is to withdraw the assumption rather than keep a limitation that has expired.
 *
 * Design choices, each for a reason:
 *
 * - **Streamed, not buffered to a string.** `pdfkit` writes chunks; a 12-month report
 *   for a growing church is a few hundred rows, but buffering a document the caller
 *   then copies is a habit that stops being free at some size.
 * - **Standard fonts only (Helvetica).** Embedding a TrueType face would put a binary
 *   in the repository and a licence question in the pilot. Helvetica covers the Latin
 *   character set; Yoruba's tone marks (ẹ, ọ, ṣ, and the accents) are in WinAnsi for
 *   the vowels that appear here, and the country/region names in this report are
 *   generated from `org_units.name`, which is ASCII in the seed. If a parish is named
 *   in a script Helvetica cannot render, the glyphs will be dropped — recorded in
 *   `docs/ASSUMPTIONS.md` rather than discovered in a meeting.
 * - **The target is judged, not just printed.** The brief states one target: 60%
 *   follow-up completion. A report that prints "75%" and leaves the reader to remember
 *   60 is a report that lets a miss look like a pass. It prints "75% (target 60% —
 *   met)". The other figures print with no target, because inventing one is what
 *   `TARGETS` refuses to do.
 * - **Nothing personal in it.** The report is counts. No convert's name, phone or
 *   address appears, so a PDF emailed around the Directorate carries no personal data
 *   (COMPLIANCE.md §4.6).
 */
export function renderKpiReportPdf(report: KpiReport): PDFKit.PDFDocument {
  const doc = new PDFDocument({
    size: 'A4',
    margin: 48,
    info: {
      Title: `Go-Ye KPI report — ${report.period.label}`,
      Author: 'Go-Ye (RCCG Soul-Winning & Follow-Up Portal)',
      Subject: `KPI report for ${report.period.from} to ${report.period.to}`,
      // Deliberately no personal data in metadata either: a PDF's properties are
      // as readable as its body.
    },
  });

  const ink = '#1a1a1a';
  const muted = '#5a5a5a';
  const green = '#0f6b3d';
  const red = '#9b1c1c';

  doc.font('Helvetica-Bold').fontSize(20).fillColor(green).text('Go-Ye');
  doc
    .font('Helvetica')
    .fontSize(10)
    .fillColor(muted)
    .text('RCCG Soul-Winning & Follow-Up Portal — Key Performance Indicators');

  doc.moveDown(0.8);
  doc
    .font('Helvetica-Bold')
    .fontSize(14)
    .fillColor(ink)
    .text(`Report: ${report.period.label}`);

  doc
    .font('Helvetica')
    .fontSize(9)
    .fillColor(muted)
    .text(`${report.period.from} to ${report.period.to}`);
  doc.text(
    `Scope: ${
      report.unitId
        ? `${report.unitName ?? report.unitId}${
            report.unitLevel ? ` (${report.unitLevel})` : ''
          } and below`
        : (report.countryName ?? 'All countries (global)')
    }`,
  );
  doc.text(`Generated: ${report.generatedAt}`);
  doc.moveDown(1);

  // ---------------------------------------------------------------- headline figures
  doc.font('Helvetica-Bold').fontSize(11).fillColor(ink).text('Summary');
  doc.moveDown(0.4);

  const target = report.targets.followupCompletionPct;
  const completion = report.totals.followupCompletionPct;
  // `met` is computed once in the service, where the definition lives. Recomputing
  // `completion >= target` here would let the PDF and the JSON disagree about the
  // same period the first time a rounding rule changed.
  const met = target.met === true;

  const lines: Array<[string, string, boolean?]> = [
    ['Decisions recorded', String(report.totals.decisions)],
    [
      'Follow-up completion',
      target.target === null
        ? `${completion}%`
        : `${completion}% (target ${target.target}% — ${met ? 'met' : 'NOT met'})`,
      target.target !== null,
    ],
    ['Contacted within 24 hours', `${report.totals.contactedWithin24hPct}%`],
    ['Baptised within 6 months', `${report.totals.baptisedWithin6MonthsPct}%`],
    ['Planted within 6 months', `${report.totals.plantedWithin6MonthsPct}%`],
    ['Neglected converts', String(report.totals.neglectedConverts)],
    ['Active soul-winners', String(report.totals.activeSoulWinners)],
    ['Tracts shared', String(report.totals.tractsShared)],
    ['Tracts opened', String(report.totals.tractsOpened)],
    [
      'Parishes onboarded',
      `${report.totals.parishesOnboarded} of ${report.totals.parishesTotal}`,
    ],
    ['Total converts', String(report.totals.totalConverts)],
    ['Total members', String(report.totals.totalMembers)],
  ];

  const labelX = 48;
  const valueX = 300;
  for (const [label, value, judged] of lines) {
    const y = doc.y;
    doc.font('Helvetica').fontSize(10).fillColor(muted).text(label, labelX, y);
    doc
      .font(judged ? 'Helvetica-Bold' : 'Helvetica')
      .fontSize(10)
      .fillColor(judged ? (met ? green : red) : ink)
      .text(value, valueX, y, { width: 240 });
    doc.y = Math.max(doc.y, y + 14);
  }
  doc.moveDown(0.8);

  // ------------------------------------------------------------- country / region table
  if (report.countries.length) {
    doc
      .font('Helvetica-Bold')
      .fontSize(11)
      .fillColor(ink)
      .text('By country and region');
    doc.moveDown(0.5);

    const cols = [
      { title: 'Country', x: 48, w: 120 },
      { title: 'Region', x: 170, w: 130 },
      { title: 'Decisions', x: 305, w: 60, right: true },
      { title: 'Converts', x: 370, w: 60, right: true },
      { title: 'Members', x: 435, w: 60, right: true },
    ];

    const headerRow = (): void => {
      const y = doc.y;
      doc.font('Helvetica-Bold').fontSize(9).fillColor(muted);
      for (const c of cols) doc.text(c.title, c.x, y, { width: c.w });
      doc.y = y + 13;
      doc
        .moveTo(48, doc.y - 3)
        .lineTo(545, doc.y - 3)
        .strokeColor('#cccccc')
        .stroke();
    };

    headerRow();

    for (const country of report.countries) {
      const row = (cells: string[], bold: boolean): void => {
        // Page break with a repeated header: a table that continues onto a second
        // page with no column titles is unreadable in print.
        if (doc.y > 760) {
          doc.addPage();
          headerRow();
        }
        const y = doc.y;
        doc
          .font(bold ? 'Helvetica-Bold' : 'Helvetica')
          .fontSize(9)
          .fillColor(ink);
        cells.forEach((value, i) => {
          const c = cols[i];
          doc.text(value, c.x, y, {
            width: c.w,
            align: c.right ? 'right' : 'left',
          });
        });
        doc.y = y + 13;
      };

      row(
        [
          country.countryName,
          '(country total)',
          String(country.decisions),
          String(country.totalConverts),
          String(country.totalMembers),
        ],
        true,
      );
      for (const region of country.regions) {
        // The country's own registrations come back as a region whose id is the
        // country's (see kpis.service.ts); say so on the printed page.
        const label =
          region.regionId === country.countryId
            ? `${region.regionName} (registered at country level)`
            : region.regionName;
        row(
          [
            '',
            label,
            String(region.decisions),
            String(region.totalConverts),
            String(region.totalMembers),
          ],
          false,
        );
      }
    }
    doc.moveDown(1);
  }

  // ------------------------------------------------------------------------- footing
  doc
    .font('Helvetica')
    .fontSize(8)
    .fillColor(muted)
    .text(
      'Figures are counts from the Go-Ye database at the time stated. Percentages are ' +
        'defined in docs/KPI_DEFINITIONS.md. No personal data appears in this report.',
      48,
      doc.y,
      { width: 497 },
    );

  doc.end();
  return doc;
}
