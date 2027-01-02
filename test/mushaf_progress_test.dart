import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:muslim_leader/data/halaqa.dart';
import 'package:muslim_leader/data/quran/quran_text.dart';
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/providers/app_providers.dart';
import 'package:muslim_leader/screens/mushaf_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'helpers/test_helper.dart';

// Reading in the mushaf used to only remember the page you stopped on; the
// pages read never reached today's pages, the portion or the khatma.
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    // Supabase listens for links; nothing answers here.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('com.llfbandit.app_links/events'), (_) async => null);
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(url: 'http://localhost:1', anonKey: 'x', debug: false);
  });

  // Tanzil's text has the basmala at the front of each surah's first ayah.
  testWidgets('the basmala shows once at the start of a surah, apart from its first ayah', (tester) async {
    late QuranText q;
    await tester.runAsync(() async {
      await openTestBoxes();
      q = await QuranText.load();
    });
    Hive.box('settings').put('halaqaOn', false);
    for (final surah in [1, 2, 9, 97, 114]) {
      await tester.pumpWidget(ProviderScope(
        key: ValueKey(surah),
        overrides: [halaqaBackendProvider.overrideWithValue(MemoryHalaqa())],
        child: MaterialApp(
          theme: AppThemes.getTheme(UserRole.adultMale, lang: 'ar'),
          locale: const Locale('ar'),
          localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
          supportedLocales: const [Locale('en'), Locale('ar')],
          home: MushafScreen(surah: surah),
        ),
      ));
      for (var i = 0; i < 20 && find.byType(PageView).evaluate().isEmpty; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
        await tester.pump(const Duration(milliseconds: 100));
      }
      final shown = tester.widgetList<RichText>(find.byType(RichText, skipOffstage: false)).map((t) => t.text.toPlainText()).join('\n');
      final starts = q.pages[q.pageOf(surah) - 1].where((r) => r.from == 1 && r.surah != 9).length;
      expect(q.ayah(1, 1).allMatches(shown).length, starts, reason: 'surah $surah');
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('a page read in the mushaf counts toward today, once', (tester) async {
    await tester.runAsync(() async {
      await openTestBoxes();
      await QuranText.load();
    });
    Hive.box('settings').putAll({'halaqaOn': false, 'mushafPage': 10});
    final scope = ProviderContainer(overrides: [halaqaBackendProvider.overrideWithValue(MemoryHalaqa())]);
    addTearDown(scope.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: scope,
      child: MaterialApp(
        theme: AppThemes.getTheme(UserRole.adultMale, lang: 'ar'),
        locale: const Locale('ar'),
        localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
        supportedLocales: const [Locale('en'), Locale('ar')],
        home: const MushafScreen(),
      ),
    ));
    for (var i = 0; i < 20 && find.byType(PageView).evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    final before = scope.read(dailyEntryProvider).quranPages;
    final view = find.byType(PageView);

    // a quick flick past a page is not reading it
    await tester.fling(view, const Offset(300, 0), 1500);
    await tester.pumpAndSettle();
    expect(Hive.box('settings').get('mushafPage'), 11);
    expect(scope.read(dailyEntryProvider).quranPages, before);

    // stay on the page, then turn on: one page read
    await tester.runAsync(() => Future<void>.delayed(MushafScreen.readAfter + const Duration(milliseconds: 200)));
    await tester.fling(view, const Offset(300, 0), 1500);
    await tester.pumpAndSettle();
    expect(Hive.box('settings').get('mushafPage'), 12);
    expect(scope.read(dailyEntryProvider).quranPages, before + 1);
    expect(scope.read(dailyEntryProvider).quranRead, isTrue);

    // back to it and on again the same day: still one
    await tester.fling(view, const Offset(-300, 0), 1500);
    await tester.pumpAndSettle();
    await tester.runAsync(() => Future<void>.delayed(MushafScreen.readAfter + const Duration(milliseconds: 200)));
    await tester.fling(view, const Offset(300, 0), 1500);
    await tester.pumpAndSettle();
    expect(scope.read(dailyEntryProvider).quranPages, before + 1);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 2));
  });
}
