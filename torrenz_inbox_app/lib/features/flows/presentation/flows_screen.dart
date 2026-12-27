import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/widgets/state_views.dart';

class FlowsScreen extends ConsumerStatefulWidget {
  const FlowsScreen({super.key});

  @override
  ConsumerState<FlowsScreen> createState() => _FlowsScreenState();
}

class _FlowsScreenState extends ConsumerState<FlowsScreen> with SingleTickerProviderStateMixin {
  late TabController _tabCtrl;
  List<dynamic> _flows = [];
  List<dynamic> _submissions = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 2, vsync: this);
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final dio = ref.read(dioProvider);
      final fRes = await dio.get('/flows/definitions/');
      final sRes = await dio.get('/flows/submissions/');
      setState(() {
        _flows = fRes.data is Map ? fRes.data['results'] : List<dynamic>.from(fRes.data);
        _submissions = sRes.data is Map ? sRes.data['results'] : List<dynamic>.from(sRes.data);
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = 'Failed to load flows: $e';
        _loading = false;
      });
    }
  }

  Future<void> _createFlowDialog() async {
    final nameCtrl = TextEditingController(text: 'Bajaj EMI Eligibility');
    final kwCtrl = TextEditingController(text: 'bajaj,emi,eligibility');
    final fieldsCtrl = TextEditingController(text: 'phone_number,console_name,console_price');
    final groupCtrl = TextEditingController(text: 'Bajaj Group');
    final tplCtrl = TextEditingController(
      text: 'New {{flow_name}} Request:\nPhone: {{phone_number}}\nConsole: {{console_name}}\nPrice: ₹{{console_price}}',
    );

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('New Workflow Flow'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Flow Name')),
              const SizedBox(height: 8),
              TextField(controller: kwCtrl, decoration: const InputDecoration(labelText: 'Trigger Keywords (comma-separated)')),
              const SizedBox(height: 8),
              TextField(controller: fieldsCtrl, decoration: const InputDecoration(labelText: 'Required Fields (comma-separated)')),
              const SizedBox(height: 8),
              TextField(controller: groupCtrl, decoration: const InputDecoration(labelText: 'Target Group Name')),
              const SizedBox(height: 8),
              TextField(controller: tplCtrl, maxLines: 3, decoration: const InputDecoration(labelText: 'Group Message Template')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Create')),
        ],
      ),
    );

    if (ok == true) {
      await ref.read(dioProvider).post('/flows/definitions/', data: {
        'name': nameCtrl.text.trim(),
        'trigger_keywords': kwCtrl.text.trim(),
        'required_fields': fieldsCtrl.text.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList(),
        'target_group_name': groupCtrl.text.trim(),
        'group_message_template': tplCtrl.text.trim(),
      });
      _load();
    }
  }

  Future<void> _replySubmissionDialog(Map<String, dynamic> sub) async {
    final replyCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Group Reply (${sub['target_group_name']})'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(sub['rendered_group_message'] ?? '', style: Theme.of(ctx).textTheme.bodySmall),
            const SizedBox(height: 12),
            TextField(
              controller: replyCtrl,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Group Reply (sent to customer)'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Send to Customer')),
        ],
      ),
    );

    if (ok == true && replyCtrl.text.trim().isNotEmpty) {
      await ref.read(dioProvider).post('/flows/submissions/${sub['id']}/reply/', data: {
        'reply': replyCtrl.text.trim(),
      });
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Flows & Group Dispatch'),
        bottom: TabBar(
          controller: _tabCtrl,
          tabs: const [
            Tab(text: 'Flows'),
            Tab(text: 'Submissions'),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _createFlowDialog,
        child: const Icon(Icons.add),
      ),
      body: _loading
          ? const LoadingView()
          : _error != null
              ? ErrorView(message: _error!, onRetry: _load)
              : TabBarView(
                  controller: _tabCtrl,
                  children: [
                    RefreshIndicator(
                      onRefresh: _load,
                      child: ListView.builder(
                        padding: const EdgeInsets.all(12),
                        itemCount: _flows.length,
                        itemBuilder: (_, i) {
                          final f = _flows[i];
                          return Card(
                            child: ListTile(
                              title: Text(f['name'] ?? ''),
                              subtitle: Text('Group: ${f['target_group_name']} • Keywords: ${f['trigger_keywords']}'),
                              trailing: Switch(
                                value: f['is_active'] == true,
                                onChanged: (v) async {
                                  await ref.read(dioProvider).patch('/flows/definitions/${f['id']}/', data: {'is_active': v});
                                  _load();
                                },
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    RefreshIndicator(
                      onRefresh: _load,
                      child: ListView.builder(
                        padding: const EdgeInsets.all(12),
                        itemCount: _submissions.length,
                        itemBuilder: (_, i) {
                          final s = _submissions[i];
                          return Card(
                            child: ListTile(
                              title: Text('${s['flow_name']} • ${s['customer_name'] ?? 'Customer'}'),
                              subtitle: Text('${s['status']} • ${s['rendered_group_message']}'),
                              trailing: s['status'] != 'COMPLETED'
                                  ? FilledButton.tonal(
                                      onPressed: () => _replySubmissionDialog(Map<String, dynamic>.from(s)),
                                      child: const Text('Reply'),
                                    )
                                  : const Icon(Icons.check_circle, color: Colors.green),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
    );
  }
}
