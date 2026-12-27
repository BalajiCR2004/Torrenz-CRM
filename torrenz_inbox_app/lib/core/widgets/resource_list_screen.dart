import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../network/dio_client.dart';
import 'state_views.dart';

class ResourceListScreen extends ConsumerStatefulWidget {
  final String endpoint;
  final String title;
  final String Function(Map<String, dynamic>) itemTitle;
  final String Function(Map<String, dynamic>) itemSubtitle;
  final IconData icon;

  const ResourceListScreen({
    super.key,
    required this.endpoint,
    required this.title,
    required this.itemTitle,
    required this.itemSubtitle,
    this.icon = Icons.list_alt,
  });

  @override
  ConsumerState<ResourceListScreen> createState() => _ResourceListScreenState();
}

class _ResourceListScreenState extends ConsumerState<ResourceListScreen> {
  List<dynamic> _items = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  Future<void> _fetch() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await ref.read(dioProvider).get(widget.endpoint);
      final data = res.data;
      setState(() {
        _items = (data is Map && data['results'] is List)
            ? List<dynamic>.from(data['results'])
            : List<dynamic>.from(data);
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = 'Failed to load ${widget.title}: $e';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const LoadingView();
    if (_error != null) return ErrorView(message: _error!, onRetry: _fetch);
    if (_items.isEmpty) {
      return RefreshIndicator(
        onRefresh: _fetch,
        child: ListView(
          children: [
            const SizedBox(height: 120),
            Center(child: Text('No ${widget.title.toLowerCase()} found.')),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _fetch,
      child: ListView.separated(
        padding: const EdgeInsets.all(12),
        itemCount: _items.length,
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (_, i) {
          final item = Map<String, dynamic>.from(_items[i]);
          return Card(
            child: ListTile(
              leading: Icon(widget.icon, color: Theme.of(context).colorScheme.primary),
              title: Text(widget.itemTitle(item)),
              subtitle: Text(widget.itemSubtitle(item)),
            ),
          );
        },
      ),
    );
  }
}
