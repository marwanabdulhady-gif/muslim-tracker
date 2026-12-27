import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import '../data/docs/synced_doc.dart' show authUserIdProvider;
import '../models/user_role.dart';
import '../providers/app_providers.dart' show userRoleProvider;

// The user's own AI key. The app talks to the company they chose, straight
// from the phone; nothing passes through a server of ours.

/// Where the key is from.
enum ApiKind {
  gemini('Google Gemini', 'https://generativelanguage.googleapis.com/v1beta/openai', 'https://aistudio.google.com/apikey'),
  claude('Claude', 'https://api.anthropic.com/v1', 'https://platform.claude.com/settings/keys'),
  openai('ChatGPT (OpenAI)', 'https://api.openai.com/v1', 'https://platform.openai.com/api-keys'),
  openrouter('OpenRouter', 'https://openrouter.ai/api/v1', 'https://openrouter.ai/settings/keys'),

  /// Any address that speaks OpenAI's chat format.
  custom('', '', '');

  final String label, base, keyPage;
  const ApiKind(this.label, this.base, this.keyPage);
}

/// The key and how it may be used. Kept only in the phone's secure storage:
/// never in Hive, the cloud copy or a log.
class ApiSetup {
  final ApiKind kind;
  final String key, model, address;

  /// The coach may also read reflections, moods and relatives' names.
  final bool personal;

  /// Off: the key stays saved but nothing is sent.
  final bool on;

  const ApiSetup({required this.kind, required this.key, this.model = '', this.address = '', this.personal = false, this.on = true});

  String get base => (kind == ApiKind.custom ? address : kind.base).replaceAll(RegExp(r'/+$'), '');

  ApiSetup copyWith({String? model, bool? personal, bool? on}) =>
      ApiSetup(kind: kind, key: key, address: address, model: model ?? this.model, personal: personal ?? this.personal, on: on ?? this.on);

  Map<String, dynamic> toJson() =>
      {'kind': kind.name, 'key': key, 'model': model, 'address': address, 'personal': personal, 'on': on};

  static ApiSetup? fromJson(Object? j) {
    if (j is! Map) return null;
    final kind = ApiKind.values.asNameMap()[j['kind']];
    final key = j['key'];
    if (kind == null || key is! String || key.isEmpty) return null;
    return ApiSetup(
      kind: kind,
      key: key,
      model: '${j['model'] ?? ''}',
      address: '${j['address'] ?? ''}',
      personal: j['personal'] == true,
      on: j['on'] != false,
    );
  }

  @override
  String toString() => 'ApiSetup(${kind.name}, $model)'; // never the key
}

/// A pasted key without the spaces and line breaks around or inside it.
String cleanKey(String raw) => raw.replaceAll(RegExp('[\\s\u200B-\u200F\u202A-\u202E\u2066-\u2069\uFEFF]'), '');

/// An https address, or null. A key is never sent over plain http.
String? cleanAddress(String raw) {
  var t = raw.trim().replaceAll(RegExp(r'/+$'), '');
  if (t.isEmpty) return null;
  if (!t.contains('://')) t = 'https://$t';
  t = t.replaceFirst(RegExp(r'/chat/completions$'), '');
  final u = Uri.tryParse(t);
  return u == null || u.scheme != 'https' || !u.host.contains('.') || u.userInfo.isNotEmpty || u.hasQuery ? null : t;
}

/// Why a call to the AI company failed, for a clear message.
class ApiProblem implements Exception {
  /// bad_key | no_money | limit | no_model | offline | busy | refusal | server
  final String code;
  const ApiProblem(this.code);
  @override
  String toString() => 'ApiProblem($code)';
}

class ApiModel {
  final String id, name;
  const ApiModel(this.id, [String? name]) : name = name ?? id;
}

/// A tool the model asks the app to run. [args] is null when it wasn't valid.
class ApiCall {
  final String id, name;
  final Map<String, dynamic>? args;
  const ApiCall(this.id, this.name, this.args);
}

class ApiTurn {
  final String text;
  final List<ApiCall> calls;
  const ApiTurn(this.text, this.calls);
}

/// A tool as the model sees it. [parameters] is a JSON schema.
class ApiTool {
  final String name, description;
  final Map<String, dynamic> parameters;
  const ApiTool(this.name, this.description, this.parameters);
}

