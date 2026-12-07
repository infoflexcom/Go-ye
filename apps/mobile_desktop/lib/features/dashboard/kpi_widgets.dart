import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

/// One KPI tile. Big number, plain-language label, and an optional footnote that
/// says exactly what the number counts — the Master Spec's KPIs have precise
/// definitions and a dashboard that hides them invites arguments.
class KpiTile extends StatelessWidget {
  const KpiTile({
    super.key,
    required this.label,
    required this.value,
    this.suffix = '',
    this.note,
    this.color = GoYeColors.navy,
    this.icon,
    this.onTap,
  });

  final String label;
  final num value;
  final String suffix;
  final String? note;
  final Color color;
  final IconData? icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: GoYeColors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withValues(alpha: 0.22)),
        ),
        // Shrink-wrapped: a tile is as tall as its own text (two label lines
        // plus a footnote at phone widths), and [KpiGrid] stretches the rest of
        // the row to match.
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Row(
              children: <Widget>[
                if (icon != null) ...<Widget>[
                  Icon(icon, size: 15, color: color),
                  const SizedBox(width: 6),
                ],
                Expanded(
                  child: Text(
                    label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: GoYeColors.textMuted,
                      height: 1.25,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text.rich(
              TextSpan(
                children: <InlineSpan>[
                  TextSpan(
                    text: '${value.round()}',
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                      color: color,
                    ),
                  ),
                  if (suffix.isNotEmpty)
                    TextSpan(
                      text: suffix,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: color.withValues(alpha: 0.75),
                      ),
                    ),
                ],
              ),
            ),
            if (note != null)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  note!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 10.5, color: GoYeColors.textMuted),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// A KPI grid that reflows from 2 to 4 columns, so a phone and a Windows window
/// show the same tiles without a second layout.
///
/// Rows of equal-height tiles rather than a [GridView]: the grid gives every
/// cell the same aspect-ratio height, and a tile whose label wraps to two lines
/// plus a footnote needs more than that ratio allows — it overflowed by 16 px on
/// a 360 dp phone. Here the tiles in a row are stretched to the tallest of them
/// (so the cards stay level) and each row is only as tall as its own content.
class KpiGrid extends StatelessWidget {
  const KpiGrid({super.key, required this.tiles, this.minTileWidth = 160});

  final List<Widget> tiles;
  final double minTileWidth;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        const double gap = 10;
        final int columns = (constraints.maxWidth / minTileWidth)
            .floor()
            .clamp(2, 4);
        final List<Widget> rows = <Widget>[];
        for (int start = 0; start < tiles.length; start += columns) {
          final List<Widget> row = tiles
              .skip(start)
              .take(columns)
              .toList(growable: false);
          rows.add(
            Padding(
              padding: EdgeInsets.only(top: start == 0 ? 0 : gap),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    for (int i = 0; i < row.length; i++) ...<Widget>[
                      if (i > 0) const SizedBox(width: gap),
                      Expanded(child: row[i]),
                    ],
                    // Keep a short final row aligned with the rows above it.
                    for (int i = row.length; i < columns; i++) ...<Widget>[
                      const SizedBox(width: gap),
                      const Spacer(),
                    ],
                  ],
                ),
              ),
            ),
          );
        }
        return Column(mainAxisSize: MainAxisSize.min, children: rows);
      },
    );
  }
}

/// Simple horizontal bar row used for the stage funnel: no chart package, no
/// fake animation, just a proportion the eye can compare across stages.
class StageBar extends StatelessWidget {
  const StageBar({
    super.key,
    required this.label,
    required this.value,
    required this.max,
    required this.color,
    this.onTap,
  });

  final String label;
  final int value;
  final int max;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final double fraction = max <= 0 ? 0 : (value / max).clamp(0.0, 1.0);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: <Widget>[
            SizedBox(
              width: 128,
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12.5),
              ),
            ),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: fraction,
                  minHeight: 10,
                  backgroundColor: const Color(0xFFEDEFF3),
                  valueColor: AlwaysStoppedAnimation<Color>(color),
                ),
              ),
            ),
            const SizedBox(width: 10),
            SizedBox(
              width: 44,
              child: Text(
                '$value',
                textAlign: TextAlign.right,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
