import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:kazumi/bean/dialog/dialog_helper.dart';
import 'package:kazumi/bean/widget/loading_indicator.dart';
import 'package:kazumi/pages/plugin_editor/rule_management_widgets.dart';
import 'package:kazumi/plugins/plugins.dart';
import 'package:kazumi/plugins/plugins_controller.dart';
import 'package:kazumi/services/plugin/plugin_import_parser.dart';
import 'package:kazumi/utils/encoding.dart';
import 'package:kazumi/utils/theme.dart';

enum RuleAddSource { catalog, clipboard, file, create }

Future<RuleAddSource?> showRuleAddDialog(BuildContext context) =>
    KazumiDialog.show<RuleAddSource>(
      context: context,
      builder: (context) {
        final colors = Theme.of(context).colorScheme;
        return _RuleDialog(
          title: 'Add source',
          icon: Icons.add_circle_outline_rounded,
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final option in [
                (
                  RuleAddSource.catalog,
                  Icons.travel_explore_rounded,
                  'Browse a repository',
                  'Find and install community sources'
                ),
                (
                  RuleAddSource.clipboard,
                  Icons.content_paste_rounded,
                  'Import from clipboard',
                  'Paste a source link or JSON'
                ),
                (
                  RuleAddSource.file,
                  Icons.file_open_outlined,
                  'Import from file',
                  'Open a JSON source file'
                ),
                (
                  RuleAddSource.create,
                  Icons.edit_note_rounded,
                  'Create a source',
                  'Start from a template'
                ),
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Material(
                    color: option.$1 == RuleAddSource.catalog
                        ? colors.secondaryContainer
                        : colors.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(
                        option.$1 == RuleAddSource.catalog ? 20 : 12),
                    clipBehavior: Clip.antiAlias,
                    child: ListTile(
                      minVerticalPadding: 14,
                      leading: Icon(option.$2, color: colors.onSurfaceVariant),
                      title: Text(option.$3),
                      subtitle: Text(option.$4),
                      trailing:
                          const Icon(Icons.arrow_forward_rounded, size: 20),
                      onTap: () => Navigator.of(context).pop(option.$1),
                    ),
                  ),
                ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Cancel')),
          ],
        );
      },
    );

Future<bool> confirmRuleDeletion(
        BuildContext context, Set<String> names) async =>
    await KazumiDialog.show<bool>(
      context: context,
      builder: (context) => _RuleDialog(
        title: names.length == 1 ? 'Delete this source?' : 'Delete ${names.length} sources?',
        icon: Icons.delete_outline_rounded,
        content: Text(names.take(5).join('、') + (names.length > 5 ? ' and more' : ''),
            style: Theme.of(context).textTheme.titleMedium),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Keep')),
          FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.error,
                foregroundColor: Theme.of(context).colorScheme.onError,
                minimumSize: const Size(88, 48)),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    ) ??
    false;

Future<void> showRuleShareDialog(BuildContext context, Plugin plugin) async {
  final link = jsonToKazumiBase64(jsonEncode(plugin.toJson()));
  await KazumiDialog.show<void>(
    context: context,
    builder: (context) => _RuleDialog(
      title: 'Share source',
      icon: Icons.ios_share_rounded,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(plugin.name, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          const Text('Copy the link. Others can import it from the clipboard under Add source.'),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(16)),
            constraints: const BoxConstraints(maxHeight: 180),
            child: SingleChildScrollView(
              child: SelectableText(link,
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(fontFamily: AppleFont.mono)),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close')),
        FilledButton.icon(
          icon: const Icon(Icons.copy_rounded, size: 18),
          label: const Text('Copy link'),
          onPressed: () async {
            try {
              await Clipboard.setData(ClipboardData(text: link));
              if (!context.mounted) return;
              KazumiDialog.dismiss(context: context);
              KazumiDialog.showToast(message: 'Source link copied');
            } catch (_) {
              if (context.mounted) {
                KazumiDialog.showToast(context: context, message: 'Couldn\'t copy. Try again');
              }
            }
          },
        ),
      ],
    ),
  );
}

Future<void> showRuleImportDialog(
  BuildContext context,
  PluginsController controller, {
  String initialValue = '',
}) =>
    KazumiDialog.show<void>(
      context: context,
      clickMaskDismiss: false,
      builder: (context) =>
          _RuleImportDialog(controller: controller, initialValue: initialValue),
    );

class _RuleImportDialog extends StatefulWidget {
  const _RuleImportDialog(
      {required this.controller, required this.initialValue});
  final PluginsController controller;
  final String initialValue;

