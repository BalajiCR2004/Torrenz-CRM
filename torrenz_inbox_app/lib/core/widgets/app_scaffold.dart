import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class AppShell extends StatelessWidget {
  final Widget child;
  final String currentPath;
  const AppShell({super.key, required this.child, required this.currentPath});

  int _bottomIndex() {
    if (currentPath.startsWith('/inbox')) return 1;
    if (currentPath.startsWith('/customers')) return 2;
    if (currentPath.startsWith('/products')) return 3;
    if (currentPath.startsWith('/orders')) return 4;
    return 0;
  }

  void _onBottomTap(BuildContext context, int index) {
    switch (index) {
      case 0:
        context.go('/dashboard');
        break;
      case 1:
        context.go('/inbox');
        break;
      case 2:
        context.go('/customers');
        break;
      case 3:
        context.go('/products');
        break;
      case 4:
        context.go('/orders');
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Torrenz Inbox'),
        actions: [
          IconButton(
            icon: const Icon(Icons.auto_awesome),
            tooltip: 'AI Playground',
            onPressed: () => context.go('/ai-playground'),
          ),
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            tooltip: 'Settings',
            onPressed: () => context.go('/settings'),
          ),
        ],
      ),
      drawer: Drawer(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            DrawerHeader(
              decoration: BoxDecoration(color: Theme.of(context).colorScheme.primaryContainer),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Icon(Icons.chat_bubble_rounded, size: 36, color: Theme.of(context).colorScheme.primary),
                  const SizedBox(height: 8),
                  Text('Torrenz Inbox', style: Theme.of(context).textTheme.titleLarge),
                  Text('WhatsApp AI CRM', style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
            _drawerItem(context, Icons.dashboard_outlined, 'Dashboard', '/dashboard'),
            _drawerItem(context, Icons.inbox_outlined, 'Live WhatsApp Inbox', '/inbox'),
            _drawerItem(context, Icons.people_outline, 'Customers', '/customers'),
            _drawerItem(context, Icons.inventory_2_outlined, 'Products', '/products'),
            _drawerItem(context, Icons.category_outlined, 'Categories', '/categories'),
            _drawerItem(context, Icons.receipt_long_outlined, 'Orders & Sales', '/orders'),
            const Divider(),
            _drawerItem(context, Icons.quiz_outlined, 'FAQ Management', '/faqs'),
            _drawerItem(context, Icons.tune_outlined, 'AI Configuration', '/ai-config'),
            _drawerItem(context, Icons.science_outlined, 'AI Playground', '/ai-playground'),
            _drawerItem(context, Icons.account_tree_outlined, 'Flows & Groups', '/flows'),
            _drawerItem(context, Icons.analytics_outlined, 'Analytics', '/analytics'),
            const Divider(),
            _drawerItem(context, Icons.badge_outlined, 'Staff Management', '/staff'),
            _drawerItem(context, Icons.phone_android_outlined, 'WhatsApp Integration', '/whatsapp'),
            _drawerItem(context, Icons.monitor_heart_outlined, 'System Monitoring', '/monitoring'),
            _drawerItem(context, Icons.history_outlined, 'Audit Logs', '/audit-logs'),
            _drawerItem(context, Icons.settings_outlined, 'Settings', '/settings'),
          ],
        ),
      ),
      body: child,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _bottomIndex(),
        onDestinationSelected: (i) => _onBottomTap(context, i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.dashboard_outlined), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.inbox_outlined), label: 'Inbox'),
          NavigationDestination(icon: Icon(Icons.people_outline), label: 'Customers'),
          NavigationDestination(icon: Icon(Icons.inventory_2_outlined), label: 'Products'),
          NavigationDestination(icon: Icon(Icons.receipt_long_outlined), label: 'Orders'),
        ],
      ),
    );
  }

  Widget _drawerItem(BuildContext context, IconData icon, String title, String route) {
    final selected = currentPath == route;
    return ListTile(
      leading: Icon(icon),
      title: Text(title),
      selected: selected,
      onTap: () {
        Navigator.pop(context);
        context.go(route);
      },
    );
  }
}
