import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/state_views.dart';

final conversationsProvider = FutureProvider<List<dynamic>>((ref) async {
  final res = await ref.watch(dioProvider).get('/inbox/conversations/');
  final data = res.data;
  if (data is Map && data['results'] is List) return data['results'];
  return List<dynamic>.from(data);
});

class InboxScreen extends ConsumerWidget {
  const InboxScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final convsAsync = ref.watch(conversationsProvider);

    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(conversationsProvider),
      child: convsAsync.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(
          message: 'Failed to load conversations.\n$e',
          onRetry: () => ref.invalidate(conversationsProvider),
        ),
        data: (convs) {
          if (convs.isEmpty) {
            return ListView(
              children: const [
                SizedBox(height: 120),
                Center(child: Text('No conversations yet. Use Simulator to test!')),
              ],
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(12),
            itemCount: convs.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, i) {
              final c = convs[i];
              final isHuman = c['mode'] == 'HUMAN';
              final name = (c['customer_name'] ?? c['customer_phone'] ?? 'Customer').toString();
              return Card(
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  leading: CircleAvatar(
                    backgroundColor: AppTheme.primary.withValues(alpha: 0.25),
                    child: Text(
                      name.substring(0, 1).toUpperCase(),
                      style: const TextStyle(color: AppTheme.accent, fontWeight: FontWeight.bold),
                    ),
                  ),
                  title: Text(name, style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(
                    c['last_message'] ?? 'No messages',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: AppTheme.textMuted),
                  ),
                  trailing: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: (isHuman ? AppTheme.warning : AppTheme.primary).withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      isHuman ? 'HUMAN' : 'AI',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: isHuman ? AppTheme.warning : AppTheme.accent,
                      ),
                    ),
                  ),
                  onTap: () => context.push('/inbox/${c['id']}', extra: c),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
