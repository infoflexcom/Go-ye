import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/session.dart';
import 'language.dart';

/// Signs the person out. When this phone's notification token could not be
/// removed yet (no connection), the person stays signed in and is told why.
Future<void> signOutAndReport(BuildContext context, WidgetRef ref) async {
  final bool done = await ref.read(sessionProvider.notifier).signOut();
  if (done || !context.mounted) return;
  ScaffoldMessenger.maybeOf(context)?.showSnackBar(
    SnackBar(content: Text(context.strings.get('signOutBlocked'))),
  );
}
