import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/state_views.dart';

final dashboardProvider = FutureProvider<Map<String, dynamic>>((ref) async {
  final dio = ref.watch(dioProvider);
  final summary = await dio.get('/analytics/summary/');
  bool aiEnabled = true;
  try {
    final aiRes = await dio.get('/ai/config/');
    aiEnabled = aiRes.data['is_enabled'] ?? true;
  } catch (_) {}
  return {
    ...Map<String, dynamic>.from(summary.data),
    'ai_enabled': aiEnabled,
  };
});

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  bool? _aiOverride;

  Future<void> _toggleAutoReply(bool value) async {
    setState(() => _aiOverride = value);
    try {
      await ref.read(dioProvider).put('/ai/config/', data: {'is_enabled': value});
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(value ? 'Auto-replies turned ON' : 'Auto-replies turned OFF')),
        );
      }
    } catch (e) {
      setState(() => _aiOverride = !value);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dataAsync = ref.watch(dashboardProvider);

    return RefreshIndicator(
      onRefresh: () async {
        _aiOverride = null;
        ref.invalidate(dashboardProvider);
      },
      child: dataAsync.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(
          message: 'Could not load dashboard metrics.\n$e',
          onRetry: () => ref.invalidate(dashboardProvider),
        ),
        data: (d) {
          final aiEnabled = _aiOverride ?? (d['ai_enabled'] == true);
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF4C1D95), Color(0xFF1E1B4B), Color(0xFF17171A)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppTheme.primaryGlow.withValues(alpha: 0.35)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Torrenz Command',
                              style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'PlayStation Shop • WhatsApp AI CRM',
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppTheme.accent),
                            ),
                          ],
                        ),
                        FilledButton.icon(
                          onPressed: () => context.go('/inbox'),
                          icon: const Icon(Icons.inbox_rounded, size: 18),
                          label: const Text('Inbox'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: (aiEnabled ? AppTheme.success : AppTheme.error).withValues(alpha: 0.4)),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Icon(
                                aiEnabled ? Icons.smart_toy_rounded : Icons.pause_circle_outline,
                                color: aiEnabled ? AppTheme.success : AppTheme.error,
                                size: 20,
                              ),
                              const SizedBox(width: 10),
                              Text(
                                aiEnabled ? 'Auto-Replies: ON' : 'Auto-Replies: OFF',
                                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                              ),
                            ],
                          ),
                          Switch(
                            value: aiEnabled,
                            activeThumbColor: AppTheme.success,
                            onChanged: _toggleAutoReply,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 1.65,
                children: [
                  _kpiCard(context, 'Open Chats', '${d['open_conversations'] ?? 0}', Icons.chat_bubble_outline, AppTheme.accent),
                  _kpiCard(context, 'Human Takeover', '${d['human_takeover_count'] ?? 0}', Icons.support_agent, AppTheme.warning),
                  _kpiCard(context, 'Customers', '${d['customers_count'] ?? 0}', Icons.people_outline, AppTheme.success),
                  _kpiCard(context, 'Revenue', '₹${d['total_revenue'] ?? 0}', Icons.currency_rupee, AppTheme.primaryGlow),
                ],
              ),
              const SizedBox(height: 22),
              Text('Automation & AI', style: Theme.of(context).textTheme.titleSmall?.copyWith(color: AppTheme.textMuted)),
              const SizedBox(height: 8),
              _actionRow(context, Icons.account_tree_outlined, 'Flows & Group Dispatch', 'Bajaj EMI & custom templates', '/flows'),
              _actionRow(context, Icons.auto_awesome, 'AI Playground', 'Test live Gemini & Flow replies', '/ai-playground'),
              _actionRow(context, Icons.phone_android, 'WhatsApp Simulator', 'Simulate incoming customer chats', '/whatsapp'),
              _actionRow(context, Icons.tune_outlined, 'AI Configuration', 'Edit system prompt & model', '/ai-config'),
              const SizedBox(height: 16),
              Text('Administration', style: Theme.of(context).textTheme.titleSmall?.copyWith(color: AppTheme.textMuted)),
              const SizedBox(height: 8),
              _actionRow(context, Icons.quiz_outlined, 'FAQ Management', 'Manage store FAQs', '/faqs'),
              _actionRow(context, Icons.badge_outlined, 'Staff Management', 'Owner, Admin & Staff roles', '/staff'),
              _actionRow(context, Icons.monitor_heart_outlined, 'System Health', 'PostgreSQL, Redis & WhatsApp', '/monitoring'),
              _actionRow(context, Icons.history_outlined, 'Audit Logs', 'Track staff & system actions', '/audit-logs'),
            ],
          );
        },
      ),
    );
  }

  Widget _kpiCard(BuildContext context, String title, String value, IconData icon, Color color) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(value, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                  Text(title, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppTheme.textMuted), overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _actionRow(BuildContext context, IconData icon, String title, String subtitle, String route) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: AppTheme.primary.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: AppTheme.accent, size: 20),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
        subtitle: Text(subtitle, style: const TextStyle(color: AppTheme.textMuted, fontSize: 12)),
        trailing: const Icon(Icons.chevron_right, color: AppTheme.textMuted),
        onTap: () => context.go(route),
      ),
    );
  }
}
