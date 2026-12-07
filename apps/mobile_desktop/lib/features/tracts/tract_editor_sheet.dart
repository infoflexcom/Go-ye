import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:goye_api/goye_api.dart';

import '../../common/language.dart';
import '../../theme/app_theme.dart';
import 'tracts_repository.dart';

/// Admin CMS: add a tract as text, slides (a link to the deck) or a video link.
///
/// Publish is a switch rather than a second step, so "upload then remember to
/// publish" cannot strand a tract in draft while a leader wonders why the
/// library is empty.
class TractEditorSheet extends ConsumerStatefulWidget {
  const TractEditorSheet({super.key});

  static const Key titleKey = Key('tract-form-title');
  static const Key bodyKey = Key('tract-form-body');
  static const Key mediaKey = Key('tract-form-media');
  static const Key saveKey = Key('tract-form-save');
  static const Key publishKey = Key('tract-form-publish');

  @override
  ConsumerState<TractEditorSheet> createState() => _TractEditorSheetState();
}

class _TractEditorSheetState extends ConsumerState<TractEditorSheet> {
  final TextEditingController _title = TextEditingController();
  final TextEditingController _body = TextEditingController();
  final TextEditingController _media = TextEditingController();
  String _kind = 'text';
  GoYeLanguage _language = GoYeLanguage.en;
  bool _publish = true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    _media.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_title.text.trim().length < 3) {
      setState(() => _error = 'Give the tract a title people will recognise.');
      return;
    }
    if (_kind == 'text' && _body.text.trim().isEmpty) {
      setState(() => _error = 'A text tract needs its words.');
      return;
    }
    if (_kind != 'text' && _media.text.trim().isEmpty) {
      setState(
        () => _error =
            'Paste the ${_kind == 'video' ? 'video' : 'slides'} link (https…).',
      );
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(tractsRepositoryProvider)
          .create(
            title: _title.text.trim(),
            language: _language.apiCode,
            kind: _kind,
            body: _body.text.trim().isEmpty ? null : _body.text.trim(),
            mediaUrl: _media.text.trim().isEmpty ? null : _media.text.trim(),
            publish: _publish,
          );
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 16,
        bottom: MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                const Icon(Icons.library_add_outlined, color: GoYeColors.navy),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'New tract',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: const Text('Cancel'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              key: TractEditorSheet.titleKey,
              controller: _title,
              decoration: const InputDecoration(
                labelText: 'Title',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: <Widget>[
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _kind,
                    decoration: const InputDecoration(
                      labelText: 'Format',
                      border: OutlineInputBorder(),
                    ),
                    items: const <DropdownMenuItem<String>>[
                      DropdownMenuItem<String>(
                        value: 'text',
                        child: Text('Text'),
                      ),
                      DropdownMenuItem<String>(
                        value: 'slides',
                        child: Text('Slides'),
                      ),
                      DropdownMenuItem<String>(
                        value: 'video',
                        child: Text('Video'),
                      ),
                    ],
                    onChanged: (String? v) =>
                        setState(() => _kind = v ?? 'text'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<GoYeLanguage>(
                    initialValue: _language,
                    decoration: const InputDecoration(
                      labelText: 'Language',
                      border: OutlineInputBorder(),
                    ),
                    items: GoYeLanguage.values
                        .map(
                          (GoYeLanguage l) => DropdownMenuItem<GoYeLanguage>(
                            value: l,
                            child: Text(l.label),
                          ),
                        )
                        .toList(),
                    onChanged: (GoYeLanguage? v) =>
                        setState(() => _language = v ?? GoYeLanguage.en),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              key: TractEditorSheet.mediaKey,
              controller: _media,
              decoration: InputDecoration(
                labelText: _kind == 'video'
                    ? 'Video link (YouTube, Vimeo…)'
                    : 'Slides link (Google Slides, PDF…)',
                helperText: _kind == 'text'
                    ? 'Optional for a text tract'
                    : 'Required — the app opens this link',
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              key: TractEditorSheet.bodyKey,
              controller: _body,
              minLines: 4,
              maxLines: 10,
              decoration: const InputDecoration(
                labelText: 'Text (the message itself, or a summary)',
                border: OutlineInputBorder(),
              ),
            ),
            SwitchListTile(
              key: TractEditorSheet.publishKey,
              contentPadding: EdgeInsets.zero,
              value: _publish,
              onChanged: (bool v) => setState(() => _publish = v),
              title: const Text('Publish immediately'),
              subtitle: const Text(
                'Published tracts appear in every leader’s library.',
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  _error!,
                  style: const TextStyle(color: GoYeColors.red),
                ),
              ),
            FilledButton.icon(
              key: TractEditorSheet.saveKey,
              onPressed: _busy ? null : _save,
              icon: _busy
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.save_outlined),
              label: const Text('Save tract'),
            ),
          ],
        ),
      ),
    );
  }
}
