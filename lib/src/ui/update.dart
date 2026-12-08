import 'package:material_ui/material_ui.dart';

import '../i18n.dart';
import '../updater.dart';

/// Shows what is new in [update] and installs it.
Future<void> showUpdateSheet(BuildContext context, Update update) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _UpdateSheet(update),
    );

class _UpdateSheet extends StatefulWidget {
  const _UpdateSheet(this.update);
  final Update update;

  @override
  State<_UpdateSheet> createState() => _UpdateSheetState();
}

class _UpdateSheetState extends State<_UpdateSheet> {
  double? _progress;
  bool _busy = false;
  String? _error;

  Future<void> _install() async {
    setState(() {
      _busy = true;
      _error = null;
      _progress = null;
    });
    try {
      await installUpdate(widget.update, (p) {
        if (mounted) setState(() => _progress = p);
      });
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final update = widget.update;
    final text = Theme.of(context).textTheme;
    final size = update.size;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.8,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '${tr('Update', 'Update')} ${update.version}',
                style: text.headlineSmall,
              ),
              if (size != null)
                Text('${(size / 1024 / 1024).toStringAsFixed(1)} MB'),
              const SizedBox(height: 16),
              Text(
                tr("What's new", 'Neu in dieser Version'),
                style: text.titleMedium,
              ),
              const SizedBox(height: 8),
              Flexible(
                child: SingleChildScrollView(
                  child: Text(
                    update.notes.isEmpty
                        ? tr('No details.', 'Keine Details.')
                        : _plain(update.notes),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              if (_busy) ...[
                LinearProgressIndicator(value: _progress),
                const SizedBox(height: 8),
                Text(
                  _progress == null
                      ? tr('Preparing…', 'Vorbereiten…')
                      : '${tr('Downloading', 'Lade herunter')} '
                            '${(_progress! * 100).round()} %',
                ),
              ] else
                FilledButton.icon(
                  onPressed: _install,
                  icon: const Icon(Icons.system_update),
                  label: Text(
                    tr(
                      'Download and install',
                      'Herunterladen und installieren',
                    ),
                  ),
                ),
              const SizedBox(height: 8),
              Text(
                tr(
                  'Your alarms and settings stay. Android asks you to confirm the install.',
                  'Deine Wecker und Einstellungen bleiben. Android fragt dich noch, ob du installieren willst.',
                ),
                style: text.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Turns GitHub's Markdown into readable plain text.
  static String _plain(String markdown) => markdown
      .replaceAll(RegExp(r'^#+\s*', multiLine: true), '')
      .replaceAll(RegExp(r'^\s*[-*]\s+', multiLine: true), '• ')
      .replaceAll('**', '')
      .replaceAllMapped(RegExp(r'\[([^\]]+)\]\([^)]+\)'), (m) => m[1]!)
      .trim();
}