  @override
  State<_RuleImportDialog> createState() => _RuleImportDialogState();
}

class _RuleImportDialogState extends State<_RuleImportDialog> {
  late final _text = TextEditingController(text: widget.initialValue);
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _import() async {
    if (_saving) return;
    final result = PluginImportParser.parse(_text.text);
    if (result.plugins.isEmpty) {
      setState(() => _error = result.failures.isEmpty
          ? 'No source found. Paste a source link or JSON.'
          : result.failures.first);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.controller.updatePlugins(result.plugins);
      if (!mounted) return;
      KazumiDialog.dismiss(context: context);
      KazumiDialog.showToast(
          message: 'Imported ${result.plugins.length} sources'
              ', ${result.duplicateCount} duplicates skipped, ${result.failureCount} failed');
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'Couldn\'t save. Your text is still here, so try again.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: !_saving,
        child: _RuleDialog(
          title: 'Import sources',
          icon: Icons.content_paste_go_rounded,
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Accepts several kazumi:// links, one JSON source or a JSON list. Sources with the same name are replaced.'),
              const SizedBox(height: 20),
              TextField(
                controller: _text,
                enabled: !_saving,
                minLines: 4,
                maxLines: 8,
                onChanged: (_) => setState(() => _error = null),
                decoration: ruleInputDecoration(context,
                        label: 'Source text', hint: 'Paste source links or JSON here')
                    .copyWith(
                        alignLabelWithHint: true,
                        errorText: _error,
                        errorMaxLines: 4),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: _saving ? null : () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton.icon(
              onPressed: _saving || _text.text.trim().isEmpty ? null : _import,
              icon: _saving
                  ? const LoadingIndicator(size: 20)
                  : const Icon(Icons.download_rounded, size: 18),
              label: Text(_saving ? 'Importing' : 'Import sources'),
            ),
          ],
        ),
      );
}

Future<void> showRuleRepositoryDialog(
        BuildContext context, PluginsController controller) =>
    KazumiDialog.show<void>(
      context: context,
      builder: (context) => _RuleRepositoryDialog(controller: controller),
    );

class _RuleRepositoryDialog extends StatefulWidget {
  const _RuleRepositoryDialog({required this.controller});
  final PluginsController controller;

  @override
  State<_RuleRepositoryDialog> createState() => _RuleRepositoryDialogState();
}

class _RuleRepositoryDialogState extends State<_RuleRepositoryDialog> {
  late final _text =
      TextEditingController(text: widget.controller.ruleRepository);
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    late final bool changed;
    try {
      changed = await widget.controller.setRuleRepository(_text.text);
    } on FormatException catch (error) {
      if (mounted) setState(() => _error = error.message);
      return;
    } catch (_) {
      if (mounted) setState(() => _error = 'Couldn\'t save. Try again.');
      return;
    }
    if (!mounted) return;
    KazumiDialog.dismiss(context: context);
    if (changed) {
      KazumiDialog.showToast(
          message: widget.controller.ruleRepository.isEmpty
              ? 'Repository removed'
              : 'Repository changed');
    }
  }

  @override
  Widget build(BuildContext context) => _RuleDialog(
        title: 'Repository link',
        icon: Icons.link_rounded,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Only add repositories you trust, for content you have the right to watch. Sources can open any website and run scripts.'),
            const SizedBox(height: 20),
            TextField(
              controller: _text,
              autofocus: true,
              keyboardType: TextInputType.url,
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
              onSubmitted: (_) => _save(),
              decoration: ruleInputDecoration(context,
                      label: 'Repository link', hint: 'https://example.com/sources/')
                  .copyWith(
                      helperText: 'Leave empty to remove it',
                      errorText: _error,
                      errorMaxLines: 2),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(onPressed: _save, child: const Text('Save')),
        ],
      );
}

class _RuleDialog extends StatelessWidget {
  const _RuleDialog({
    required this.title,
    required this.icon,
    required this.content,
    required this.actions,
  });

  final String title;
  final IconData icon;
  final Widget content;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return AlertDialog(
      backgroundColor: colors.surfaceContainerHigh,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      constraints: const BoxConstraints(maxWidth: 560),
      insetPadding: const EdgeInsets.all(24),
      scrollable: true,
      icon: Icon(icon, color: colors.secondary, size: 32),
      title: Text(title),
      content: SizedBox(width: 480, child: content),
      actionsPadding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
      actionsOverflowButtonSpacing: 8,
      actions: actions,
    );
  }
}