/// One question and everything said while answering it. What the model said is
/// sent back exactly as it came: some models refuse a changed copy.
abstract class ApiTalk {
  Future<ApiTurn> next();

  /// Adds what the tools answered, in the order of the calls.
  void answer(List<({ApiCall call, String result, bool failed})> results);

  /// Adds a word from the app itself.
  void note(String text);
}

class CoachApi {
  final http.Client Function() _client;
  final Duration wait;
  CoachApi([this._client = http.Client.new, this.wait = const Duration(seconds: 90)]);

  Map<String, String> _headers(ApiSetup s) => s.kind == ApiKind.claude
      ? {'x-api-key': s.key, 'anthropic-version': '2026-10-21', if (_fallsBack(s.model)) 'anthropic-beta': 'server-side-fallback-2026-07-01'}
      : {'Authorization': 'Bearer ${s.key}'};

  /// Claude models that can hand a wrongly refused question to another one.
  static bool _fallsBack(String model) => model.startsWith(RegExp(r'claude-(?:opus-5|fable-5|sonnet-5-[56])'));

  /// The models this key can use, those fit for chat only.
  Future<List<ApiModel>> models(ApiSetup s) async {
    final json = await _send(s, 'GET', s.kind == ApiKind.claude ? '/models?limit=100' : '/models');
    final data = json['data'];
    return [
      if (data is List)
        for (final m in data.whereType<Map>())
          if ('${m['id'] ?? ''}'.replaceFirst(RegExp('^models/'), '') case final id when id.isNotEmpty && _canChat(id, m))
            ApiModel(id, (m['display_name'] ?? m['name']) as String?),
    ];
  }

  static bool _canChat(String id, Map m) {
    final can = m['supported_parameters'];
    if (can is List && !can.contains('tools')) return false; // OpenRouter says what each one can do
    return !id.contains(RegExp(
        r'embed|image|imagen|veo|tts|audio|live|realtime|transcri|whisper|dall|moderation|sora|aqa|robotics|computer-use|lyria|instruct|babbage|davinci|search|codex|deep-research|gemma'));
  }

  /// The models worth trying first, best fit first.
  static List<String> bestFor(ApiKind kind, List<ApiModel> models) {
    final ids = [for (final m in models) m.id];
    double version(String id) => double.tryParse(RegExp(r'\d+(?:[.-]\d{1,2}(?!\d))?').firstMatch(id)?[0]?.replaceAll('-', '.') ?? '') ?? 0;
    List<String> newest(RegExp like) => ids.where(like.hasMatch).toList()..sort((a, b) => version(b).compareTo(version(a)));
    final first = switch (kind) {
      // the free keys usually cover the Flash models
      ApiKind.gemini => [
          ...ids.where((x) => x == 'gemini-flash-latest'),
          ...newest(RegExp(r'^gemini-[\d.]+-flash$')),
          ...newest(RegExp(r'^gemini-[\d.]+-flash-lite$')),
        ],
      ApiKind.claude => [...ids.where((x) => x == 'claude-opus-5-6'), ...newest(RegExp('^claude-opus-'))],
      ApiKind.openai => [...newest(RegExp(r'^gpt-[\d.]+-sol$')), ...newest(RegExp(r'^gpt-[\d.]+-luna$')), ...newest(RegExp(r'^gpt-[\d.]+(?:-mini)?$'))],
      ApiKind.openrouter => [...ids.where((x) => x == 'openrouter/auto'), ...newest(RegExp(r'^google/gemini-[\d.]+-flash$'))],
      ApiKind.custom => const <String>[],
    };
    return {...first, if (first.isEmpty) ...ids}.take(4).toList();
  }

  ApiTalk talk(ApiSetup s, {required String system, required List<Map<String, dynamic>> chat, List<ApiTool> tools = const []}) =>
      s.kind == ApiKind.claude ? _ClaudeTalk(this, s, system, chat, tools) : _OpenAiTalk(this, s, system, chat, tools);

