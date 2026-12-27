import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/dio_client.dart';

class WhatsAppScreen extends ConsumerStatefulWidget {
  const WhatsAppScreen({super.key});

  @override
  ConsumerState<WhatsAppScreen> createState() => _WhatsAppScreenState();
}

class _WhatsAppScreenState extends ConsumerState<WhatsAppScreen> {
  final _phoneCtrl = TextEditingController(text: '+919876543210');
  final _nameCtrl = TextEditingController(text: 'Karthik');
  final _msgCtrl = TextEditingController();
  bool _sending = false;

  Future<void> _simulate() async {
    if (_msgCtrl.text.trim().isEmpty) return;
    setState(() => _sending = true);
    try {
      await ref.read(dioProvider).post('/whatsapp/simulate/', data: {
        'phone': _phoneCtrl.text.trim(),
        'name': _nameCtrl.text.trim(),
        'message': _msgCtrl.text.trim(),
      });
      _msgCtrl.clear();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Simulated message sent! Check Live Inbox.')),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('WhatsApp Integration', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        const Text('Simulate an incoming WhatsApp customer message locally without Meta credentials.'),
        const SizedBox(height: 16),
        TextField(controller: _phoneCtrl, decoration: const InputDecoration(labelText: 'Customer Phone')),
        const SizedBox(height: 12),
        TextField(controller: _nameCtrl, decoration: const InputDecoration(labelText: 'Customer Name')),
        const SizedBox(height: 12),
        TextField(
          controller: _msgCtrl,
          maxLines: 3,
          decoration: const InputDecoration(labelText: 'Incoming Message'),
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: _sending ? null : _simulate,
          icon: const Icon(Icons.send),
          label: Text(_sending ? 'Simulating...' : 'Simulate Incoming Message'),
        ),
      ],
    );
  }
}
