import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/theme/app_theme.dart';
import 'flow_helpers.dart';

Future<bool?> showFlowPreviewSheet(
  BuildContext context, {
  required Map<String, dynamic> flow,
  required VoidCallback onEdit,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: const Color(0xFF121216),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => _FlowPreviewSheet(flow: flow, onEdit: onEdit),
  );
}

class _FlowPreviewSheet extends StatelessWidget {
  final Map<String, dynamic> flow;
  final VoidCallback onEdit;

  const _FlowPreviewSheet({required this.flow, required this.onEdit});

  @override
  Widget build(BuildContext context) {
    final name = flow['name']?.toString() ?? 'Flow';
    final keywords = parseKeywords(flow['trigger_keywords']);
    final fields = parseRequiredFields(flow['required_fields']);
    final groupName = flow['target_group_name']?.toString() ?? 'Group';
    final groupId = flow['target_group_id']?.toString() ?? '';
    final isActive = flow['is_active'] == true;
    final groupTpl = flow['group_message_template']?.toString() ?? '';
    final customerTpl = flow['customer_reply_template']?.toString() ??
        'Update on your {{flow_name}} request: {{group_reply}}';

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(name, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            _statusPill(
                              isActive ? 'ACTIVE' : 'PAUSED',
                              isActive ? AppTheme.success : AppTheme.textMuted,
                            ),
                            if (groupId.isNotEmpty) ...[
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  'ID: $groupId',
                                  style: const TextStyle(color: AppTheme.textMuted, fontSize: 11),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: () {
                      Navigator.pop(context);
                      onEdit();
                    },
                    icon: const Icon(Icons.edit_outlined, size: 16),
                    label: const Text('Edit'),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              _stepCard(
                icon: Icons.bolt_rounded,
                color: AppTheme.accent,
                stepLabel: '1. Trigger',
                subtitle: 'Starts when a customer message matches:',
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: keywords.isEmpty
                      ? [const Text('No keywords configured', style: TextStyle(color: AppTheme.textMuted))]
                      : keywords
                          .map(
                            (k) => Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: AppTheme.primary.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(k, style: const TextStyle(color: AppTheme.accent, fontSize: 12, fontWeight: FontWeight.w600)),
                            ),
                          )
                          .toList(),
                ),
              ),
              _connector(),
              _stepCard(
                icon: Icons.checklist_rounded,
                color: AppTheme.warning,
                stepLabel: '2. Collect Details',
                subtitle: fields.isEmpty ? 'No extra info required.' : 'AI asks the customer for:',
                child: fields.isEmpty
                    ? const SizedBox.shrink()
                    : Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: fields
                            .map(
                              (f) => Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                decoration: BoxDecoration(
                                  color: AppTheme.warning.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  humanizeFieldKey(f),
                                  style: const TextStyle(color: AppTheme.warning, fontSize: 12, fontWeight: FontWeight.w600),
                                ),
                              ),
                            )
                            .toList(),
                      ),
              ),
              _connector(),
              _stepCard(
                icon: Icons.groups_outlined,
                color: AppTheme.primaryGlow,
                stepLabel: '3. Forward to $groupName',
                subtitle: 'Sample dispatched message:',
                child: _messageBox(
                  renderTemplatePreview(template: groupTpl, flowName: name, fields: fields),
                ),
              ),
              _connector(),
              _stepCard(
                icon: Icons.reply_rounded,
                color: AppTheme.success,
                stepLabel: '4. Customer Reply',
                subtitle: 'Sample message sent after group replies:',
                child: _messageBox(
                  renderTemplatePreview(
                    template: customerTpl,
                    flowName: name,
                    fields: fields,
                    groupReply: 'Eligible! Please bring Aadhaar & PAN.',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _stepCard({
    required IconData icon,
    required Color color,
    required String stepLabel,
    required String subtitle,
    required Widget child,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.bgCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.glassBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 8),
              Text(stepLabel, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
            ],
          ),
          const SizedBox(height: 4),
          Text(subtitle, style: const TextStyle(color: AppTheme.textMuted, fontSize: 12)),
          if (child is! SizedBox) ...[
            const SizedBox(height: 10),
            child,
          ],
        ],
      ),
    );
  }

  Widget _connector() {
    return Padding(
      padding: const EdgeInsets.only(left: 22),
      child: Container(width: 2, height: 14, color: AppTheme.glassBorder),
    );
  }

  Widget _messageBox(String text) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.glassBorder),
      ),
      child: Text(text, style: const TextStyle(fontSize: 13, height: 1.4)),
    );
  }
}

Future<bool?> showSubmissionDetailSheet(
  BuildContext context, {
  required Map<String, dynamic> submission,
  String? customerReplyTemplate,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: const Color(0xFF121216),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => _SubmissionDetailSheet(
      submission: submission,
      customerReplyTemplate: customerReplyTemplate,
    ),
  );
}

class _SubmissionDetailSheet extends ConsumerStatefulWidget {
  final Map<String, dynamic> submission;
  final String? customerReplyTemplate;

  const _SubmissionDetailSheet({
    required this.submission,
    this.customerReplyTemplate,
  });

