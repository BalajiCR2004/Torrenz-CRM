import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

enum EnvCategory {
  supabase('Supabase', 'Catalog, offers & store settings sync', Icons.storage_rounded, Color(0xFF10B981)),
  ai('AI Providers', 'Gemini or OpenAI reply generation', Icons.auto_awesome, Color(0xFFA855F7)),
  whatsapp('WhatsApp Cloud API', 'App simulator & Meta Cloud status', Icons.chat_rounded, Color(0xFF22C55E));

  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;

  const EnvCategory(this.title, this.subtitle, this.icon, this.color);
}

class EnvFieldSpec {
  final String key;
  final String label;
  final String hint;
  final String helper;
  final EnvCategory category;
  final String headerName;
  final bool isSecret;
  final bool isUrl;
  final String defaultValue;

  const EnvFieldSpec({
    required this.key,
    required this.label,
    required this.hint,
    required this.helper,
    required this.category,
    required this.headerName,
    this.isSecret = false,
    this.isUrl = false,
    this.defaultValue = '',
  });
}

const List<EnvFieldSpec> kRuntimeEnvFields = [
  // Supabase
  EnvFieldSpec(
    key: 'SUPABASE_URL',
    label: 'Supabase URL',
    hint: 'https://your-project.supabase.co',
    helper: 'Used to fetch products, offers & store info.',
    category: EnvCategory.supabase,
    headerName: 'X-Env-Supabase-Url',
    isUrl: true,
  ),
  EnvFieldSpec(
    key: 'SUPABASE_ANON_KEY',
    label: 'Supabase Anon Key',
    hint: 'eyJhbGciOiJIUzI1NiIs...',
    helper: 'Public client key stored securely on device.',
    category: EnvCategory.supabase,
    headerName: 'X-Env-Supabase-Anon-Key',
    isSecret: true,
  ),
  EnvFieldSpec(
    key: 'SUPABASE_SERVICE_ROLE_KEY',
    label: 'Supabase Service Role Key',
    hint: 'eyJhbGciOiJIUzI1NiIs...',
    helper: 'Sent per request over HTTPS for REST catalog reads.',
    category: EnvCategory.supabase,
    headerName: 'X-Env-Supabase-Service-Role-Key',
    isSecret: true,
  ),

  // AI Providers
  EnvFieldSpec(
    key: 'GEMINI_API_KEY',
    label: 'Gemini API Key',
    hint: 'AIzaSy...',
    helper: 'Preferred when set. Used for grounded AI replies.',
    category: EnvCategory.ai,
    headerName: 'X-Env-Gemini-Api-Key',
    isSecret: true,
  ),
  EnvFieldSpec(
    key: 'GEMINI_MODEL',
    label: 'Gemini Model',
    hint: 'gemini-2.5-flash',
    helper: 'Default: gemini-2.5-flash',
    category: EnvCategory.ai,
    headerName: 'X-Env-Gemini-Model',
    defaultValue: 'gemini-2.5-flash',
  ),
  EnvFieldSpec(
    key: 'OPENAI_API_KEY',
    label: 'OpenAI API Key',
    hint: 'sk-...',
    helper: 'Used if Gemini API Key is not configured.',
    category: EnvCategory.ai,
    headerName: 'X-Env-Openai-Api-Key',
    isSecret: true,
  ),
  EnvFieldSpec(
    key: 'OPENAI_MODEL',
    label: 'OpenAI Model',
    hint: 'gpt-4o-mini',
    helper: 'Default: gpt-4o-mini',
    category: EnvCategory.ai,
    headerName: 'X-Env-Openai-Model',
    defaultValue: 'gpt-4o-mini',
  ),

  // WhatsApp Cloud API
  EnvFieldSpec(
    key: 'WHATSAPP_ACCESS_TOKEN',
    label: 'WhatsApp Access Token',
    hint: 'EAAG...',
    helper: 'Leave empty to stay in Simulator Mode.',
    category: EnvCategory.whatsapp,
    headerName: 'X-Env-Whatsapp-Access-Token',
    isSecret: true,
  ),
  EnvFieldSpec(
    key: 'WHATSAPP_PHONE_NUMBER_ID',
    label: 'Phone Number ID',
    hint: '123456789012345',
    helper: 'Meta Cloud API phone number ID.',
    category: EnvCategory.whatsapp,
    headerName: 'X-Env-Whatsapp-Phone-Number-Id',
  ),
  EnvFieldSpec(
    key: 'WHATSAPP_VERIFY_TOKEN',
    label: 'Verify Token',
    hint: 'torrenz_verify_token',
    helper: 'Used to verify webhook setup status.',
    category: EnvCategory.whatsapp,
    headerName: 'X-Env-Whatsapp-Verify-Token',
    defaultValue: 'torrenz_verify_token',
  ),
  EnvFieldSpec(
    key: 'WHATSAPP_APP_SECRET',
    label: 'App Secret',
    hint: 'Meta app secret',
    helper: 'Stored securely on device.',
    category: EnvCategory.whatsapp,
    headerName: 'X-Env-Whatsapp-App-Secret',
    isSecret: true,
  ),
];

