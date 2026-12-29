import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/config/app_config.dart';
import '../../../core/config/runtime_env_config.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../auth/presentation/auth_provider.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final _urlCtrl = TextEditingController();
  final Map<String, TextEditingController> _envCtrls = {};
  final Set<String> _revealedKeys = {};
  final Set<EnvCategory> _expandedCategories = {
    EnvCategory.supabase,
    EnvCategory.ai,
  };

  bool _controllersSynced = false;
  bool _savingEnv = false;
  bool _dirty = false;

  @override
  void initState() {
    super.initState();
    _urlCtrl.text = ref.read(baseUrlProvider);
    for (final spec in kRuntimeEnvFields) {
      final ctrl = TextEditingController();
      ctrl.addListener(_markDirtyIfReady);
      _envCtrls[spec.key] = ctrl;
    }
    Future.microtask(_hydrateEnv);
  }

  Future<void> _hydrateEnv() async {
    await ref.read(runtimeEnvProvider.notifier).ensureLoaded();
    if (!mounted) return;
    final state = ref.read(runtimeEnvProvider);
    for (final spec in kRuntimeEnvFields) {
      _envCtrls[spec.key]?.text = state.valueFor(spec.key);
    }
    setState(() {
      _controllersSynced = true;
      _dirty = false;
    });
  }

  void _markDirtyIfReady() {
    if (!_controllersSynced || _dirty || !mounted) return;
    setState(() => _dirty = true);
  }

  @override
  void dispose() {
    _urlCtrl.dispose();
    for (final ctrl in _envCtrls.values) {
      ctrl.dispose();
    }
    super.dispose();
  }

  void _showSnack(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? AppTheme.error : null,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _saveBackendUrl() async {
    final trimmed = _urlCtrl.text.trim();
    if (trimmed.isEmpty) {
      _showSnack('Enter a valid backend URL.', isError: true);
      return;
    }
    await ref.read(baseUrlProvider.notifier).setUrl(trimmed);
    _urlCtrl.text = ref.read(baseUrlProvider);
    _showSnack('Backend URL saved securely on device');
  }

  Future<void> _saveAllEnv() async {
    setState(() => _savingEnv = true);
    final payload = <String, String>{};
    for (final spec in kRuntimeEnvFields) {
      payload[spec.key] = _envCtrls[spec.key]?.text.trim() ?? '';
    }
    await ref.read(runtimeEnvProvider.notifier).saveAll(payload);
    if (!mounted) return;
    setState(() {
      _savingEnv = false;
      _dirty = false;
    });
    _showSnack('Environment keys saved to device secure storage');
  }

  Future<void> _pasteIntoController(TextEditingController ctrl, String label) async {
    final data = await Clipboard.getData('text/plain');
    final text = data?.text?.trim() ?? '';
    if (text.isEmpty) {
      _showSnack('Clipboard is empty', isError: true);
      return;
    }
    ctrl.text = text;
    ctrl.selection = TextSelection.collapsed(offset: text.length);
    _showSnack('Pasted into $label');
  }

  Future<void> _confirmClearAll() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear all saved env keys?'),
        content: const Text(
          'This wipes all Supabase, AI, WhatsApp, and custom variables from this device\'s secure storage.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: AppTheme.error),
            child: const Text('Clear All'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    await ref.read(runtimeEnvProvider.notifier).clearAll();
    if (!mounted) return;
    setState(() {
      _controllersSynced = false;
      for (final ctrl in _envCtrls.values) {
        ctrl.clear();
      }
      _controllersSynced = true;
      _dirty = false;
    });
    _showSnack('Cleared all device env variables');
  }

  Future<void> _openImportDotEnvDialog() async {
    final importCtrl = TextEditingController();
    final raw = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Import .env Snippet'),
        content: SizedBox(
          width: 460,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Paste KEY=VALUE lines below. Known keys fill their fields automatically; extra keys are saved under Custom Variables.',
                style: TextStyle(fontSize: 12.5, color: AppTheme.textMuted),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: importCtrl,
                maxLines: 8,
                decoration: const InputDecoration(
                  hintText: 'SUPABASE_URL=https://xxx.supabase.co\nGEMINI_API_KEY=AIza...\nGEMINI_MODEL=gemini-2.5-flash',
                  alignLabelWithHint: true,
                ),
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () async {
              final data = await Clipboard.getData('text/plain');
              if (data?.text != null) importCtrl.text = data!.text!;
            },
            child: const Text('Paste'),
          ),
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, importCtrl.text),
            child: const Text('Import & Save'),
          ),
        ],
      ),
    );
    importCtrl.dispose();
    if (raw == null || raw.trim().isEmpty) return;

    final parsed = parseDotEnvSnippet(raw);
    if (parsed.totalImported == 0) {
      _showSnack(
        parsed.skippedBootstrapCount > 0
            ? 'Skipped ${parsed.skippedBootstrapCount} server-only bootstrap vars (DB/Redis/Django secret).'
            : 'No valid KEY=VALUE entries found.',
        isError: true,
      );
      return;
    }

    if (parsed.apiBaseUrl != null) {
      await ref.read(baseUrlProvider.notifier).setUrl(parsed.apiBaseUrl!);
      _urlCtrl.text = ref.read(baseUrlProvider);
    }

    if (parsed.knownValues.isNotEmpty) {
      final merged = Map<String, String>.from(ref.read(runtimeEnvProvider).values)..addAll(parsed.knownValues);
      await ref.read(runtimeEnvProvider.notifier).saveAll(merged);
      _controllersSynced = false;
      for (final entry in parsed.knownValues.entries) {
        _envCtrls[entry.key]?.text = entry.value;
      }
      _controllersSynced = true;
    }

    if (parsed.customValues.isNotEmpty) {
      await ref.read(runtimeEnvProvider.notifier).mergeCustomEntries(parsed.customValues);
    }

    if (!mounted) return;
    setState(() => _dirty = false);
    final skippedNote = parsed.skippedBootstrapCount > 0
        ? ' (${parsed.skippedBootstrapCount} server-only bootstrap vars skipped)'
        : '';
    _showSnack('Imported ${parsed.totalImported} variable(s) into secure storage$skippedNote');
  }

  Future<void> _openCustomEntryDialog({String? initialKey, String? initialValue}) async {
    final keyCtrl = TextEditingController(text: initialKey ?? '');
    final valueCtrl = TextEditingController(text: initialValue ?? '');
    final isEdit = initialKey != null;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isEdit ? 'Edit Variable' : 'Add Custom Variable'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: keyCtrl,
              enabled: !isEdit,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(
                labelText: 'Key',
                hintText: 'e.g. STORE_REGION',
              ),
              style: const TextStyle(fontFamily: 'monospace'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: valueCtrl,
              decoration: const InputDecoration(
                labelText: 'Value',
                hintText: 'Stored encrypted on device',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
        ],
      ),
    );

    if (saved == true && keyCtrl.text.trim().isNotEmpty) {
      await ref.read(runtimeEnvProvider.notifier).setCustomEntry(keyCtrl.text, valueCtrl.text);
      _showSnack(isEdit ? 'Updated ${keyCtrl.text.trim()}' : 'Added ${keyCtrl.text.trim().toUpperCase()}');
    }
    keyCtrl.dispose();
    valueCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user;
    final currentUrl = ref.watch(baseUrlProvider);
    final wsUrl = ref.watch(wsBaseUrlProvider);
    final envState = ref.watch(runtimeEnvProvider);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
      children: [
        Text(
          'Settings',
          style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 12),
        Card(
          child: ListTile(
            leading: Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: AppTheme.primary.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.person_outline, color: AppTheme.accent),
            ),
            title: Text(user?['email'] ?? 'Signed in user', style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text('Role: ${user?['role'] ?? 'STAFF'}', style: const TextStyle(color: AppTheme.textMuted)),
          ),
        ),
        const SizedBox(height: 12),
        _buildBackendUrlCard(currentUrl, wsUrl),
        const SizedBox(height: 20),
        _buildEnvHeaderCard(envState),
        const SizedBox(height: 12),
        ...EnvCategory.values.map((category) => _buildCategoryCard(category, envState)),
        const SizedBox(height: 12),
        _buildCustomEnvCard(envState),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _savingEnv ? null : _confirmClearAll,
                icon: const Icon(Icons.delete_outline, size: 18, color: AppTheme.error),
                label: const Text('Clear All', style: TextStyle(color: AppTheme.error)),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  side: BorderSide(color: AppTheme.error.withValues(alpha: 0.4)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: FilledButton.icon(
                onPressed: _savingEnv ? null : _saveAllEnv,
                icon: _savingEnv
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.lock_outline_rounded, size: 18),
                label: Text(_savingEnv
                    ? 'Saving...'
                    : _dirty
                        ? 'Save Changes'
                        : 'Save All Keys'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        FilledButton.tonalIcon(
          onPressed: () async {
            await ref.read(authProvider.notifier).logout();
            if (context.mounted) context.go('/login');
          },
          icon: const Icon(Icons.logout),
          label: const Text('Sign Out'),
        ),
      ],
    );
  }

  Widget _buildBackendUrlCard(String currentUrl, String wsUrl) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.dns_outlined, size: 18, color: AppTheme.accent),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Backend API URL (${AppConfig.env})',
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _urlCtrl,
              keyboardType: TextInputType.url,
              decoration: InputDecoration(
                hintText: 'https://torrenz-inbox-backend.onrender.com',
                helperText: 'API: $currentUrl\nWS: $wsUrl',
                helperMaxLines: 2,
                suffixIcon: IconButton(
                  tooltip: 'Paste URL',
                  icon: const Icon(Icons.content_paste_rounded, size: 18),
                  onPressed: () => _pasteIntoController(_urlCtrl, 'Backend URL'),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () async {
                    await ref.read(baseUrlProvider.notifier).reset();
                    _urlCtrl.text = ref.read(baseUrlProvider);
                    _showSnack('Reset to default backend URL');
                  },
                  child: const Text('Reset'),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _saveBackendUrl,
                  child: const Text('Save URL'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEnvHeaderCard(RuntimeEnvState envState) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF3B0764), Color(0xFF1E1B4B), Color(0xFF17171A)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.primaryGlow.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.shield_outlined, color: AppTheme.success, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Runtime Environment Keys',
                      style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                    ),
                    Text(
                      '${envState.configuredCount} of ${envState.totalFields} configured • Device Secure Storage',
                      style: const TextStyle(color: AppTheme.accent, fontSize: 12),
                    ),
                  ],
                ),
              ),
              FilledButton.tonalIcon(
                onPressed: _openImportDotEnvDialog,
                icon: const Icon(Icons.upload_file_outlined, size: 16),
                label: const Text('Import .env'),
                style: FilledButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Text(
            'Stored encrypted on this device only and sent per request over HTTPS. The backend never stores these keys. '
            '(Note: external Meta webhooks and server startup still need host DB/webhook fallback vars if called while the app is offline.)',
            style: TextStyle(color: AppTheme.textMuted, fontSize: 11.5, height: 1.4),
          ),
          if (_dirty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: AppTheme.warning.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppTheme.warning.withValues(alpha: 0.4)),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.edit_note_rounded, size: 16, color: AppTheme.warning),
                  SizedBox(width: 6),
                  Text(
                    'Unsaved changes — tap Save Changes below',
                    style: TextStyle(color: AppTheme.warning, fontSize: 11.5, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCategoryCard(EnvCategory category, RuntimeEnvState envState) {
    final fields = envFieldsForCategory(category);
    final configured = envState.configuredCountFor(category);
    final expanded = _expandedCategories.contains(category);

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Column(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () {
              setState(() {
                if (expanded) {
                  _expandedCategories.remove(category);
                } else {
                  _expandedCategories.add(category);
                }
              });
            },
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: category.color.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(category.icon, color: category.color, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(category.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
                        Text(category.subtitle, style: const TextStyle(color: AppTheme.textMuted, fontSize: 11.5)),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: (configured > 0 ? AppTheme.success : AppTheme.textMuted).withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '$configured/${fields.length}',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: configured > 0 ? AppTheme.success : AppTheme.textMuted,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(expanded ? Icons.expand_less : Icons.expand_more, color: AppTheme.textMuted),
                ],
              ),
            ),
          ),
          if (expanded) ...[
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
              child: Column(
                children: [
                  for (var i = 0; i < fields.length; i++) ...[
                    _buildEnvField(fields[i]),
                    if (i < fields.length - 1) const SizedBox(height: 14),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildEnvField(EnvFieldSpec spec) {
    final ctrl = _envCtrls[spec.key]!;
    final revealed = _revealedKeys.contains(spec.key);

    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: ctrl,
      builder: (context, value, _) {
        final hasValue = value.text.trim().isNotEmpty;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: hasValue ? AppTheme.success : AppTheme.textMuted.withValues(alpha: 0.4),
                  ),
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    spec.label,
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                  ),
                ),
                Text(
                  spec.key,
                  style: const TextStyle(
                    color: AppTheme.textMuted,
                    fontSize: 10.5,
                    fontFamily: 'monospace',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            TextField(
              controller: ctrl,
              obscureText: spec.isSecret && !revealed,
              keyboardType: spec.isUrl ? TextInputType.url : TextInputType.text,
              enableSuggestions: !spec.isSecret,
              autocorrect: false,
              decoration: InputDecoration(
                hintText: spec.hint,
                helperText: spec.helper,
                isDense: true,
                suffixIcon: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (spec.isSecret)
                      IconButton(
                        tooltip: revealed ? 'Hide' : 'Show',
                        icon: Icon(
                          revealed ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                          size: 18,
                          color: AppTheme.textMuted,
                        ),
                        onPressed: () {
                          setState(() {
                            if (revealed) {
                              _revealedKeys.remove(spec.key);
                            } else {
                              _revealedKeys.add(spec.key);
                            }
                          });
                        },
                      ),
                    IconButton(
                      tooltip: 'Paste',
                      icon: const Icon(Icons.content_paste_rounded, size: 17, color: AppTheme.textMuted),
                      onPressed: () => _pasteIntoController(ctrl, spec.label),
                    ),
                    if (hasValue)
                      IconButton(
                        tooltip: 'Clear',
                        icon: const Icon(Icons.close, size: 17, color: AppTheme.textMuted),
                        onPressed: ctrl.clear,
                      ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildCustomEnvCard(RuntimeEnvState envState) {
    final entries = envState.customValues.entries.toList();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: AppTheme.warning.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.extension_outlined, color: AppTheme.warning, size: 20),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Custom Variables', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
                      Text(
                        'Store extra KEY=VALUE pairs securely on device',
                        style: TextStyle(color: AppTheme.textMuted, fontSize: 11.5),
                      ),
                    ],
                  ),
                ),
                IconButton.filledTonal(
                  tooltip: 'Add variable',
                  onPressed: () => _openCustomEntryDialog(),
                  icon: const Icon(Icons.add, size: 18),
                ),
              ],
            ),
            if (entries.isEmpty) ...[
              const SizedBox(height: 10),
              const Text(
                'No custom variables yet. Tap + or Import .env to add more.',
                style: TextStyle(color: AppTheme.textMuted, fontSize: 12),
              ),
            ] else ...[
              const SizedBox(height: 10),
              ...entries.map(
                (entry) => Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppTheme.glassBorder),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              entry.key,
                              style: const TextStyle(
                                fontFamily: 'monospace',
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                                color: AppTheme.accent,
                              ),
                            ),
                            Text(
                              '•' * (entry.value.length.clamp(6, 18)),
                              style: const TextStyle(color: AppTheme.textMuted, fontSize: 12),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Edit',
                        icon: const Icon(Icons.edit_outlined, size: 17, color: AppTheme.textMuted),
                        onPressed: () => _openCustomEntryDialog(
                          initialKey: entry.key,
                          initialValue: entry.value,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Delete',
                        icon: const Icon(Icons.delete_outline, size: 17, color: AppTheme.error),
                        onPressed: () async {
                          await ref.read(runtimeEnvProvider.notifier).removeCustomEntry(entry.key);
                          _showSnack('Removed ${entry.key}');
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
