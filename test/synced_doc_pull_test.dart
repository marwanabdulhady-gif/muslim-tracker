import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:muslim_leader/data/docs/synced_doc.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// A document of any kind, as the app keeps them.
class _Doc extends SyncedDocNotifier<String> {
  _Doc() : super('thing', 'empty');
  @override
  String decode(Map<String, dynamic> json) => json['v'] as String;
  @override
  Map<String, dynamic> encode(String value) => {'v': value};
}

const _uid = '00000000-0000-4000-8000-00000000000a';

/// The one row the pretend server holds, and what it was asked.
Map<String, dynamic>? _row;
final _asked = <String>[];

Future<http.Response> _server(http.Request q) async {
  http.Response json(Object? v) => http.Response(jsonEncode(v), 200, request: q, headers: {'content-type': 'application/json; charset=utf-8'});
  if (!q.url.path.endsWith('/user_docs')) return json({});
  if (q.method == 'POST') {
    _asked.add('write');
    final sent = jsonDecode(q.body);
    _row = Map<String, dynamic>.from((sent is List ? sent.first : sent) as Map);
    return http.Response('', 201, request: q);
  }
  final columns = q.url.queryParameters['select']!;
  _asked.add(columns);
  return json([
    if (_row != null) {for (final c in columns.split(',')) c: _row![c]},
  ]);
}

void main() {
  late Box docs;
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('com.llfbandit.app_links/messages'), (_) async => null);
    docs = await Hive.openBox('user_docs', bytes: Uint8List(0));
    await Hive.openBox('settings', bytes: Uint8List(0));
    await Supabase.initialize(
      url: 'http://localhost',
      anonKey: 'test',
      httpClient: MockClient(_server),
      authOptions: const FlutterAuthClientOptions(localStorage: EmptyLocalStorage(), autoRefreshToken: false, detectSessionInUri: false),
    );
    String part(Object v) => base64Url.encode(utf8.encode(jsonEncode(v))).replaceAll('=', '');
    final until = DateTime.now().millisecondsSinceEpoch ~/ 1000 + 3600;
    await Supabase.instance.client.auth.recoverSession(jsonEncode({
      'access_token': '${part({'alg': 'HS256', 'typ': 'JWT'})}.${part({'sub': _uid, 'exp': until})}.x',
      'refresh_token': 'r', 'token_type': 'bearer', 'expires_in': 3600, 'expires_at': until,
      'user': {'id': _uid, 'aud': 'authenticated', 'app_metadata': {}, 'user_metadata': {}, 'created_at': '2026-01-01T00:00:00Z'},
    }));
    expect(Supabase.instance.client.auth.currentUser?.id, _uid);
  });
  setUp(() async {
    _row = null;
    _asked.clear();
    await docs.clear();
  });
  Future<void> local(String v, String at) => docs.put('${_uid}_thing', jsonEncode({'data': {'v': v}, 'updatedAt': at}));
  Map<String, dynamic> row(String v, String at) => {'key': 'thing', 'content': {'v': v}, 'updated_at': at};
  Future<_Doc> start() async {
    final d = _Doc();
    await Future<void>.delayed(const Duration(milliseconds: 60));
    return d;
  }

  test('the same copy on both sides: only its date is asked', () async {
    await local('mine', '2027-01-01T10:00:00.000Z');
    _row = row('mine', '2027-01-01T10:00:00.000Z');
    expect((await start()).state, 'mine');
    expect(_asked, ['updated_at']);
  });
  test('a newer copy in the account comes down whole', () async {
    await local('old', '2027-01-01T10:00:00.000Z');
    _row = row('new', '2027-01-01T11:00:00.000Z');
    expect((await start()).state, 'new');
    expect(_asked, ['updated_at', 'content,updated_at']);
    expect(jsonDecode(docs.get('${_uid}_thing') as String)['data'], {'v': 'new'});
  });
  test('a new phone gets what the account has', () async {
    _row = row('saved', '2027-01-01T11:00:00.000Z');
    expect((await start()).state, 'saved');
  });
  test('a newer copy on the phone goes up, and so does one the account never had', () async {
    await local('mine', '2027-01-01T12:00:00.000Z');
    _row = row('old', '2027-01-01T11:00:00.000Z');
    expect((await start()).state, 'mine');
    expect(_row!['content'], {'v': 'mine'});
    _row = null;
    await start();
    expect(_row!['content'], {'v': 'mine'});
  });
}
