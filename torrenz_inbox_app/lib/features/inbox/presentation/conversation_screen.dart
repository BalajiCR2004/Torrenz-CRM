import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import '../../../core/config/app_config.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/widgets/state_views.dart';

class ConversationScreen extends ConsumerStatefulWidget {
  final int conversationId;
  final Map<String, dynamic>? conversation;
  const ConversationScreen({super.key, required this.conversationId, this.conversation});

  @override
  ConsumerState<ConversationScreen> createState() => _ConversationScreenState();
}

class _ConversationScreenState extends ConsumerState<ConversationScreen> {
  final _msgCtrl = TextEditingController();
  WebSocketChannel? _channel;
  List<dynamic> _messages = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadMessages();
    _connectWs();
  }

  Future<void> _loadMessages() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await ref.read(dioProvider).get('/inbox/conversations/${widget.conversationId}/messages/');
      setState(() {
        _messages = List<dynamic>.from(res.data);
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = 'Failed to load messages: $e';
        _loading = false;
      });
    }
  }

  void _connectWs() {
    try {
      final wsUrl = ref.read(wsBaseUrlProvider);
      _channel = WebSocketChannel.connect(Uri.parse('$wsUrl/ws/inbox/'));
      _channel!.stream.listen((raw) {
        final data = jsonDecode(raw);
        if (data['conversation_id'] == widget.conversationId && data['message'] != null) {
          setState(() => _messages.add(data['message']));
        }
      });
    } catch (_) {}
  }

  Future<void> _send() async {
    final text = _msgCtrl.text.trim();
    if (text.isEmpty) return;
    _msgCtrl.clear();
    await ref.read(dioProvider).post(
      '/inbox/conversations/${widget.conversationId}/send_message/',
      data: {'content': text},
    );
  }

  Future<void> _claim() async {
    await ref.read(dioProvider).post('/inbox/conversations/${widget.conversationId}/claim/');
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Conversation claimed (Human Mode)')));
    }
  }

  Future<void> _releaseToAi() async {
    await ref.read(dioProvider).post('/inbox/conversations/${widget.conversationId}/release_to_ai/');
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Released back to AI')));
    }
  }

  void _showCustomerPanel() {
    final c = widget.conversation ?? {};
    showModalBottomSheet(
      context: context,
      builder: (_) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Customer Info', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            Text('Name: ${c['customer_name'] ?? 'Unknown'}'),
            Text('Phone: ${c['customer_phone'] ?? 'Unknown'}'),
            Text('Language: ${c['customer_language'] ?? 'EN'}'),
            Text('Mode: ${c['mode'] ?? 'AI'}'),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _channel?.sink.close();
    _msgCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.conversation?['customer_name'] ?? 'Chat #${widget.conversationId}';
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          IconButton(icon: const Icon(Icons.info_outline), onPressed: _showCustomerPanel),
          PopupMenuButton<String>(
            onSelected: (v) => v == 'claim' ? _claim() : _releaseToAi(),
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'claim', child: Text('Claim (Human Takeover)')),
              PopupMenuItem(value: 'ai', child: Text('Release to AI')),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: _loading
                ? const LoadingView()
                : _error != null
                    ? ErrorView(message: _error!, onRetry: _loadMessages)
                    : ListView.builder(
                        padding: const EdgeInsets.all(12),
                        itemCount: _messages.length,
                        itemBuilder: (_, i) {
                          final m = _messages[i];
                          final isCustomer = m['sender_type'] == 'CUSTOMER';
                          return Align(
                            alignment: isCustomer ? Alignment.centerLeft : Alignment.centerRight,
                            child: Container(
                              margin: const EdgeInsets.symmetric(vertical: 4),
                              padding: const EdgeInsets.all(12),
                              constraints: const BoxConstraints(maxWidth: 290),
                              decoration: BoxDecoration(
                                color: isCustomer
                                    ? Theme.of(context).colorScheme.surfaceContainerHighest
                                    : Theme.of(context).colorScheme.primaryContainer,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${m['sender_type']} • ${m['detected_lang'] ?? 'EN'}',
                                    style: Theme.of(context).textTheme.labelSmall,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(m['content'] ?? ''),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _msgCtrl,
                      decoration: const InputDecoration(hintText: 'Type a reply...'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(onPressed: _send, icon: const Icon(Icons.send)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
