import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/theme/app_theme.dart';
import 'flow_helpers.dart';

Future<Map<String, dynamic>?> showFlowEditorSheet(
  BuildContext context, {
  Map<String, dynamic>? initialFlow,
  bool isDuplicate = false,
}) {
  return showModalBottomSheet<Map<String, dynamic>>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: const Color(0xFF121216),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => FlowEditorSheet(
      initialFlow: initialFlow,
      isDuplicate: isDuplicate,
    ),
  );
}

class FlowEditorSheet extends ConsumerStatefulWidget {
  final Map<String, dynamic>? initialFlow;
  final bool isDuplicate;

  const FlowEditorSheet({
    super.key,
    this.initialFlow,
    this.isDuplicate = false,
  });

  @override
  ConsumerState<FlowEditorSheet> createState() => _FlowEditorSheetState();
}

class _FlowEditorSheetState extends ConsumerState<FlowEditorSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _keywordInputCtrl;
  late final TextEditingController _fieldInputCtrl;
  late final TextEditingController _groupNameCtrl;
  late final TextEditingController _groupIdCtrl;
  late final TextEditingController _groupTplCtrl;
  late final TextEditingController _customerTplCtrl;

  late List<String> _keywords;
  late List<String> _fields;
  late bool _isActive;
  bool _showAdvanced = false;
  bool _showPreview = true;
  bool _saving = false;
  String? _validationMessage;

  bool get _isEditing => widget.initialFlow?['id'] != null && !widget.isDuplicate;

  @override
  void initState() {
    super.initState();
    final f = widget.initialFlow;
    final initialName = f?['name']?.toString() ?? '';
    _nameCtrl = TextEditingController(
      text: widget.isDuplicate && initialName.isNotEmpty ? '$initialName (Copy)' : initialName,
    );
    _keywordInputCtrl = TextEditingController();
    _fieldInputCtrl = TextEditingController();
    _groupNameCtrl = TextEditingController(text: f?['target_group_name']?.toString() ?? '');
    _groupIdCtrl = TextEditingController(text: f?['target_group_id']?.toString() ?? '');
    _groupTplCtrl = TextEditingController(
      text: f?['group_message_template']?.toString() ??
          'New {{flow_name}} Request:\nPhone: {{phone_number}}\nConsole: {{console_name}}\nPrice: ₹{{console_price}}',
    );
    _customerTplCtrl = TextEditingController(
      text: f?['customer_reply_template']?.toString() ??
          'Update on your {{flow_name}} request: {{group_reply}}',
    );
    _keywords = parseKeywords(f?['trigger_keywords']);
    _fields = f != null ? parseRequiredFields(f['required_fields']) : ['phone_number', 'console_name'];
    _isActive = f?['is_active'] ?? true;
    _showAdvanced = _groupIdCtrl.text.trim().isNotEmpty;

    _nameCtrl.addListener(_refreshPreview);
    _groupTplCtrl.addListener(_refreshPreview);
    _customerTplCtrl.addListener(_refreshPreview);
  }

  void _refreshPreview() {
    if (_showPreview && mounted) setState(() {});
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _keywordInputCtrl.dispose();
    _fieldInputCtrl.dispose();
    _groupNameCtrl.dispose();
    _groupIdCtrl.dispose();
    _groupTplCtrl.dispose();
    _customerTplCtrl.dispose();
    super.dispose();
  }

  void _applyPreset(FlowTemplatePreset preset) {
    setState(() {
      _nameCtrl.text = preset.name;
      _keywords = List<String>.from(preset.keywords);
      _fields = List<String>.from(preset.fields);
      _groupNameCtrl.text = preset.groupName;
      _groupTplCtrl.text = preset.groupTemplate;
      _customerTplCtrl.text = preset.customerTemplate;
      _validationMessage = null;
    });
  }

  void _addKeyword([String? raw]) {
    final text = (raw ?? _keywordInputCtrl.text);
    final entries = text
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    if (entries.isEmpty) return;
    setState(() {
      for (final kw in entries) {
        if (!_keywords.any((existing) => existing.toLowerCase() == kw.toLowerCase())) {
          _keywords.add(kw);
        }
      }
      _keywordInputCtrl.clear();
      _validationMessage = null;
    });
  }

  void _addField([String? raw]) {
    final text = raw ?? _fieldInputCtrl.text;
    final entries = text
        .split(',')
        .map(normalizeFieldKey)
        .where((e) => e.isNotEmpty)
        .toList();
    if (entries.isEmpty) return;
    setState(() {
      for (final field in entries) {
        if (!_fields.contains(field)) {
          _fields.add(field);
        }
      }
      _fieldInputCtrl.clear();
      _validationMessage = null;
    });
  }

  void _insertToken(TextEditingController controller, String token) {
    final text = controller.text;
    final selection = controller.selection;
    final placeholder = '{{$token}}';
    if (selection.isValid && selection.start >= 0 && selection.end >= 0) {
      final updated = text.replaceRange(selection.start, selection.end, placeholder);
      controller.value = TextEditingValue(
        text: updated,
        selection: TextSelection.collapsed(offset: selection.start + placeholder.length),
      );
    } else {
      final spacer = text.isEmpty || text.endsWith('\n') || text.endsWith(' ') ? '' : ' ';
      final updated = '$text$spacer$placeholder';
      controller.value = TextEditingValue(
        text: updated,
        selection: TextSelection.collapsed(offset: updated.length),
      );
    }
    setState(() {});
  }

  Future<void> _save() async {
    // Capture anything typed into chip inputs so users don't lose it if they forgot to press Enter.
    if (_keywordInputCtrl.text.trim().isNotEmpty) _addKeyword();
    if (_fieldInputCtrl.text.trim().isNotEmpty) _addField();

    final formValid = _formKey.currentState?.validate() ?? false;
    if (!formValid) return;

    if (_keywords.isEmpty) {
      setState(() => _validationMessage = 'Add at least one trigger keyword so the AI knows when to start this flow.');
      return;
    }

    setState(() {
      _saving = true;
      _validationMessage = null;
    });

    final payload = {
      'name': _nameCtrl.text.trim(),
      'trigger_keywords': _keywords.join(', '),
      'required_fields': _fields,
      'target_group_name': _groupNameCtrl.text.trim(),
      'target_group_id': _groupIdCtrl.text.trim(),
      'group_message_template': _groupTplCtrl.text.trim(),
      'customer_reply_template': _customerTplCtrl.text.trim(),
      'is_active': _isActive,
    };

    try {
      final dio = ref.read(dioProvider);
      final response = _isEditing
          ? await dio.patch('/flows/definitions/${widget.initialFlow!['id']}/', data: payload)
          : await dio.post('/flows/definitions/', data: payload);

      if (!mounted) return;
      final saved = response.data is Map
          ? Map<String, dynamic>.from(response.data as Map)
          : payload;
      Navigator.pop(context, saved);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _validationMessage = extractApiError(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final availableTokens = <String>['flow_name', ..._fields];
    final replyTokens = <String>['flow_name', 'group_reply', ..._fields];

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.9,
        minChildSize: 0.55,
        maxChildSize: 0.96,
        builder: (context, scrollCtrl) {
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 12, 12),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppTheme.primary.withValues(alpha: 0.2),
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
                                _isEditing
                                    ? 'Edit Flow'
                                    : widget.isDuplicate
                                        ? 'Duplicate Flow'
                                        : 'Create New Flow',
                                style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                              ),
                              Text(
                                'Trigger → Collect details → Dispatch to group → Reply',
                                style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppTheme.textMuted),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Close',
                          onPressed: _saving ? null : () => Navigator.pop(context),
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                  Expanded(
                    child: Form(
                      key: _formKey,
                      child: ListView(
                        controller: scrollCtrl,
                        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                        children: [
                          if (!_isEditing && widget.initialFlow == null) ...[
                            Text(
                              'Quick Start Templates',
                              style: Theme.of(context).textTheme.labelMedium?.copyWith(color: AppTheme.textMuted),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: kFlowStarterPresets
                                  .map(
                                    (preset) => ActionChip(
                                      avatar: const Icon(Icons.auto_fix_high, size: 16, color: AppTheme.accent),
                                      label: Text(preset.label),
                                      onPressed: () => _applyPreset(preset),
                                    ),
                                  )
                                  .toList(),
                            ),
                            const SizedBox(height: 20),
                          ],
                          if (_validationMessage != null) ...[
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: AppTheme.error.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: AppTheme.error.withValues(alpha: 0.45)),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Icon(Icons.error_outline, color: AppTheme.error, size: 18),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      _validationMessage!,
                                      style: const TextStyle(color: AppTheme.textMain, fontSize: 13),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),
                          ],
                          _sectionHeader('1', 'Flow Name & Trigger', 'When should this automation start?'),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _nameCtrl,
                            textInputAction: TextInputAction.next,
                            decoration: const InputDecoration(
                              labelText: 'Flow Name',
                              hintText: 'e.g. Bajaj EMI Eligibility',
                              prefixIcon: Icon(Icons.label_outline),
                            ),
                            validator: (v) =>
                                v == null || v.trim().isEmpty ? 'Enter a name for this flow.' : null,
                          ),
                          const SizedBox(height: 12),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _keywordInputCtrl,
                                  textInputAction: TextInputAction.done,
                                  onSubmitted: _addKeyword,
                                  onChanged: (val) {
                                    if (val.endsWith(',')) _addKeyword(val);
                                  },
                                  decoration: const InputDecoration(
                                    labelText: 'Trigger Keywords',
                                    hintText: 'Type keyword and press Enter (e.g. bajaj, emi)',
                                    prefixIcon: Icon(Icons.bolt_outlined),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: IconButton.filledTonal(
                                  tooltip: 'Add keyword',
                                  onPressed: _addKeyword,
                                  icon: const Icon(Icons.add),
                                  style: IconButton.styleFrom(
                                    minimumSize: const Size(48, 48),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          if (_keywords.isNotEmpty)
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: _keywords
                                  .map(
                                    (kw) => InputChip(
                                      label: Text(kw),
                                      backgroundColor: AppTheme.primary.withValues(alpha: 0.16),
                                      side: BorderSide(color: AppTheme.primaryGlow.withValues(alpha: 0.35)),
                                      deleteIconColor: AppTheme.accent,
                                      onDeleted: () => setState(() => _keywords.remove(kw)),
                                    ),
                                  )
                                  .toList(),
                            )
                          else
                            Text(
                              'No keywords yet. Customer messages containing any keyword will start this flow.',
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppTheme.textMuted),
                            ),
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                            decoration: BoxDecoration(
                              color: AppTheme.bgCard,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppTheme.glassBorder),
                            ),
                            child: SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: const Text('Active', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                              subtitle: Text(
                                _isActive ? 'AI will trigger this flow automatically' : 'Paused — won\'t match new chats',
                                style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
                              ),
                              value: _isActive,
                              activeThumbColor: AppTheme.success,
                              onChanged: (v) => setState(() => _isActive = v),
                            ),
                          ),
                          const SizedBox(height: 24),
                          _sectionHeader('2', 'Information to Collect', 'AI asks for missing details automatically.'),
                          const SizedBox(height: 12),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _fieldInputCtrl,
                                  textInputAction: TextInputAction.done,
                                  onSubmitted: _addField,
                                  onChanged: (val) {
                                    if (val.endsWith(',')) _addField(val);
                                  },
                                  decoration: const InputDecoration(
                                    labelText: 'Add Custom Field',
                                    hintText: 'e.g. City, PAN Number, Console Name',
                                    prefixIcon: Icon(Icons.playlist_add),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: IconButton.filledTonal(
                                  tooltip: 'Add field',
                                  onPressed: _addField,
                                  icon: const Icon(Icons.add),
                                  style: IconButton.styleFrom(
                                    minimumSize: const Size(48, 48),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          if (_fields.isNotEmpty) ...[
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: _fields
                                  .map(
                                    (field) => InputChip(
                                      avatar: const Icon(Icons.check_circle_outline, size: 16, color: AppTheme.success),
                                      label: Text(humanizeFieldKey(field)),
                                      backgroundColor: AppTheme.success.withValues(alpha: 0.12),
                                      side: BorderSide(color: AppTheme.success.withValues(alpha: 0.35)),
                                      onDeleted: () => setState(() => _fields.remove(field)),
                                    ),
                                  )
                                  .toList(),
                            ),
                            const SizedBox(height: 10),
                          ],
                          Text(
                            'Quick add:',
                            style: Theme.of(context).textTheme.labelSmall?.copyWith(color: AppTheme.textMuted),
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: kCommonFieldPresets
                                .where((preset) => !_fields.contains(preset))
                                .map(
                                  (preset) => ActionChip(
                                    visualDensity: VisualDensity.compact,
                                    label: Text('+ ${humanizeFieldKey(preset)}', style: const TextStyle(fontSize: 12)),
                                    onPressed: () => _addField(preset),
                                  ),
                                )
                                .toList(),
                          ),
                          const SizedBox(height: 24),
                          _sectionHeader('3', 'Group Dispatch & Reply', 'Where to forward collected info and how to reply.'),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _groupNameCtrl,
                            textInputAction: TextInputAction.next,
                            decoration: const InputDecoration(
                              labelText: 'Target Group Name',
                              hintText: 'e.g. Bajaj Group',
                              prefixIcon: Icon(Icons.groups_outlined),
                            ),
                            validator: (v) =>
                                v == null || v.trim().isEmpty ? 'Enter the target WhatsApp group name.' : null,
                          ),
                          const SizedBox(height: 8),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton.icon(
                              onPressed: () => setState(() => _showAdvanced = !_showAdvanced),
                              icon: Icon(_showAdvanced ? Icons.expand_less : Icons.expand_more, size: 18),
                              label: Text(_showAdvanced ? 'Hide Group ID' : 'Set WhatsApp Group ID (optional)'),
                              style: TextButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                foregroundColor: AppTheme.textMuted,
                              ),
                            ),
                          ),
                          if (_showAdvanced) ...[
                            TextField(
                              controller: _groupIdCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Target Group ID (optional)',
                                hintText: 'e.g. 120363042345678901@g.us',
                                prefixIcon: Icon(Icons.tag),
                              ),
                            ),
                            const SizedBox(height: 12),
                          ],
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: _groupTplCtrl,
                            maxLines: 4,
                            decoration: const InputDecoration(
                              labelText: 'Group Message Template',
                              alignLabelWithHint: true,
                            ),
                            validator: (v) =>
                                v == null || v.trim().isEmpty ? 'Enter the message template sent to the group.' : null,
                          ),
                          const SizedBox(height: 6),
                          _tokenBar(
                            label: 'Tap to insert:',
                            tokens: availableTokens,
                            onTap: (token) => _insertToken(_groupTplCtrl, token),
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: _customerTplCtrl,
                            maxLines: 3,
                            decoration: const InputDecoration(
                              labelText: 'Customer Reply Template',
                              alignLabelWithHint: true,
                            ),
                            validator: (v) =>
                                v == null || v.trim().isEmpty ? 'Enter the reply template sent to the customer.' : null,
                          ),
                          const SizedBox(height: 6),
                          _tokenBar(
                            label: 'Tap to insert:',
                            tokens: replyTokens,
                            onTap: (token) => _insertToken(_customerTplCtrl, token),
                          ),
                          const SizedBox(height: 20),
                          InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () => setState(() => _showPreview = !_showPreview),
                            child: Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: AppTheme.bgCard,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: AppTheme.primaryGlow.withValues(alpha: 0.3)),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      const Icon(Icons.visibility_outlined, size: 18, color: AppTheme.accent),
                                      const SizedBox(width: 8),
                                      const Expanded(
                                        child: Text(
                                          'Live Message Preview',
                                          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                                        ),
                                      ),
                                      Icon(
                                        _showPreview ? Icons.expand_less : Icons.expand_more,
                                        color: AppTheme.textMuted,
                                      ),
                                    ],
                                  ),
                                  if (_showPreview) ...[
                                    const SizedBox(height: 12),
                                    _previewBubble(
                                      title: 'Sent to ${_groupNameCtrl.text.trim().isEmpty ? 'Group' : _groupNameCtrl.text.trim()}',
                                      body: renderTemplatePreview(
                                        template: _groupTplCtrl.text,
                                        flowName: _nameCtrl.text,
                                        fields: _fields,
                                      ),
                                      color: AppTheme.primaryGlow,
                                    ),
                                    const SizedBox(height: 10),
                                    _previewBubble(
                                      title: 'Sent to Customer when group replies',
                                      body: renderTemplatePreview(
                                        template: _customerTplCtrl.text,
                                        flowName: _nameCtrl.text,
                                        fields: _fields,
                                        groupReply: 'Eligible! Visit store with Aadhaar & PAN.',
                                      ),
                                      color: AppTheme.success,
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                    decoration: const BoxDecoration(
                      color: Color(0xFF121216),
                      border: Border(top: BorderSide(color: AppTheme.glassBorder)),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _saving ? null : () => Navigator.pop(context),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            child: const Text('Cancel'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 2,
                          child: FilledButton.icon(
                            onPressed: _saving ? null : _save,
                            icon: _saving
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                  )
                                : Icon(_isEditing ? Icons.save_outlined : Icons.check_rounded, size: 18),
                            label: Text(_saving
                                ? 'Saving...'
                                : _isEditing
                                    ? 'Save Changes'
                                    : 'Create Flow'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _sectionHeader(String step, String title, String subtitle) {
    return Row(
      children: [
        Container(
          width: 26,
          height: 26,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppTheme.primary.withValues(alpha: 0.25),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            step,
            style: const TextStyle(color: AppTheme.accent, fontWeight: FontWeight.w800, fontSize: 13),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
              Text(subtitle, style: const TextStyle(color: AppTheme.textMuted, fontSize: 12)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _tokenBar({
    required String label,
    required List<String> tokens,
    required void Function(String token) onTap,
  }) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(label, style: const TextStyle(color: AppTheme.textMuted, fontSize: 11)),
        ...tokens.map(
          (token) => InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => onTap(token),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: AppTheme.primary.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppTheme.primaryGlow.withValues(alpha: 0.28)),
              ),
              child: Text(
                '{{$token}}',
                style: const TextStyle(
                  color: AppTheme.accent,
                  fontSize: 11,
                  fontFamily: 'monospace',
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _previewBubble({required String title, required String body, required Color color}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(body, style: const TextStyle(fontSize: 13, height: 1.4)),
        ],
      ),
    );
  }
}