final Map<String, EnvFieldSpec> kRuntimeEnvFieldMap = {
  for (final field in kRuntimeEnvFields) field.key: field,
};

List<EnvFieldSpec> envFieldsForCategory(EnvCategory category) {
  return kRuntimeEnvFields.where((f) => f.category == category).toList();
}

class DotEnvParseResult {
  final Map<String, String> knownValues;
  final Map<String, String> customValues;
  final String? apiBaseUrl;
  final int skippedBootstrapCount;

  const DotEnvParseResult({
    required this.knownValues,
    required this.customValues,
    this.apiBaseUrl,
    this.skippedBootstrapCount = 0,
  });

  int get totalImported => knownValues.length + customValues.length + (apiBaseUrl != null ? 1 : 0);
}

const Set<String> _kServerOnlyBootstrapKeys = {
  'DJANGO_ENV',
  'DJANGO_SETTINGS_MODULE',
  'SECRET_KEY',
  'DEBUG',
  'ALLOWED_HOSTS',
  'POSTGRES_DB',
  'POSTGRES_USER',
  'POSTGRES_PASSWORD',
  'POSTGRES_HOST',
  'POSTGRES_PORT',
  'POSTGRES_SSLMODE',
  'DATABASE_URL',
  'REDIS_URL',
  'CELERY_TASK_ALWAYS_EAGER',
};

DotEnvParseResult parseDotEnvSnippet(String raw) {
  final known = <String, String>{};
  final custom = <String, String>{};
  String? apiBaseUrl;
  var skipped = 0;

  for (final rawLine in raw.split(RegExp(r'\r?\n'))) {
    final line = rawLine.trim();
    if (line.isEmpty || line.startsWith('#')) continue;
    final clean = line.startsWith('export ') ? line.substring(7).trim() : line;
    final eqIdx = clean.indexOf('=');
    if (eqIdx <= 0) continue;

    final key = clean.substring(0, eqIdx).trim().toUpperCase();
    var value = clean.substring(eqIdx + 1).trim();
    if ((value.startsWith('"') && value.endsWith('"')) || (value.startsWith("'") && value.endsWith("'"))) {
      if (value.length >= 2) {
        value = value.substring(1, value.length - 1);
      }
    }
    if (key.isEmpty || value.isEmpty) continue;

    if (key == 'API_BASE_URL') {
      apiBaseUrl = value;
    } else if (kRuntimeEnvFieldMap.containsKey(key)) {
      known[key] = value;
    } else if (_kServerOnlyBootstrapKeys.contains(key)) {
      skipped++;
    } else {
      custom[key] = value;
    }
  }

  return DotEnvParseResult(
    knownValues: known,
    customValues: custom,
    apiBaseUrl: apiBaseUrl,
    skippedBootstrapCount: skipped,
  );
}

class RuntimeEnvState {
  final Map<String, String> values;
  final Map<String, String> customValues;
  final bool loaded;

  const RuntimeEnvState({
    this.values = const {},
    this.customValues = const {},
    this.loaded = false,
  });

  String valueFor(String key) => values[key] ?? '';

  int get totalFields => kRuntimeEnvFields.length;

  int get configuredCount => kRuntimeEnvFields.where((f) => (values[f.key] ?? '').trim().isNotEmpty).length;

  int configuredCountFor(EnvCategory category) {
    return envFieldsForCategory(category).where((f) => (values[f.key] ?? '').trim().isNotEmpty).length;
  }

  Map<String, String> toHeaders() {
    final headers = <String, String>{};
    for (final spec in kRuntimeEnvFields) {
      final val = (values[spec.key] ?? '').trim();
      if (val.isNotEmpty) {
        headers[spec.headerName] = val;
      }
    }
    return headers;
  }

  RuntimeEnvState copyWith({
    Map<String, String>? values,
    Map<String, String>? customValues,
    bool? loaded,
  }) {
    return RuntimeEnvState(
      values: values ?? this.values,
      customValues: customValues ?? this.customValues,
      loaded: loaded ?? this.loaded,
    );
  }
}

