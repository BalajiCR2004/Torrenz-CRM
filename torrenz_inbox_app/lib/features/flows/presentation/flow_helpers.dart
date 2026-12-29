import 'package:dio/dio.dart';
import 'package:intl/intl.dart';

class FlowTemplatePreset {
  final String label;
  final String subtitle;
  final String name;
  final List<String> keywords;
  final List<String> fields;
  final String groupName;
  final String groupTemplate;
  final String customerTemplate;

  const FlowTemplatePreset({
    required this.label,
    required this.subtitle,
    required this.name,
    required this.keywords,
    required this.fields,
    required this.groupName,
    required this.groupTemplate,
    required this.customerTemplate,
  });

  Map<String, dynamic> toInitialMap() => {
        'name': name,
        'trigger_keywords': keywords.join(','),
        'required_fields': fields,
        'target_group_name': groupName,
        'target_group_id': '',
        'group_message_template': groupTemplate,
        'customer_reply_template': customerTemplate,
        'is_active': true,
      };
}

const List<FlowTemplatePreset> kFlowStarterPresets = [
  FlowTemplatePreset(
    label: 'Bajaj EMI Check',
    subtitle: 'Collect phone, console & price for EMI approval',
    name: 'Bajaj EMI Eligibility',
    keywords: ['bajaj', 'emi', 'eligibility'],
    fields: ['phone_number', 'console_name', 'console_price'],
    groupName: 'Bajaj Group',
    groupTemplate:
        'New {{flow_name}} Request:\nPhone: {{phone_number}}\nConsole: {{console_name}}\nPrice: ₹{{console_price}}',
    customerTemplate: 'Update on your {{flow_name}} request: {{group_reply}}',
  ),
  FlowTemplatePreset(
    label: 'Trade-In Quote',
    subtitle: 'Gather console condition & contact for valuation',
    name: 'Console Trade-In Quote',
    keywords: ['trade', 'exchange', 'sell old'],
    fields: ['console_name', 'condition', 'phone_number'],
    groupName: 'Trade-In Desk',
    groupTemplate:
        'New {{flow_name}} Request:\nConsole: {{console_name}}\nCondition: {{condition}}\nPhone: {{phone_number}}',
    customerTemplate: 'Trade-in update for your {{console_name}}: {{group_reply}}',
  ),
  FlowTemplatePreset(
    label: 'Pre-Order Booking',
    subtitle: 'Reserve upcoming games or consoles',
    name: 'Pre-Order Reservation',
    keywords: ['preorder', 'pre-order', 'reserve', 'booking'],
    fields: ['console_name', 'phone_number', 'city'],
    groupName: 'Orders Team',
    groupTemplate:
        'New {{flow_name}}:\nItem: {{console_name}}\nPhone: {{phone_number}}\nCity: {{city}}',
    customerTemplate: 'Your {{flow_name}} update: {{group_reply}}',
  ),
];

const List<String> kCommonFieldPresets = [
  'phone_number',
  'console_name',
  'console_price',
  'condition',
  'city',
  'pincode',
  'budget',
  'email',
];

const List<String> kQuickGroupReplies = [
  'Eligible! Please visit the store with Aadhaar & PAN.',
  'Approved! Zero down-payment option is available.',
  'Not eligible right now. Try with a different card or co-applicant.',
  'Please share the last 4 digits of your card / ID proof.',
  'Our team will call you in 10 minutes to confirm.',
];

List<String> parseKeywords(dynamic raw) {
  if (raw == null) return [];
  if (raw is List) {
    return raw.map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toList();
  }
  return raw
      .toString()
      .split(',')
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty)
      .toList();
}

List<String> parseRequiredFields(dynamic raw) {
  if (raw is List) {
    return raw.map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toList();
  }
  if (raw is String && raw.trim().isNotEmpty) {
    return raw
        .split(',')
        .map((e) => normalizeFieldKey(e))
        .where((e) => e.isNotEmpty)
        .toList();
  }
  return [];
}

String normalizeFieldKey(String input) {
  return input
      .trim()
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
      .replaceAll(RegExp(r'^_+|_+$'), '');
}

String humanizeFieldKey(String key) {
  if (key.isEmpty) return key;
  return key
      .split('_')
      .where((part) => part.isNotEmpty)
      .map((part) => part[0].toUpperCase() + part.substring(1))
      .join(' ');
}

String sampleValueForField(String key) {
  switch (key) {
    case 'phone_number':
      return '+91 98765 43210';
    case 'console_name':
      return 'PS5 Slim Disc';
    case 'console_price':
      return '49990';
    case 'condition':
      return 'Good (Box + 1 controller)';
    case 'city':
      return 'Chennai';
    case 'pincode':
      return '600001';
    case 'budget':
      return '45000';
    case 'email':
      return 'alex@example.com';
    default:
      return 'Sample ${humanizeFieldKey(key)}';
  }
}

String renderTemplatePreview({
  required String template,
  required String flowName,
  required List<String> fields,
  String? groupReply,
}) {
  var output = template.replaceAll(
    '{{flow_name}}',
    flowName.trim().isEmpty ? 'Your Flow' : flowName.trim(),
  );
  if (groupReply != null) {
    output = output.replaceAll(
      '{{group_reply}}',
      groupReply.trim().isEmpty
          ? 'Eligible! Please visit the store.'
          : groupReply.trim(),
    );
  }
  for (final field in fields) {
    output = output.replaceAll('{{$field}}', sampleValueForField(field));
  }
  return output;
}

String formatFlowTimestamp(dynamic raw) {
  if (raw == null) return '';
  final dt = DateTime.tryParse(raw.toString())?.toLocal();
  if (dt == null) return '';
  final diff = DateTime.now().difference(dt);
  if (diff.inSeconds < 60 && !diff.isNegative) return 'Just now';
  if (diff.inMinutes < 60 && !diff.isNegative) return '${diff.inMinutes}m ago';
  if (diff.inHours < 24 && !diff.isNegative) return '${diff.inHours}h ago';
  if (diff.inDays < 7 && !diff.isNegative) {
    return '${diff.inDays}d ago • ${DateFormat('h:mm a').format(dt)}';
  }
  return DateFormat('d MMM, h:mm a').format(dt);
}

String extractApiError(Object error) {
  if (error is DioException) {
    final data = error.response?.data;
    if (data is Map) {
      if (data['detail'] != null) return data['detail'].toString();
      final parts = <String>[];
      data.forEach((key, value) {
        final msg = value is List ? value.join(', ') : value.toString();
        parts.add('${humanizeFieldKey(key.toString())}: $msg');
      });
      if (parts.isNotEmpty) return parts.join('\n');
    } else if (data is String && data.trim().isNotEmpty && data.length < 200) {
      return data.trim();
    }
    return error.message ?? 'Request failed. Please try again.';
  }
  return error.toString();
}
