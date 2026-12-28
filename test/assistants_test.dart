import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/screens/assistants_screen.dart';
import 'package:muslim_leader/services/assistant_links.dart';
import 'package:muslim_leader/theme/app_themes.dart';

import 'helpers/test_helper.dart';

class _Links implements AssistantLinks {
  final links = <AssistantLink>[];
  bool offline = false;

  @override
  Future<List<AssistantLink>> all() async => [...links];

  @override
  Future<String> create(String label, Set<AssistantPart> parts) async {
    if (offline) throw Exception('offline');
    links.add(AssistantLink(id: '${links.length}', label: label, parts: {...parts}, expiresAt: DateTime(2027, 3, 26)));
    return assistantUrl('ab' * 32);
  }

  @override
  Future<void> close(String id) async => links.removeWhere((l) => l.id == id);
}

Future<void> _open(WidgetTester t, _Links links) async {
  t.view.physicalSize = const Size(420, 1500);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(ProviderScope(
    overrides: [...clockAt(DateTime(2026, 12, 26, 11)), assistantLinksProvider.overrideWithValue(links)],
    child: MaterialApp(
      theme: AppThemes.getTheme(UserRole.adultMale),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: const AssistantsScreen(),
    ),
  ));
  await _settle(t);
}

// The page breathes all the time, so it never settles.
Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 8; i++) {
    await t.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  setUp(openTestBoxes);
  tearDown(Hive.close);

  testWidgets('opens only the ticked parts, copies the link, and closes it', (t) async {
    final links = _Links();
    String? copied;
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (c) async {
      if (c.method == 'Clipboard.setData') copied = (c.arguments as Map)['text'] as String;
      return null;
    });
    await _open(t, links);

    // Nothing is ticked for the user, and nothing is made without a tick.
    await t.tap(find.text('اربط بـ Claude'));
    await _settle(t);
    expect(links.links, isEmpty);
    expect(find.text('علّم على جزء واحد على الأقل'), findsOneWidget);

    await t.tap(find.text('العبادات'));
    await t.tap(find.text('المصاريف'));
    await _settle(t);
    await t.tap(find.text('المصاريف')); // changed their mind
    await _settle(t);
    await t.tap(find.text('اربط بـ Claude'));
    await _settle(t);
    expect(links.links.single.label, 'Claude');
    expect(links.links.single.parts, {AssistantPart.worship});
    expect(copied, assistantUrl('ab' * 32), reason: 'one press makes the link and copies it');

    copied = null;
    await t.tap(find.text('اللينك كامل'));
    await _settle(t);
    expect(copied, assistantUrl('ab' * 32));

    await t.tap(find.text('اقفله'));
    await _settle(t);
    await t.tap(find.descendant(of: find.byType(AlertDialog), matching: find.text('اقفله')));
    await _settle(t);
    expect(links.links, isEmpty);
    expect(find.text('اللينك كامل'), findsNothing, reason: 'the closed link must not stay on the page');
  });

  testWidgets('says so when the link could not be made', (t) async {
    final links = _Links()..offline = true;
    await _open(t, links);
    await t.tap(find.text('المهام'));
    await t.tap(find.text('اربط بـ Claude'));
    await _settle(t);
    expect(find.textContaining('ماظبطتش'), findsOneWidget);
    expect(find.text('اللينك كامل'), findsNothing);
  });

  test('the app, the database and the server agree on the parts', () {
    final names = [for (final p in AssistantPart.values) p.name];
    final sql = File('supabase/migrations/20261226120000_assistant_links.sql').readAsStringSync();
    final server = File('supabase/functions/mcp/index.ts').readAsStringSync();
    expect(sql, contains("parts <@ array[${names.map((n) => "'$n'").join(', ')}]"));
    for (final n in names) {
      expect(server, contains('has("$n")'));
    }
  });
}
