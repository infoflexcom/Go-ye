import 'package:flutter/material.dart';

import '../../../app_strings.dart';
import '../../../theme/app_theme.dart';

/// "Built by Infoflex" credit. The Infoflex logo is used ONLY here
/// (and on About / installer publisher / docs), never as the app icon.
class InfoflexFooter extends StatelessWidget {
  const InfoflexFooter({super.key});

  static const Key footerKey = Key('splash-infoflex-footer');

  @override
  Widget build(BuildContext context) {
    return Container(
      key: footerKey,
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      decoration: const BoxDecoration(
        color: GoYeColors.surface,
        border: Border(top: BorderSide(color: Color(0xFFE3E6EB))),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            GoYeStrings.builtBy,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: GoYeColors.navy,
                  fontWeight: FontWeight.w600,
                ),
          ),
          const SizedBox(width: 10),
          Image.asset(
            'assets/images/infoflex_logo.png',
            height: 22,
            filterQuality: FilterQuality.high,
            semanticLabel: 'Infoflex',
          ),
          const SizedBox(width: 12),
          Text(
            'v${GoYeStrings.version}',
            style: Theme.of(context).textTheme.labelMedium,
          ),
        ],
      ),
    );
  }
}