  Future<Map<String, dynamic>> _send(ApiSetup s, String method, String path, [Map<String, dynamic>? body, bool again = true]) async {
    final client = _client();
    try {
      // a redirect would carry the key to another address
      final req = http.Request(method, Uri.parse('${s.base}$path'))
        ..followRedirects = false
        ..headers.addAll(_headers(s));
      if (body != null) {
        req.headers['content-type'] = 'application/json';
        req.body = jsonEncode(body);
      }
      final res = await http.Response.fromStream(await client.send(req).timeout(wait)).timeout(wait);
      final text = utf8.decode(res.bodyBytes, allowMalformed: true);
      if (res.statusCode == 200) {
        final j = jsonDecode(text);
        if (j is Map<String, dynamic>) return j;
        throw const ApiProblem('server');
      }
      final code = _why(res.statusCode, text);
      final after = int.tryParse(res.headers['retry-after'] ?? '');
      if (again && (code == 'busy' || (code == 'limit' && after != null)) && (after ?? 2) <= 10) {
        await Future.delayed(Duration(seconds: after ?? 2));
        return await _send(s, method, path, body, false);
      }
      debugPrint('coach api: ${s.kind.name} ${res.statusCode}'); // not the body: it may repeat the key
      throw ApiProblem(code);
    } on ApiProblem {
      rethrow;
    } on FormatException catch (_) {
      throw const ApiProblem('server');
    } on TimeoutException {
      throw const ApiProblem('busy');
    } on ArgumentError catch (_) {
      throw const ApiProblem('bad_key'); // characters no header can carry
    } catch (e) {
      debugPrint('coach api: ${e.runtimeType}');
      throw const ApiProblem('offline');
    } finally {
      client.close();
    }
  }

  static String _why(int status, String body) {
    final t = body.toLowerCase();
    if (status == 401 || status == 403 || t.contains('api key not valid') || t.contains('valid api key') || t.contains('api_key_invalid')) return 'bad_key';
    if (status == 402 || t.contains('insufficient_quota') || t.contains('credit balance') || t.contains('billing_hard_limit')) return 'no_money';
    if (status == 429) return 'limit';
    if (status == 404) return 'no_model';
    if (status >= 500) return 'busy';
    return 'server';
  }
}

Map<String, dynamic>? _args(Object? raw) {
  if (raw is Map) return Map<String, dynamic>.from(raw);
  if (raw is! String) return null;
  if (raw.trim().isEmpty) return {}; // a tool with nothing to fill in
  try {
    final j = jsonDecode(raw);
    return j is Map<String, dynamic> ? j : null;
  } on FormatException {
    return null;
  }
}

class _OpenAiTalk implements ApiTalk {
  final CoachApi api;
  final ApiSetup s;
  final List<ApiTool> tools;
  final List<Map<String, dynamic>> _messages;
  _OpenAiTalk(this.api, this.s, String system, List<Map<String, dynamic>> chat, this.tools)
      : _messages = [{'role': 'system', 'content': system}, ...chat];

  @override
  Future<ApiTurn> next() async {
    final j = await api._send(s, 'POST', '/chat/completions', {
      'model': s.model,
      'messages': _messages,
      if (tools.isNotEmpty)
        'tools': [
          for (final t in tools)
            {'type': 'function', 'function': {'name': t.name, 'description': t.description, 'parameters': t.parameters}},
        ],
      // OpenAI's newer models only take tools here with this
      if (s.kind == ApiKind.openai && s.model.startsWith(RegExp(r'gpt-(?:5\.[1-9]|[6-9])'))) 'reasoning_effort': 'none',
      if (s.kind == ApiKind.openrouter) 'max_tokens': 8000, // it holds credit for the longest answer allowed
    });
    final choice = (j['choices'] is List ? j['choices'] as List : const []).whereType<Map>().firstOrNull;
    final m = choice?['message'];
    if (choice == null || m is! Map) throw const ApiProblem('server');
    final text = m['content'] is String ? (m['content'] as String).trim() : '';
    final calls = [
      for (final (i, c) in (m['tool_calls'] is List ? m['tool_calls'] as List : const []).whereType<Map>().indexed)
        if (c['function'] case final Map f) ApiCall('${c['id'] ?? 'call_$i'}', '${f['name']}', _args(f['arguments'])),
    ];
    if (calls.isEmpty && text.isEmpty && (choice['finish_reason'] == 'content_filter' || m['refusal'] is String)) throw const ApiProblem('refusal');
    _messages.add({'role': 'assistant', ...m.cast<String, dynamic>()});
    return ApiTurn(text, calls);
  }

  @override
  void answer(List<({ApiCall call, String result, bool failed})> results) =>
      _messages.addAll([for (final r in results) {'role': 'tool', 'tool_call_id': r.call.id, 'content': r.result}]);

