import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/state_views.dart';
import 'flow_detail_sheets.dart';
import 'flow_editor_sheet.dart';
import 'flow_helpers.dart';

enum _FlowFilter { all, active, paused }

enum _SubmissionFilter { all, pending, completed }

class FlowsScreen extends ConsumerStatefulWidget {
  const FlowsScreen({super.key});

  @override
  ConsumerState<FlowsScreen> createState() => _FlowsScreenState();
}

class _FlowsScreenState extends ConsumerState<FlowsScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabCtrl;
  final _flowSearchCtrl = TextEditingController();
  final _subSearchCtrl = TextEditingController();

  List<Map<String, dynamic>> _flows = [];
  List<Map<String, dynamic>> _submissions = [];
  bool _loading = true;
  bool _refreshing = false;
  String? _error;

  _FlowFilter _flowFilter = _FlowFilter.all;
  _SubmissionFilter _subFilter = _SubmissionFilter.all;
  int _activeTab = 0;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 2, vsync: this);
    _tabCtrl.addListener(() {
      if (!_tabCtrl.indexIsChanging && _activeTab != _tabCtrl.index && mounted) {
        setState(() => _activeTab = _tabCtrl.index);
      }
    });
    _flowSearchCtrl.addListener(() => setState(() {}));
    _subSearchCtrl.addListener(() => setState(() {}));
    _load();
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    _flowSearchCtrl.dispose();
    _subSearchCtrl.dispose();
    super.dispose();
  }

  List<Map<String, dynamic>> _extractList(dynamic raw) {
    final list = raw is Map && raw['results'] is List ? raw['results'] as List : List<dynamic>.from(raw as List);
    return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<void> _load({bool silent = false}) async {
    setState(() {
      if (silent) {
        _refreshing = true;
      } else {
        _loading = true;
      }
      _error = null;
    });
    try {
      final dio = ref.read(dioProvider);
      final results = await Future.wait([
        dio.get('/flows/definitions/'),
        dio.get('/flows/submissions/'),
      ]);
      if (!mounted) return;
      setState(() {
        _flows = _extractList(results[0].data);
        _submissions = _extractList(results[1].data);
        _loading = false;
        _refreshing = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Failed to load flows.\n${extractApiError(e)}';
        _loading = false;
        _refreshing = false;
      });
    }
  }

  void _showSnack(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? AppTheme.error : null,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _openEditor({Map<String, dynamic>? flow, bool isDuplicate = false}) async {
    final saved = await showFlowEditorSheet(
      context,
      initialFlow: flow,
      isDuplicate: isDuplicate,
    );
    if (saved != null) {
      final isEdit = flow?['id'] != null && !isDuplicate;
      _showSnack(isEdit ? 'Flow updated' : 'Flow "${saved['name']}" created');
      await _load(silent: true);
    }
  }

  Future<void> _toggleFlow(Map<String, dynamic> flow, bool value) async {
    final idx = _flows.indexWhere((f) => f['id'] == flow['id']);
    if (idx == -1) return;
    final previous = _flows[idx]['is_active'] == true;
    setState(() => _flows[idx] = {..._flows[idx], 'is_active': value});

    try {
      await ref.read(dioProvider).patch(
        '/flows/definitions/${flow['id']}/',
        data: {'is_active': value},
      );
      _showSnack(value ? '"${flow['name']}" enabled' : '"${flow['name']}" paused');
    } catch (e) {
      if (!mounted) return;
      setState(() => _flows[idx] = {..._flows[idx], 'is_active': previous});
      _showSnack('Could not update flow: ${extractApiError(e)}', isError: true);
    }
  }

  Future<void> _deleteFlow(Map<String, dynamic> flow) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Flow?'),
        content: Text(
          'Are you sure you want to delete "${flow['name']}"? This will also remove any linked sessions.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: AppTheme.error),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await ref.read(dioProvider).delete('/flows/definitions/${flow['id']}/');
      _showSnack('Deleted "${flow['name']}"');
      await _load(silent: true);
    } catch (e) {
      _showSnack('Failed to delete flow: ${extractApiError(e)}', isError: true);
    }
  }

  String? _replyTemplateForFlow(String? flowName) {
    if (flowName == null) return null;
    for (final f in _flows) {
      if (f['name']?.toString() == flowName) {
        return f['customer_reply_template']?.toString();
      }
    }
    return null;
  }

  Future<void> _openSubmission(Map<String, dynamic> sub) async {
    final replied = await showSubmissionDetailSheet(
      context,
      submission: sub,
      customerReplyTemplate: _replyTemplateForFlow(sub['flow_name']?.toString()),
    );
    if (replied == true) {
      _showSnack('Reply sent to ${sub['customer_name'] ?? 'customer'}');
      await _load(silent: true);
    }
  }

  int get _activeFlowsCount => _flows.where((f) => f['is_active'] == true).length;
  int get _pendingSubsCount => _submissions.where((s) => s['status'] != 'COMPLETED').length;
  int get _completedSubsCount => _submissions.where((s) => s['status'] == 'COMPLETED').length;

  List<Map<String, dynamic>> get _filteredFlows {
    final q = _flowSearchCtrl.text.trim().toLowerCase();
    return _flows.where((f) {
      final active = f['is_active'] == true;
      if (_flowFilter == _FlowFilter.active && !active) return false;
      if (_flowFilter == _FlowFilter.paused && active) return false;
      if (q.isEmpty) return true;
      final haystack = [
        f['name'] ?? '',
        f['trigger_keywords'] ?? '',
        f['target_group_name'] ?? '',
        parseRequiredFields(f['required_fields']).join(' '),
      ].join(' ').toLowerCase();
      return haystack.contains(q);
    }).toList();
  }

  List<Map<String, dynamic>> get _filteredSubmissions {
    final q = _subSearchCtrl.text.trim().toLowerCase();
    return _submissions.where((s) {
      final completed = s['status'] == 'COMPLETED';
      if (_subFilter == _SubmissionFilter.pending && completed) return false;
      if (_subFilter == _SubmissionFilter.completed && !completed) return false;
      if (q.isEmpty) return true;
      final haystack = [
        s['flow_name'] ?? '',
        s['customer_name'] ?? '',
        s['target_group_name'] ?? '',
        s['rendered_group_message'] ?? '',
        s['group_reply'] ?? '',
      ].join(' ').toLowerCase();
      return haystack.contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: _activeTab == 0 && !_loading && _error == null
          ? FloatingActionButton.extended(
              onPressed: () => _openEditor(),
              icon: const Icon(Icons.add_rounded),
              label: const Text('New Flow'),
            )
          : null,
      body: _loading
          ? const LoadingView(message: 'Loading flows...')
          : _error != null
              ? ErrorView(message: _error!, onRetry: _load)
              : Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                      child: _buildHeader(context),
                    ),
                    const SizedBox(height: 12),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: _buildTabBar(),
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: TabBarView(
                        controller: _tabCtrl,
                        children: [
                          _buildFlowsTab(),
                          _buildSubmissionsTab(),
                        ],
                      ),
                    ),
                  ],
                ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF3B0764), Color(0xFF1E1B4B), Color(0xFF17171A)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.primaryGlow.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: AppTheme.primary.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.account_tree_rounded, color: AppTheme.accent, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Flows & Group Dispatch',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const Text(
                      'Auto-collect customer details and forward to team groups',
                      style: TextStyle(color: AppTheme.textMuted, fontSize: 12),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Refresh',
                onPressed: _refreshing ? null : () => _load(silent: true),
                icon: _refreshing
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: AppTheme.accent),
                      )
                    : const Icon(Icons.refresh_rounded, color: AppTheme.accent),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(child: _statChip('Active Flows', '$_activeFlowsCount', AppTheme.success)),
              const SizedBox(width: 8),
              Expanded(
                child: _statChip(
                  'Needs Reply',
                  '$_pendingSubsCount',
                  _pendingSubsCount > 0 ? AppTheme.warning : AppTheme.textMuted,
                  onTap: () {
                    setState(() => _subFilter = _SubmissionFilter.pending);
                    _tabCtrl.animateTo(1);
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _statChip(
                  'Completed',
                  '$_completedSubsCount',
                  AppTheme.accent,
                  onTap: () {
                    setState(() => _subFilter = _SubmissionFilter.completed);
                    _tabCtrl.animateTo(1);
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _statChip(String label, String value, Color color, {VoidCallback? onTap}) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.3),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.28)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 18),
            ),
            Text(
              label,
              style: const TextStyle(color: AppTheme.textMuted, fontSize: 11),
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTabBar() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppTheme.bgCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.glassBorder),
      ),
      child: TabBar(
        controller: _tabCtrl,
        dividerColor: Colors.transparent,
        indicatorSize: TabBarIndicatorSize.tab,
        indicator: BoxDecoration(
          color: AppTheme.primary.withValues(alpha: 0.28),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppTheme.primaryGlow.withValues(alpha: 0.4)),
        ),
        labelColor: AppTheme.textMain,
        unselectedLabelColor: AppTheme.textMuted,
        labelStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
        tabs: [
          Tab(
            height: 40,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.alt_route_rounded, size: 16),
                const SizedBox(width: 6),
                Text('Flows (${_flows.length})'),
              ],
            ),
          ),
          Tab(
            height: 40,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.mark_chat_unread_outlined, size: 16),
                const SizedBox(width: 6),
                Text('Submissions (${_submissions.length})'),
                if (_pendingSubsCount > 0) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                    decoration: BoxDecoration(
                      color: AppTheme.warning,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '$_pendingSubsCount',
                      style: const TextStyle(
                        color: Colors.black,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFlowsTab() {
    final items = _filteredFlows;
    return RefreshIndicator(
      onRefresh: () => _load(silent: true),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 92),
        children: [
          if (_flows.isNotEmpty) ...[
            _searchField(
              controller: _flowSearchCtrl,
              hint: 'Search flows, keywords, or groups...',
            ),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _filterChip(
                    label: 'All (${_flows.length})',
                    selected: _flowFilter == _FlowFilter.all,
                    onTap: () => setState(() => _flowFilter = _FlowFilter.all),
                  ),
                  const SizedBox(width: 8),
                  _filterChip(
                    label: 'Active ($_activeFlowsCount)',
                    selected: _flowFilter == _FlowFilter.active,
                    onTap: () => setState(() => _flowFilter = _FlowFilter.active),
                  ),
                  const SizedBox(width: 8),
                  _filterChip(
                    label: 'Paused (${_flows.length - _activeFlowsCount})',
                    selected: _flowFilter == _FlowFilter.paused,
                    onTap: () => setState(() => _flowFilter = _FlowFilter.paused),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (_flows.isEmpty)
            _buildEmptyFlowsState()
          else if (items.isEmpty)
            _emptySearchState(
              title: 'No matching flows',
              subtitle: 'Try a different keyword or reset the filter.',
              onClear: () => setState(() {
                _flowSearchCtrl.clear();
                _flowFilter = _FlowFilter.all;
              }),
            )
          else
            ...items.map(_buildFlowCard),
        ],
      ),
    );
  }

  Widget _buildFlowCard(Map<String, dynamic> f) {
    final isActive = f['is_active'] == true;
    final name = f['name']?.toString() ?? 'Untitled Flow';
    final groupName = f['target_group_name']?.toString() ?? 'Group';
    final keywords = parseKeywords(f['trigger_keywords']);
    final fields = parseRequiredFields(f['required_fields']);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => showFlowPreviewSheet(
          context,
          flow: f,
          onEdit: () => _openEditor(flow: f),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: (isActive ? AppTheme.primary : AppTheme.textMuted).withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.account_tree_outlined,
                      size: 20,
                      color: isActive ? AppTheme.accent : AppTheme.textMuted,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                name,
                                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: (isActive ? AppTheme.success : AppTheme.textMuted).withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                isActive ? 'ACTIVE' : 'PAUSED',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: isActive ? AppTheme.success : AppTheme.textMuted,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Row(
                          children: [
                            const Icon(Icons.groups_outlined, size: 13, color: AppTheme.textMuted),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                groupName,
                                style: const TextStyle(color: AppTheme.textMuted, fontSize: 12),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: isActive,
                    activeThumbColor: AppTheme.success,
                    onChanged: (v) => _toggleFlow(f, v),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppTheme.glassBorder),
                ),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _miniStep(Icons.bolt_rounded, '${keywords.length} trigger${keywords.length == 1 ? '' : 's'}', AppTheme.accent),
                    const Icon(Icons.arrow_forward_rounded, size: 13, color: AppTheme.textMuted),
                    _miniStep(Icons.checklist_rounded, '${fields.length} field${fields.length == 1 ? '' : 's'}', AppTheme.warning),
                    const Icon(Icons.arrow_forward_rounded, size: 13, color: AppTheme.textMuted),
                    _miniStep(Icons.groups_rounded, groupName, AppTheme.success),
                  ],
                ),
              ),
              if (keywords.isNotEmpty) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    ...keywords.take(4).map(
                          (kw) => Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: AppTheme.primary.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: AppTheme.primaryGlow.withValues(alpha: 0.25)),
                            ),
                            child: Text(
                              kw,
                              style: const TextStyle(color: AppTheme.accent, fontSize: 11, fontWeight: FontWeight.w500),
                            ),
                          ),
                        ),
                    if (keywords.length > 4)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
                        child: Text(
                          '+${keywords.length - 4} more',
                          style: const TextStyle(color: AppTheme.textMuted, fontSize: 11),
                        ),
                      ),
                  ],
                ),
              ],
              if (fields.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  'Collects: ${fields.map(humanizeFieldKey).join(' • ')}',
                  style: const TextStyle(color: AppTheme.textMuted, fontSize: 12),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
              const Divider(height: 20),
              Row(
                children: [
                  TextButton.icon(
                    onPressed: () => showFlowPreviewSheet(
                      context,
                      flow: f,
                      onEdit: () => _openEditor(flow: f),
                    ),
                    icon: const Icon(Icons.visibility_outlined, size: 16),
                    label: const Text('Preview'),
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      foregroundColor: AppTheme.textMuted,
                    ),
                  ),
                  const SizedBox(width: 4),
                  TextButton.icon(
                    onPressed: () => _openEditor(flow: f),
                    icon: const Icon(Icons.edit_outlined, size: 16),
                    label: const Text('Edit'),
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      foregroundColor: AppTheme.accent,
                    ),
                  ),
                  const Spacer(),
                  PopupMenuButton<String>(
                    tooltip: 'More actions',
                    icon: const Icon(Icons.more_horiz, color: AppTheme.textMuted),
                    onSelected: (value) {
                      if (value == 'duplicate') _openEditor(flow: f, isDuplicate: true);
                      if (value == 'delete') _deleteFlow(f);
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                        value: 'duplicate',
                        child: Row(
                          children: [
                            Icon(Icons.copy_outlined, size: 18),
                            SizedBox(width: 10),
                            Text('Duplicate'),
                          ],
                        ),
                      ),
                      PopupMenuItem(
                        value: 'delete',
                        child: Row(
                          children: [
                            Icon(Icons.delete_outline, size: 18, color: AppTheme.error),
                            SizedBox(width: 10),
                            Text('Delete', style: TextStyle(color: AppTheme.error)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _miniStep(IconData icon, String label, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: color),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(color: AppTheme.textMain, fontSize: 11.5, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }

  Widget _buildSubmissionsTab() {
    final items = _filteredSubmissions;
    return RefreshIndicator(
      onRefresh: () => _load(silent: true),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          if (_submissions.isNotEmpty) ...[
            _searchField(
              controller: _subSearchCtrl,
              hint: 'Search customer, flow, or message...',
            ),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _filterChip(
                    label: 'All (${_submissions.length})',
                    selected: _subFilter == _SubmissionFilter.all,
                    onTap: () => setState(() => _subFilter = _SubmissionFilter.all),
                  ),
                  const SizedBox(width: 8),
                  _filterChip(
                    label: 'Needs Reply ($_pendingSubsCount)',
                    selected: _subFilter == _SubmissionFilter.pending,
                    color: AppTheme.warning,
                    onTap: () => setState(() => _subFilter = _SubmissionFilter.pending),
                  ),
                  const SizedBox(width: 8),
                  _filterChip(
                    label: 'Completed ($_completedSubsCount)',
                    selected: _subFilter == _SubmissionFilter.completed,
                    color: AppTheme.success,
                    onTap: () => setState(() => _subFilter = _SubmissionFilter.completed),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (_submissions.isEmpty)
            _buildEmptySubmissionsState()
          else if (items.isEmpty)
            _emptySearchState(
              title: _subFilter == _SubmissionFilter.pending ? 'All caught up!' : 'No matching submissions',
              subtitle: _subFilter == _SubmissionFilter.pending
                  ? 'Every flow submission has received a reply.'
                  : 'Try clearing your search or switching filters.',
              onClear: () => setState(() {
                _subSearchCtrl.clear();
                _subFilter = _SubmissionFilter.all;
              }),
            )
          else
            ...items.map(_buildSubmissionCard),
        ],
      ),
    );
  }

  Widget _buildSubmissionCard(Map<String, dynamic> s) {
    final isCompleted = s['status'] == 'COMPLETED';
    final customerName = s['customer_name']?.toString().trim().isNotEmpty == true
        ? s['customer_name'].toString()
        : 'Customer';
    final flowName = s['flow_name']?.toString() ?? 'Flow';
    final groupName = s['target_group_name']?.toString() ?? 'Group';
    final rendered = s['rendered_group_message']?.toString() ?? '';
    final reply = s['group_reply']?.toString() ?? '';
    final createdAt = formatFlowTimestamp(s['created_at']);
    final statusColor = isCompleted ? AppTheme.success : AppTheme.warning;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _openSubmission(s),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 19,
                    backgroundColor: statusColor.withValues(alpha: 0.16),
                    child: Text(
                      customerName[0].toUpperCase(),
                      style: TextStyle(color: statusColor, fontWeight: FontWeight.w800),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          customerName,
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          '$flowName • $groupName${createdAt.isNotEmpty ? ' • $createdAt' : ''}',
                          style: const TextStyle(color: AppTheme.textMuted, fontSize: 11.5),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: statusColor.withValues(alpha: 0.35)),
                    ),
                    child: Text(
                      isCompleted ? 'Completed' : 'Needs Reply',
                      style: TextStyle(color: statusColor, fontSize: 11, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppTheme.glassBorder),
                ),
                child: Text(
                  rendered,
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12.5, height: 1.4, color: AppTheme.textMain),
                ),
              ),
              if (isCompleted && reply.isNotEmpty) ...[
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppTheme.success.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppTheme.success.withValues(alpha: 0.28)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.check_circle_rounded, size: 16, color: AppTheme.success),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          reply,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12.5, height: 1.35),
                        ),
                      ),
                    ],
                  ),
                ),
              ] else if (!isCompleted) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Waiting for group response to send back to customer',
                        style: TextStyle(color: AppTheme.textMuted, fontSize: 11.5),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.icon(
                      onPressed: () => _openSubmission(s),
                      icon: const Icon(Icons.reply_rounded, size: 16),
                      label: const Text('Reply'),
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyFlowsState() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 28),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppTheme.primary.withValues(alpha: 0.14),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.account_tree_outlined, size: 42, color: AppTheme.accent),
          ),
          const SizedBox(height: 14),
          Text(
            'No flows yet',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          const Text(
            'Start with a template below or build a custom automation from scratch.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppTheme.textMuted, fontSize: 13),
          ),
          const SizedBox(height: 18),
          ...kFlowStarterPresets.map(
            (preset) => Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: const Icon(Icons.auto_fix_high, color: AppTheme.accent),
                title: Text(preset.label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                subtitle: Text(preset.subtitle, style: const TextStyle(color: AppTheme.textMuted, fontSize: 12)),
                trailing: const Icon(Icons.add_circle_outline, color: AppTheme.accent),
                onTap: () => _openEditor(flow: preset.toInitialMap()),
              ),
            ),
          ),
          const SizedBox(height: 10),
          FilledButton.icon(
            onPressed: () => _openEditor(),
            icon: const Icon(Icons.add),
            label: const Text('Create Custom Flow'),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptySubmissionsState() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 56, horizontal: 20),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppTheme.primary.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.mark_chat_read_outlined, size: 42, color: AppTheme.accent),
          ),
          const SizedBox(height: 14),
          Text(
            'No submissions yet',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          const Text(
            'When a customer triggers a flow and shares all required details, their request will appear here for group reply.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppTheme.textMuted, fontSize: 13),
          ),
        ],
      ),
    );
  }

  Widget _emptySearchState({
    required String title,
    required String subtitle,
    required VoidCallback onClear,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 20),
      child: Column(
        children: [
          const Icon(Icons.search_off_rounded, size: 40, color: AppTheme.textMuted),
          const SizedBox(height: 10),
          Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
          const SizedBox(height: 4),
          Text(subtitle, textAlign: TextAlign.center, style: const TextStyle(color: AppTheme.textMuted, fontSize: 12.5)),
          const SizedBox(height: 14),
          OutlinedButton(onPressed: onClear, child: const Text('Clear Filters')),
        ],
      ),
    );
  }

  Widget _searchField({required TextEditingController controller, required String hint}) {
    return TextField(
      controller: controller,
      decoration: InputDecoration(
        hintText: hint,
        prefixIcon: const Icon(Icons.search_rounded, size: 20, color: AppTheme.textMuted),
        suffixIcon: controller.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Clear search',
                icon: const Icon(Icons.close, size: 18),
                onPressed: controller.clear,
              ),
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      ),
    );
  }

  Widget _filterChip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
    Color? color,
  }) {
    final tint = color ?? AppTheme.accent;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      selectedColor: tint.withValues(alpha: 0.2),
      side: BorderSide(color: selected ? tint.withValues(alpha: 0.5) : AppTheme.glassBorder),
      labelStyle: TextStyle(
        color: selected ? tint : AppTheme.textMuted,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
        fontSize: 12,
      ),
      visualDensity: VisualDensity.compact,
    );
  }
}
