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
import 'package:muslim_leader/services/assistant_invites.dart';
import 'package:muslim_leader/services/assistant_links.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/room/day_doors.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import 'helpers/door.dart';
import 'helpers/test_helper.dart';

Future<void> _open(WidgetTester t, Door door, {Widget home = const AssistantsScreen(), Locale locale = const Locale('ar')}) async {
  t.view.physicalSize = const Size(420, 1500);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(ProviderScope(
    overrides: [...clockAt(DateTime(2026, 12, 26, 11)), ...door.overrides],
    child: MaterialApp(
      theme: AppThemes.getTheme(UserRole.adultMale),
      locale: locale,
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: home,
    ),
  ));
  await _settle(t);
}

// The page breathes all the time, so it never settles.
Future<void> _settle(WidgetTester t, [int n = 8]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 200));
  }
}

Future<void> _tap(WidgetTester t, String text) async {
  await t.tap(find.text(text));
  await _settle(t);
}

void main() {
  String? copied;
  final shared = <String>[];
  setUp(() async {
    await openTestBoxes();
    copied = null;
    shared.clear();
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    m.setMockMethodCallHandler(SystemChannels.platform, (c) async {
      if (c.method == 'Clipboard.setData') copied = (c.arguments as Map)['text'] as String;
      return null;
    });
    m.setMockMethodCallHandler(const MethodChannel('dev.fluttercommunity.plus/share'), (c) async {
      shared.add((c.arguments as Map)['text'] as String);
      return 'com.example.assistant';
    });
  });
  tearDown(Hive.close);

  testWidgets('one message, a knock, one tap: in, and closed with a tap', (t) async {
    final door = Door();
    await _open(t, door);
    await _tap(t, 'Muse');

    // Nothing is open for the person, and nothing is made without a choice.
    await _tap(t, 'اكتب الرسالة');
    expect(door.invites, isEmpty);
    expect(find.text('علّم على جزء واحد على الأقل'), findsOneWidget);

    await _tap(t, 'عبادتي');
    await _tap(t, 'مصاريفي');
    await _tap(t, 'مصاريفي'); // changed their mind
    await _tap(t, 'اكتب الرسالة');
    final it = door.invites.single;
    expect(it.name, 'Muse');
    expect(it.parts, {AssistantPart.worship});
    expect(it.canSend, isFalse, reason: 'sending is off until they turn it on');

    await _tap(t, 'ابعتها');
    expect(shared.single, contains('{"code":"${Door.code}"}'));
    expect(shared.single, contains('/functions/v1/mcp/connect\n'));
    expect(shared.single.split('/connect')[0], isNot(contains(Door.code)), reason: 'a link preview must not carry the code');
    expect(find.text('مستنيين Muse'), findsOneWidget);

    door.knock();
    await _settle(t, 25); // it looks every four seconds
    expect(find.text('Muse على الباب'), findsOneWidget);
    expect(find.text('47'), findsOneWidget);
    expect(door.guests, isEmpty, reason: 'nobody is in before the tap');

    await _tap(t, 'هو، افتحله');
    expect(door.guests.single.name, 'Muse');
    expect(find.text('مين عندنا'), findsOneWidget);
    expect(find.text('لسه ماقراش حاجة'), findsOneWidget);

    await t.tap(find.bySemanticsLabel('مهامي'));
    await _settle(t);
    expect(door.guests.single.parts, {AssistantPart.worship, AssistantPart.tasks});
    await t.tap(find.bySemanticsLabel('ويبعتلي اللي عملته'));
    await _settle(t);
    expect(door.guests.single.canSend, isTrue);

    await _tap(t, 'اقفله');
    expect(door.guests, isEmpty);
    expect(find.text('مابقاش يشوف حاجة'), findsOneWidget);
    await _tap(t, 'رجّعه');
    expect(door.guests.single.parts, {AssistantPart.worship, AssistantPart.tasks}, reason: 'back as it was');
  });

  testWidgets('"not it" throws the key away', (t) async {
    final door = Door()..coming('Muse', knocked: true);
    await _open(t, door);
    expect(find.text('Muse على الباب'), findsOneWidget, reason: 'whoever is at the door comes first');
    await _tap(t, 'مش هو');
    expect(door.invites, isEmpty);
    expect(door.guests, isEmpty);
    expect(find.text('وصّل مساعد'), findsOneWidget);
  });

  testWidgets('a late code asks for a new message with the same choices', (t) async {
    final door = Door();
    await _open(t, door);
    await _tap(t, 'Instinct');
    await _tap(t, 'مهامي');
    door.life = const Duration(seconds: -1);
    await _tap(t, 'اكتب الرسالة');
    expect(find.text('الكود خلص وقته'), findsOneWidget);
    door.life = const Duration(minutes: 10);
    await _tap(t, 'رسالة جديدة');
    expect(door.invites.single.name, 'Instinct');
    expect(door.invites.single.parts, {AssistantPart.tasks});
    expect(find.text('رسالتك لـ Instinct'), findsOneWidget);
  });

  testWidgets('a key for its own safe box, shown once and copied', (t) async {
    final door = Door()..coming('Muse');
    await _open(t, door);
    await _tap(t, 'طلب منّك مفتاح؟');
    await _tap(t, 'العنوان');
    expect(copied, assistantAddress);
    await _tap(t, 'طلّع المفتاح');
    await _tap(t, 'المفتاح');
    expect(copied, Door.key);
    await _tap(t, 'تمام، حطّيته');
    expect(door.guests.single.name, 'Muse');
    expect(find.text(Door.key), findsNothing);
  });

  testWidgets('Claude has its own button, and the message can be English', (t) async {
    final door = Door();
    await _open(t, door);
    expect(find.text('افتح Claude'), findsOneWidget);
    expect(claudeInstallLink.toString(), 'https://claude.ai/customize/connectors?modal=add-custom-connector&connectorName=Wanas&connectorUrl=https%3A%2F%2Fbakhswdvsuxbuivhtkmh.supabase.co%2Ffunctions%2Fv1%2Fmcp');
    await _tap(t, 'غيرهم');
    await t.enterText(find.byType(TextField), 'Poke');
    await _tap(t, 'مهامي');
    await _tap(t, 'اكتب الرسالة');
    await _tap(t, 'English');
    await _tap(t, 'انسخها');
    expect(copied, startsWith('Connect yourself to Wanas'));
    expect(door.invites.single.name, 'Poke');
  });

  testWidgets('says so in plain words when it did not work', (t) async {
    final door = Door()..error = Exception('offline');
    await _open(t, door);
    await _tap(t, 'Muse');
    await _tap(t, 'مهامي');
    await _tap(t, 'اكتب الرسالة');
    expect(find.textContaining('ماظبطتش'), findsOneWidget);
    await _settle(t, 40);
    door.error = const PostgrestException(message: 'too many assistants');
    await _tap(t, 'اكتب الرسالة');
    expect(find.textContaining('10 مساعدين'), findsOneWidget);
  });

  testWidgets('an older link still shows, and closes for good after asking', (t) async {
    final door = Door()..links.add(AssistantLink(id: '1', label: 'ChatGPT', parts: {AssistantPart.tasks}, expiresAt: DateTime(2027, 3, 26)));
    await _open(t, door);
    expect(find.text('ChatGPT'), findsOneWidget);
    await _tap(t, 'اقفله');
    expect(door.links, hasLength(1));
    await t.tap(find.descendant(of: find.byType(AlertDialog), matching: find.text('اقفله')));
    await _settle(t);
    expect(door.links, isEmpty);
    expect(find.text('رجّعه'), findsNothing);
  });

  testWidgets('the day has one line while somebody is at the door', (t) async {
    final door = Door()..coming('Muse');
    await _open(t, door, home: const Scaffold(body: DoorLine()));
    expect(find.textContaining('على الباب'), findsNothing, reason: 'nobody knocked yet');
    await t.pumpWidget(const SizedBox());
    door.knock();
    await _open(t, door, home: const Scaffold(body: DoorLine()));
    await _tap(t, 'Muse على الباب، تفتحله؟');
    await _tap(t, 'هو، افتحله');
    await _tap(t, 'رجوع');
    expect(find.textContaining('على الباب'), findsNothing);
  });

  test('the app, the database and the server agree on the parts', () {
    final names = [for (final p in AssistantPart.values) p.name];
    final sql = File('supabase/migrations/20261226120000_assistant_links.sql').readAsStringSync();
    final server = File('supabase/functions/mcp/index.ts').readAsStringSync();
    expect(sql, contains("parts <@ array[${names.map((n) => "'$n'").join(', ')}]"));
    expect(File('supabase/migrations/20270102120000_assistant_invites.sql').readAsStringSync(), contains("parts <@ array[${names.map((n) => "'$n'").join(', ')}]"));
    for (final n in names) {
      expect(server, contains('has("$n")'));
    }
  });
}
