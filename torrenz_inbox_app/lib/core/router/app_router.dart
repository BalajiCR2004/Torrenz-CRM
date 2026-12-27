import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../features/ai_config/presentation/ai_config_screen.dart';
import '../../features/ai_playground/presentation/ai_playground_screen.dart';
import '../../features/auth/presentation/auth_provider.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/dashboard/presentation/dashboard_screen.dart';
import '../../features/flows/presentation/flows_screen.dart';
import '../../features/inbox/presentation/conversation_screen.dart';
import '../../features/inbox/presentation/inbox_screen.dart';
import '../../features/monitoring/presentation/monitoring_screen.dart';
import '../../features/settings/presentation/settings_screen.dart';
import '../../features/whatsapp/presentation/whatsapp_screen.dart';
import '../widgets/app_scaffold.dart';
import '../widgets/resource_list_screen.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final auth = ref.watch(authProvider);

  return GoRouter(
    initialLocation: '/login',
    redirect: (context, state) {
      final loggingIn = state.matchedLocation == '/login';
      if (!auth.isAuthenticated && !loggingIn) return '/login';
      if (auth.isAuthenticated && loggingIn) return '/dashboard';
      return null;
    },
    routes: [
      GoRoute(path: '/login', builder: (_, __) => const LoginScreen()),
      GoRoute(
        path: '/inbox/:id',
        builder: (_, state) => ConversationScreen(
          conversationId: int.parse(state.pathParameters['id']!),
          conversation: state.extra as Map<String, dynamic>?,
        ),
      ),
      ShellRoute(
        builder: (context, state, child) => AppShell(currentPath: state.matchedLocation, child: child),
        routes: [
          GoRoute(path: '/dashboard', builder: (_, __) => const DashboardScreen()),
          GoRoute(path: '/inbox', builder: (_, __) => const InboxScreen()),
          GoRoute(
            path: '/customers',
            builder: (_, __) => ResourceListScreen(
              endpoint: '/customers/',
              title: 'Customers',
              icon: Icons.people_outline,
              itemTitle: (c) => c['name']?.toString().isNotEmpty == true ? c['name'] : (c['phone'] ?? ''),
              itemSubtitle: (c) => '${c['phone']} • Lang: ${c['preferred_language']}',
            ),
          ),
          GoRoute(
            path: '/products',
            builder: (_, __) => ResourceListScreen(
              endpoint: '/catalog/products/',
              title: 'Products',
              icon: Icons.inventory_2_outlined,
              itemTitle: (p) => p['name'] ?? '',
              itemSubtitle: (p) => '₹${p['price']} • Stock: ${p['stock']} • Warranty: ${p['warranty_months']}m',
            ),
          ),
          GoRoute(
            path: '/categories',
            builder: (_, __) => ResourceListScreen(
              endpoint: '/catalog/categories/',
              title: 'Categories',
              icon: Icons.category_outlined,
              itemTitle: (c) => c['name'] ?? '',
              itemSubtitle: (c) => '${c['product_count'] ?? 0} products',
            ),
          ),
          GoRoute(
            path: '/orders',
            builder: (_, __) => ResourceListScreen(
              endpoint: '/orders/',
              title: 'Orders',
              icon: Icons.receipt_long_outlined,
              itemTitle: (o) => 'Order #${o['id']} • ${o['customer_name'] ?? o['customer_phone'] ?? ''}',
              itemSubtitle: (o) => '${o['status']} • ₹${o['total_amount']}',
            ),
          ),
          GoRoute(
            path: '/faqs',
            builder: (_, __) => ResourceListScreen(
              endpoint: '/faqs/',
              title: 'FAQs',
              icon: Icons.quiz_outlined,
              itemTitle: (f) => f['question'] ?? '',
              itemSubtitle: (f) => f['answer'] ?? '',
            ),
          ),
          GoRoute(path: '/ai-config', builder: (_, __) => const AiConfigScreen()),
          GoRoute(path: '/ai-playground', builder: (_, __) => const AiPlaygroundScreen()),
          GoRoute(path: '/flows', builder: (_, __) => const FlowsScreen()),
          GoRoute(path: '/analytics', builder: (_, __) => const DashboardScreen()),
          GoRoute(
            path: '/staff',
            builder: (_, __) => ResourceListScreen(
              endpoint: '/auth/staff/',
              title: 'Staff',
              icon: Icons.badge_outlined,
              itemTitle: (u) => u['email'] ?? '',
              itemSubtitle: (u) => 'Role: ${u['role']} • Active: ${u['is_active']}',
            ),
          ),
          GoRoute(path: '/whatsapp', builder: (_, __) => const WhatsAppScreen()),
          GoRoute(path: '/monitoring', builder: (_, __) => const MonitoringScreen()),
          GoRoute(
            path: '/audit-logs',
            builder: (_, __) => ResourceListScreen(
              endpoint: '/audit-logs/',
              title: 'Audit Logs',
              icon: Icons.history_outlined,
              itemTitle: (l) => '${l['action']} (${l['entity']})',
              itemSubtitle: (l) => '${l['user_email']} • ${l['created_at']}',
            ),
          ),
          GoRoute(path: '/settings', builder: (_, __) => const SettingsScreen()),
        ],
      ),
    ],
  );
});