  @override
  void note(String text) => _messages.add({'role': 'user', 'content': text});
}

class _ClaudeTalk implements ApiTalk {
  final CoachApi api;
  final ApiSetup s;
  final String system;
  final List<ApiTool> tools;
  final List<Map<String, dynamic>> _messages;
  _ClaudeTalk(this.api, this.s, this.system, List<Map<String, dynamic>> chat, this.tools) : _messages = [...chat];

  @override
  Future<ApiTurn> next() async {
    final j = await api._send(s, 'POST', '/messages', {
      'model': s.model,
      'max_tokens': 16000,
      'cache_control': {'type': 'ephemeral'}, // each step repeats the ones before it
      if (CoachApi._fallsBack(s.model)) 'fallbacks': 'default',
      'system': system,
      if (tools.isNotEmpty) 'tools': [for (final t in tools) {'name': t.name, 'description': t.description, 'input_schema': t.parameters}],
      'messages': _messages,
    });
    final content = j['content'];
    if (content is! List) throw const ApiProblem('server');
    if (j['stop_reason'] == 'refusal') throw const ApiProblem('refusal');
    final blocks = content.whereType<Map>();
    _messages.add({'role': 'assistant', 'content': content});
    return ApiTurn(
      [for (final b in blocks) if (b['type'] == 'text') '${b['text']}'].join('\n').trim(),
      // a call cut short by the length limit must not run
      j['stop_reason'] != 'tool_use' ? const [] : [for (final b in blocks) if (b['type'] == 'tool_use') ApiCall('${b['id']}', '${b['name']}', _args(b['input']))],
    );
  }

  @override
  void answer(List<({ApiCall call, String result, bool failed})> results) => _messages.add({
        'role': 'user',
        'content': [
          for (final r in results)
            {'type': 'tool_result', 'tool_use_id': r.call.id, 'content': r.result, if (r.failed) 'is_error': true},
        ],
      });

  @override
  void note(String text) => _messages.add({'role': 'user', 'content': text});
}

final coachApiProvider = Provider<CoachApi>((ref) => CoachApi());

// ---------------------------------------------------------------- the saved key

abstract class SecretStore {
  Future<String?> read(String name);
  Future<void> write(String name, String? value);
}

class PhoneSecretStore implements SecretStore {
  static const _s = FlutterSecureStorage();
  @override
  Future<String?> read(String name) => _s.read(key: name);
  @override
  Future<void> write(String name, String? value) => value == null ? _s.delete(key: name) : _s.write(key: name, value: value);
}

final secretStoreProvider = Provider<SecretStore>((ref) => PhoneSecretStore());

/// This account's key on this phone, or null. Another account on the same
/// phone doesn't get it.
class ApiSetupNotifier extends StateNotifier<ApiSetup?> {
  final SecretStore _store;
  final String _name;
  late final Future<void> ready;
  ApiSetupNotifier(this._store, String user)
      : _name = 'coach_api_$user',
        super(null) {
    ready = _load();
  }

  Future<void> _load() async {
    try {
      final raw = await _store.read(_name);
      if (raw != null && mounted) state = ApiSetup.fromJson(jsonDecode(raw));
    } catch (e) {
      debugPrint('coach key: ${e.runtimeType}'); // unreadable (a phone restored from a backup): ask for it again
    }
  }

  /// Saves [s] (null forgets the key). False when the phone couldn't.
  Future<bool> set(ApiSetup? s) async {
    try {
      await _store.write(_name, s == null ? null : jsonEncode(s.toJson()));
    } catch (e) {
      debugPrint('coach key: ${e.runtimeType}');
      return false;
    }
    if (mounted) state = s;
    return true;
  }
}

final apiSetupProvider = StateNotifierProvider<ApiSetupNotifier, ApiSetup?>(
    (ref) => ApiSetupNotifier(ref.watch(secretStoreProvider), ref.watch(authUserIdProvider.select((u) => u.valueOrNull ?? 'guest'))));

/// The key to answer with now, or null. Never for a child's page.
final activeApiProvider = Provider<ApiSetup?>((ref) {
  final s = ref.watch(apiSetupProvider);
  return s != null && s.on && s.model.isNotEmpty && ref.watch(userRoleProvider) != UserRole.child ? s : null;
});