final runtimeEnvProvider = NotifierProvider<RuntimeEnvNotifier, RuntimeEnvState>(RuntimeEnvNotifier.new);

class RuntimeEnvNotifier extends Notifier<RuntimeEnvState> {
  static const _envPrefix = 'torrenz_env_';
  static const _customPrefix = 'torrenz_env_custom_';
  static const _customKeysIndex = 'torrenz_env_custom_keys';

  final FlutterSecureStorage _storage = const FlutterSecureStorage();
  Future<void>? _loadFuture;

  @override
  RuntimeEnvState build() {
    _loadFuture = _loadFromStorage();
    return const RuntimeEnvState();
  }

  Future<void> ensureLoaded() {
    return _loadFuture ??= _loadFromStorage();
  }

  Future<void> _loadFromStorage() async {
    final loadedValues = <String, String>{};
    for (final spec in kRuntimeEnvFields) {
      final val = await _storage.read(key: '$_envPrefix${spec.key}');
      if (val != null && val.trim().isNotEmpty) {
        loadedValues[spec.key] = val.trim();
      }
    }

    final customValues = <String, String>{};
    final indexRaw = await _storage.read(key: _customKeysIndex);
    if (indexRaw != null && indexRaw.isNotEmpty) {
      try {
        final keys = List<String>.from(jsonDecode(indexRaw) as List);
        for (final key in keys) {
          final val = await _storage.read(key: '$_customPrefix$key');
          if (val != null) {
            customValues[key] = val;
          }
        }
      } catch (_) {}
    }

    state = RuntimeEnvState(
      values: loadedValues,
      customValues: customValues,
      loaded: true,
    );
  }

  Future<void> saveAll(Map<String, String> newValues) async {
    await ensureLoaded();
    final updated = Map<String, String>.from(state.values);

    for (final spec in kRuntimeEnvFields) {
      final raw = (newValues[spec.key] ?? '').trim();
      final storageKey = '$_envPrefix${spec.key}';
      if (raw.isEmpty) {
        updated.remove(spec.key);
        await _storage.delete(key: storageKey);
      } else {
        updated[spec.key] = raw;
        await _storage.write(key: storageKey, value: raw);
      }
    }

    state = state.copyWith(values: updated, loaded: true);
  }

  Future<void> setCustomEntry(String rawKey, String rawValue) async {
    await ensureLoaded();
    final key = rawKey.trim().toUpperCase().replaceAll(RegExp(r'[^A-Z0-9_]+'), '_');
    if (key.isEmpty) return;

    final updatedCustom = Map<String, String>.from(state.customValues);
    updatedCustom[key] = rawValue.trim();

    await _storage.write(key: '$_customPrefix$key', value: rawValue.trim());
    await _storage.write(key: _customKeysIndex, value: jsonEncode(updatedCustom.keys.toList()));
    state = state.copyWith(customValues: updatedCustom, loaded: true);
  }

  Future<void> removeCustomEntry(String key) async {
    await ensureLoaded();
    final updatedCustom = Map<String, String>.from(state.customValues);
    updatedCustom.remove(key);

    await _storage.delete(key: '$_customPrefix$key');
    await _storage.write(key: _customKeysIndex, value: jsonEncode(updatedCustom.keys.toList()));
    state = state.copyWith(customValues: updatedCustom, loaded: true);
  }

  Future<void> mergeCustomEntries(Map<String, String> entries) async {
    await ensureLoaded();
    final updatedCustom = Map<String, String>.from(state.customValues);
    for (final entry in entries.entries) {
      final key = entry.key.trim().toUpperCase().replaceAll(RegExp(r'[^A-Z0-9_]+'), '_');
      if (key.isEmpty) continue;
      updatedCustom[key] = entry.value.trim();
      await _storage.write(key: '$_customPrefix$key', value: entry.value.trim());
    }
    await _storage.write(key: _customKeysIndex, value: jsonEncode(updatedCustom.keys.toList()));
    state = state.copyWith(customValues: updatedCustom, loaded: true);
  }

  Future<void> clearAll() async {
    await ensureLoaded();
    for (final spec in kRuntimeEnvFields) {
      await _storage.delete(key: '$_envPrefix${spec.key}');
    }
    for (final key in state.customValues.keys) {
      await _storage.delete(key: '$_customPrefix$key');
    }
    await _storage.delete(key: _customKeysIndex);
    state = const RuntimeEnvState(values: {}, customValues: {}, loaded: true);
  }
}
