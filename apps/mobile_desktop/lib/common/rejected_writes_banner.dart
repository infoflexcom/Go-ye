import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/sync_providers.dart';
import 'language.dart';
import 'write_text.dart';

/// Shows the changes the server refused for one part of the app, until dismissed.
///
/// An offline edit is accepted on the phone and checked later. This is where the
/// answer lands, so the person who made the change is told it did not stick.
/// [pathPrefix] picks the records the banner is about, e.g. `/converts/<id>`.
class RejectedWritesBanner extends ConsumerWidget {
  const RejectedWritesBanner({super.key, required this.pathPrefix});

  static const Key bannerKey = Key('rejected-writes-banner');

  final String pathPrefix;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final List<RejectedWrite> mine = ref
        .watch(rejectedWritesProvider)
        .where((RejectedWrite r) => r.path.startsWith(pathPrefix))
        .toList();
    if (mine.isEmpty) return const SizedBox.shrink();
    final Strings strings = context.strings;

    return Column(
      key: bannerKey,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (final RejectedWrite r in mine)
          Card(
            elevation: 0,
            color: const Color(0xFFFDECEA),
            margin: const EdgeInsets.only(bottom: 8),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: <Widget>[
                  const Icon(Icons.error_outline, color: Color(0xFFB3261E)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          strings.get('refusedTitle'),
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 2),
                        Text(refusalSentence(strings, r)),
                      ],
                    ),
                  ),
                  TextButton(
                    key: Key('rejected-dismiss-${r.clientUuid}'),
                    onPressed: () => ref
                        .read(rejectedWritesProvider.notifier)
                        .dismiss(r.clientUuid),
                    child: Text(strings.get('dismissNotice')),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