  @override
  ConsumerState<_SubmissionDetailSheet> createState() => _SubmissionDetailSheetState();
}

class _SubmissionDetailSheetState extends ConsumerState<_SubmissionDetailSheet> {
  final _replyCtrl = TextEditingController();
  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _replyCtrl.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _replyCtrl.dispose();
    super.dispose();
  }

  Future<void> _sendReply() async {
    final text = _replyCtrl.text.trim();
    if (text.isEmpty) {
      setState(() => _error = 'Enter a reply or tap a quick reply below.');
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await ref.read(dioProvider).post(
        '/flows/submissions/${widget.submission['id']}/reply/',
        data: {'reply': text},
      );
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = extractApiError(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final sub = widget.submission;
    final status = sub['status']?.toString() ?? 'SENT_TO_GROUP';
    final isCompleted = status == 'COMPLETED';
    final flowName = sub['flow_name']?.toString() ?? 'Flow';
    final customerName = sub['customer_name']?.toString().trim().isNotEmpty == true
        ? sub['customer_name'].toString()
        : 'Customer';
    final groupName = sub['target_group_name']?.toString() ?? 'Group';
    final renderedMsg = sub['rendered_group_message']?.toString() ?? '';
    final existingReply = sub['group_reply']?.toString() ?? '';
    final createdAt = formatFlowTimestamp(sub['created_at']);
    final repliedAt = formatFlowTimestamp(sub['replied_at']);
    final replyTpl = widget.customerReplyTemplate?.trim().isNotEmpty == true
        ? widget.customerReplyTemplate!.trim()
        : 'Update on your {{flow_name}} request: {{group_reply}}';
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 22,
                      backgroundColor: AppTheme.primary.withValues(alpha: 0.22),
                      child: Text(
                        customerName[0].toUpperCase(),
                        style: const TextStyle(color: AppTheme.accent, fontWeight: FontWeight.w800),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            customerName,
                            style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                          ),
                          Text(
                            '$flowName • $groupName',
                            style: const TextStyle(color: AppTheme.textMuted, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    _statusPill(
                      isCompleted ? 'Completed' : 'Needs Reply',
                      isCompleted ? AppTheme.success : AppTheme.warning,
                    ),
                  ],
                ),
                if (createdAt.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text('Dispatched $createdAt', style: const TextStyle(color: AppTheme.textMuted, fontSize: 12)),
                ],
                const SizedBox(height: 16),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppTheme.bgCard,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppTheme.glassBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.groups_outlined, size: 16, color: AppTheme.accent),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'Message sent to $groupName',
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppTheme.accent),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Copy message',
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(Icons.copy_rounded, size: 16, color: AppTheme.textMuted),
                            onPressed: () {
                              Clipboard.setData(ClipboardData(text: renderedMsg));
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Group message copied')),
                              );
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(renderedMsg, style: const TextStyle(fontSize: 13.5, height: 1.45)),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                if (isCompleted) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppTheme.success.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppTheme.success.withValues(alpha: 0.35)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.check_circle_rounded, size: 18, color: AppTheme.success),
                            const SizedBox(width: 8),
                            const Text(
                              'Reply sent to customer',
                              style: TextStyle(fontWeight: FontWeight.w700, color: AppTheme.success, fontSize: 13),
                            ),
                            const Spacer(),
                            if (repliedAt.isNotEmpty)
                              Text(repliedAt, style: const TextStyle(color: AppTheme.textMuted, fontSize: 11)),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(existingReply, style: const TextStyle(fontSize: 13.5, height: 1.45)),
                      ],
                    ),
                  ),
                ] else ...[
                  Text('Quick Replies', style: Theme.of(context).textTheme.labelMedium?.copyWith(color: AppTheme.textMuted)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: kQuickGroupReplies
                        .map(
                          (reply) => ActionChip(
                            label: Text(reply, maxLines: 1, overflow: TextOverflow.ellipsis),
                            onPressed: () {
                              _replyCtrl.text = reply;
                              _replyCtrl.selection = TextSelection.collapsed(offset: reply.length);
                              setState(() => _error = null);
                            },
                          ),
                        )
                        .toList(),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _replyCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Group Reply',
                      hintText: 'Type the response from the group to forward to the customer...',
                      alignLabelWithHint: true,
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 8),
                    Text(_error!, style: const TextStyle(color: AppTheme.error, fontSize: 12)),
                  ],
                  if (_replyCtrl.text.trim().isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppTheme.success.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppTheme.success.withValues(alpha: 0.3)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Customer $customerName will receive:',
                            style: const TextStyle(color: AppTheme.success, fontSize: 11, fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            renderTemplatePreview(
                              template: replyTpl,
                              flowName: flowName,
                              fields: const [],
                              groupReply: _replyCtrl.text,
                            ),
                            style: const TextStyle(fontSize: 13, height: 1.4),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _sending ? null : _sendReply,
                      icon: _sending
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : const Icon(Icons.send_rounded, size: 18),
                      label: Text(_sending ? 'Sending...' : 'Send Reply to Customer'),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Widget _statusPill(String text, Color color) {
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.16),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: color.withValues(alpha: 0.35)),
    ),
    child: Text(
      text,
      style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w700),
    ),
  );
}
