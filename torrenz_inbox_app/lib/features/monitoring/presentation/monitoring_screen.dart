import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/widgets/state_views.dart';

final healthProvider = FutureProvider<Map<String, dynamic>>((ref) async {
  final res = await ref.watch(dioProvider).get('/monitoring/health/');
  return Map<String, dynamic>.from(res.data);
});

class MonitoringScreen extends ConsumerWidget {
  const MonitoringScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(healthProvider);
    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(healthProvider),
      child: async.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(message: 'Health check failed: $e', onRetry: () => ref.invalidate(healthProvider)),
        data: (d) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text('System Monitoring', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            Card(child: ListTile(title: const Text('Overall Status'), trailing: Text('${d['status']}'))),
            Card(child: ListTile(title: const Text('PostgreSQL'), trailing: Text('${d['postgres']}'))),
            Card(child: ListTile(title: const Text('Redis'), trailing: Text('${d['redis']}'))),
            Card(child: ListTile(title: const Text('WhatsApp Mode'), trailing: Text('${d['whatsapp_mode']}'))),
          ],
        ),
      ),
    );
  }
}
