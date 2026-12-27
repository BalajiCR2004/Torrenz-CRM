import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/presentation/auth_provider.dart';

void main() {
  runApp(const ProviderScope(child: TorrenzInboxApp()));
}

class TorrenzInboxApp extends ConsumerStatefulWidget {
  const TorrenzInboxApp({super.key});

  @override
  ConsumerState<TorrenzInboxApp> createState() => _TorrenzInboxAppState();
}

class _TorrenzInboxAppState extends ConsumerState<TorrenzInboxApp> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(authProvider.notifier).checkSession());
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(routerProvider);
    return MaterialApp.router(
      title: 'Torrenz Inbox',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark(),
      routerConfig: router,
    );
  }
}
