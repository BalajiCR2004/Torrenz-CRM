import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/theme/app_theme.dart';

class AiPlaygroundScreen extends ConsumerStatefulWidget {
  const AiPlaygroundScreen({super.key});

  @override
  ConsumerState<AiPlaygroundScreen> createState() => _AiPlaygroundScreenState();
}

class _AiPlaygroundScreenState extends ConsumerState<AiPlaygroundScreen> {
  final _ctrl = TextEditingController();
  bool _loading = false;
  Map<String, dynamic>? _result;
  String? _error;

  static const _samples = [
    'enaku bajaj panni tara mudiyuma bro for ps4 pro',
    'PS5 Slim price enna bro?',
    'DualSense controller available hai kya?',
  ];

  Future<void> _testAi([String? preset]) async {
    if (preset != null) _ctrl.text = preset;
    final msg = _ctrl.text.trim();
    if (msg.isEmpty) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await ref.read(dioProvider).post('/ai/playground/', data: {'message': msg});
      setState(() {
        _result = Map<String, dynamic>.from(res.data);
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = 'Error: $e';
        _loading = false;
      });
    }
  }

  TextSpan _formatBold(String text, TextStyle? base) {
    final parts = text.split('**');
    return TextSpan(
      style: base,
      children: [
        for (var i = 0; i < parts.length; i++)
          TextSpan(
            text: parts[i],
            style: i.isOdd ? const TextStyle(fontWeight: FontWeight.bold, color: AppTheme.accent) : null,
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF3B0764), Color(0xFF17171A)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppTheme.glassBorder),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppTheme.primary.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.auto_awesome, color: AppTheme.accent),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('AI Playground', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 2),
                    Text(
                      'Test live Supabase-grounded replies & Flows',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppTheme.textMuted),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _samples
              .map((s) => ActionChip(
                    label: Text(s, maxLines: 1, overflow: TextOverflow.ellipsis),
                    onPressed: _loading ? null : () => _testAi(s),
                  ))
              .toList(),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _ctrl,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Customer message',
            hintText: 'Type in English, Tamil, Tanglish, or Hindi...',
          ),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: _loading ? null : () => _testAi(),
          icon: _loading
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : const Icon(Icons.auto_awesome),
          label: Text(_loading ? 'Generating...' : 'Test AI Response'),
        ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          Text(_error!, style: const TextStyle(color: AppTheme.error)),
        ],
        if (_result != null) ...[
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Chip(
                        label: Text('${_result!['detected_language']}', style: const TextStyle(fontSize: 11)),
                        backgroundColor: AppTheme.primary.withValues(alpha: 0.2),
                        visualDensity: VisualDensity.compact,
                      ),
                      if (_result!['flow_triggered'] != null) ...[
                        const SizedBox(width: 8),
                        Chip(
                          label: Text('Flow: ${_result!['flow_triggered']}', style: const TextStyle(fontSize: 11)),
                          backgroundColor: AppTheme.success.withValues(alpha: 0.2),
                          visualDensity: VisualDensity.compact,
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 10),
                  RichText(
                    text: _formatBold(
                      _result!['reply'] ?? '',
                      Theme.of(context).textTheme.bodyMedium?.copyWith(height: 1.5),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}
