import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/widgets/state_views.dart';

class AiConfigScreen extends ConsumerStatefulWidget {
  const AiConfigScreen({super.key});

  @override
  ConsumerState<AiConfigScreen> createState() => _AiConfigScreenState();
}

class _AiConfigScreenState extends ConsumerState<AiConfigScreen> {
  final _promptCtrl = TextEditingController();
  final _modelCtrl = TextEditingController();
  bool _enabled = true;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await ref.read(dioProvider).get('/ai/config/');
      _promptCtrl.text = res.data['system_prompt'] ?? '';
      _modelCtrl.text = res.data['model'] ?? 'gpt-4o-mini';
      _enabled = res.data['is_enabled'] ?? true;
      setState(() => _loading = false);
    } catch (e) {
      setState(() {
        _error = 'Failed to load AI config: $e';
        _loading = false;
      });
    }
  }

  Future<void> _save() async {
    await ref.read(dioProvider).put('/ai/config/', data: {
      'model': _modelCtrl.text.trim(),
      'system_prompt': _promptCtrl.text.trim(),
      'is_enabled': _enabled,
    });
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('AI Configuration saved')));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const LoadingView();
    if (_error != null) return ErrorView(message: _error!, onRetry: _load);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('AI Configuration', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),
        SwitchListTile(
          title: const Text('Enable AI Auto-Replies'),
          value: _enabled,
          onChanged: (v) => setState(() => _enabled = v),
        ),
        const SizedBox(height: 12),
        TextField(controller: _modelCtrl, decoration: const InputDecoration(labelText: 'OpenAI Model')),
        const SizedBox(height: 12),
        TextField(
          controller: _promptCtrl,
          maxLines: 5,
          decoration: const InputDecoration(labelText: 'System Prompt'),
        ),
        const SizedBox(height: 16),
        FilledButton(onPressed: _save, child: const Text('Save Configuration')),
      ],
    );
  }
}
