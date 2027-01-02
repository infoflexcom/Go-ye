import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:goye_api/goye_api.dart';

import '../../common/language.dart';
import '../../common/ui_states.dart';
import '../../theme/app_theme.dart';
import 'messages_repository.dart';

/// 4.1 — outbound message usage, for the Admin console.
///
/// Answers the question HQ actually asks ("are we still inside the month's SMS
/// budget, and what are we spending it on?") and nothing else: no recipient, no
/// body, no phone number. A channel with no vendor configured is shown as such
/// rather than hidden, because "0 sent" and "cannot send" are different facts.
class MessagesScreen extends ConsumerWidget {
  const MessagesScreen({super.key});

  static const Key listKey = Key('message-usage-list');
  static const Key totalsKey = Key('message-usage-totals');
  static const Key unconfiguredKey = Key('message-usage-unconfigured');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<MessageUsageReportModel> report = ref.watch(
      messageUsageProvider,
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(context.strings.get('messageUsage')),
        actions: <Widget>[
          IconButton(
            tooltip: context.strings.get('refresh'),
            onPressed: () => ref.invalidate(messageUsageProvider),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: report.when(
        loading: () =>
            LoadingState(message: context.strings.get('readingUsage')),
        error: (Object e, StackTrace _) => ErrorState(
          message: '$e',
          onRetry: () => ref.invalidate(messageUsageProvider),
        ),
        data: (MessageUsageReportModel data) {
          final List<ChannelStatusModel> unconfigured = data.channels
              .where((ChannelStatusModel c) => !c.configured)
              .toList();
          return ListView(
            key: MessagesScreen.listKey,
            padding: const EdgeInsets.all(16),
            children: <Widget>[
              Text(
                context.strings.get(
                  'month',
                  <String, Object?>{'month': data.month},
                ),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Card(
                key: MessagesScreen.totalsKey,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        context.strings.get('messagesSentOf', <String, Object?>{
                          'used': _n(data.totals.used),
                          'cap': _n(data.totals.cap),
                        }),
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        data.totals.rejected == 0
                            ? context.strings.get('nothingRefused')
                            : context.strings.get(
                                'messagesRefused',
                                <String, Object?>{
                                  'count': _n(data.totals.rejected),
                                },
                              ),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ),
              if (unconfigured.isNotEmpty) ...<Widget>[
                const SizedBox(height: 12),
                Card(
                  key: MessagesScreen.unconfiguredKey,
                  color: GoYeColors.surface,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(
                      '${context.strings.get('notConfigured', <String, Object?>{
                        'channels': unconfigured
                            .map((ChannelStatusModel c) => c.kind)
                            .join(', '),
                      })} ${context.strings.get('channelsOnMock')}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              for (final ChannelStatusModel channel in data.channels) ...<Widget>[
                _ChannelCard(channel: channel),
                const SizedBox(height: 10),
              ],
              if (data.byKind.isNotEmpty) ...<Widget>[
                const SizedBox(height: 8),
                Text(
                  context.strings.get('byMessageKind'),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 6),
                for (final MessageUsageRowModel row in data.byKind)
                  ListTile(
                    dense: true,
                    leading: const Icon(Icons.label_outline, size: 18),
                    title: Text('${row.channel} · ${row.kind}'),
                    trailing: Text(
                      row.rejected == 0
                          // The API sends numbers; printing them raw gives
                          // "137.0 sent" on a screen a person reads.
                          ? context.strings.get(
                              'sentCount',
                              <String, Object?>{'count': _n(row.used)},
                            )
                          : context.strings.get(
                              'sentRefused',
                              <String, Object?>{
                                'sent': _n(row.used),
                                'refused': _n(row.rejected),
                              },
                            ),
                    ),
                  ),
              ],
            ],
          );
        },
      ),
    );
  }
}

/// Counts arrive as JSON numbers, so the generated model types them `double`
/// (the generator maps every `number` that way). Rendering 137.0 to an Admin
/// looks like a bug; this keeps whole counts whole.
String _n(double value) =>
    value == value.roundToDouble() ? value.toInt().toString() : value.toString();

class _ChannelCard extends StatelessWidget {
  const _ChannelCard({required this.channel});

  final ChannelStatusModel channel;

  @override
  Widget build(BuildContext context) {
    final double fraction = channel.monthlyCap == 0
        ? 0
        : (channel.sentThisMonth / channel.monthlyCap).clamp(0.0, 1.0);
    // Amber from 80%: a parish that runs out of SMS mid-month stops receiving
    // login codes, so warning has to arrive before the cap does.
    final Color barColor = fraction >= 1
        ? GoYeColors.red
        : fraction >= 0.8
        ? const Color(0xFFB07A00)
        : GoYeColors.green;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Text(
                  channel.kind.toUpperCase(),
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(width: 8),
                StatusChip(
                  label: channel.provider,
                  color: channel.configured ? GoYeColors.navy : GoYeColors.textMuted,
                ),
                const Spacer(),
                Text(
                  channel.remaining == null
                      ? context.strings.get('sentCount', <String, Object?>{
                          'count': _n(channel.sentThisMonth),
                        })
                      : '${_n(channel.sentThisMonth)} / ${_n(channel.monthlyCap)}',
                ),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: fraction,
                minHeight: 8,
                color: barColor,
                backgroundColor: Theme.of(context).dividerColor,
              ),
            ),
            if (!channel.allowsMessages) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                channel.monthlyCap == 0
                    ? context.strings.get('disabledCapZeroShort')
                    : context.strings.get('capResetsNextMonth'),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
