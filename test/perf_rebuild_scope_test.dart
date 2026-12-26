import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:muslim_leader/models/daily_entry.dart';
import 'package:muslim_leader/providers/app_providers.dart';
import 'package:muslim_leader/widgets/journal/doodle_icons.dart';

import 'helpers/test_helper.dart';

/// Rebuild-scope pins (flutter_performance: `select`, never the whole state
/// for one field). The dashboard's narrow readers — prayer card/timeline,
/// Friday week card, care card, salawat counter — used to watch the whole
/// [DailyEntry], so every checkbox anywhere rebuilt all of them. They now
/// watch named slices; these tests count slice emissions so a regression
/// (e.g. copyWith starting to copy the maps, or a slice widening) fails
/// loudly instead of silently costing frames. No fps is claimed: this is
/// notification geometry, not a device measurement.
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    HttpOverrides.global = TestHttpOverrides();
    SharedPreferences.setMockInitialValues({});
    await initializeDateFormatting();
    await openTestBoxes();
    Supabase.initialize(
        url: 'https://example.supabase.co', anonKey: 'fake-anon-key', debug: false);
  });

  tearDownAll(() async {
    await Hive.close();
  });

  test('daily-entry slices emit only when their own field changes', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    var prayer = 0, tasks = 0, salawat = 0;
    final subs = [
      container.listen(prayerStatusProvider, (_, __) => prayer++),
      container.listen(roleTasksProvider, (_, __) => tasks++),
      container.listen(salawatCountProvider, (_, __) => salawat++),
    ];
    for (final s in subs) {
      addTearDown(s.close);
    }

    final n = container.read(dailyEntryProvider.notifier);
    // Writes none of the three slices render: water, reflection, quran pages.
    n.updateWaterIntake(3);
    n.updateReflection('probe');
    n.updateQuranPages(2);
    container.read(prayerStatusProvider);
    container.read(roleTasksProvider);
    container.read(salawatCountProvider);
    expect((prayer, tasks, salawat), (0, 0, 0),
        reason: 'unrelated daily-entry writes must not rebuild slice readers');

    // Each rendered change emits exactly once, on its own slice only.
    n.updatePrayer('fajr', PrayerDetails(fard: true));
    container.read(prayerStatusProvider); // flush pending recompute
    expect((prayer, tasks, salawat), (1, 0, 0));
    n.updateRoleTask('probe-task', true);
    container.read(roleTasksProvider);
    expect((prayer, tasks, salawat), (1, 1, 0));
    n.updateSalawat(7);
    container.read(salawatCountProvider);
    expect((prayer, tasks, salawat), (1, 1, 1));
    expect(container.read(salawatCountProvider), 7);
    expect(container.read(prayerStatusProvider)['fajr']?.fard, isTrue);
    expect(container.read(roleTasksProvider)['probe-task'], isTrue);
  });

  testWidgets('a slice reader widget does not rebuild on unrelated writes',
      (tester) async {
    var builds = 0;
    await tester.pumpWidget(ProviderScope(
      child: MaterialApp(
        home: Consumer(builder: (context, ref, _) {
          builds++;
          return Text('${ref.watch(salawatCountProvider)}',
              textDirection: TextDirection.ltr);
        }),
      ),
    ));
    final container =
        ProviderScope.containerOf(tester.element(find.byType(Consumer)));
    final n = container.read(dailyEntryProvider.notifier);
    final before = builds;

    n.updateWaterIntake(5);
    n.updateReflection('unrelated');
    await tester.pump();
    expect(builds, before,
        reason: 'whole-entry watch rebuilt here before the slice');

    n.updateSalawat(3);
    await tester.pump();
    expect(builds, before + 1);
    expect(find.text('3'), findsOneWidget);
  });

  testWidgets('EmojiGlyph keeps its geometry after the file split',
      (tester) async {
    // Known glyph: square CustomPaint at the requested size, no text.
    await tester.pumpWidget(const MaterialApp(
      home: Center(child: EmojiGlyph('🎯', size: 30)),
    ));
    expect(EmojiGlyph.has('🎯'), isTrue);
    expect(tester.getSize(find.byType(EmojiGlyph)), const Size(30, 30));
    expect(find.byType(CustomPaint), findsWidgets);
    expect(find.text('🎯'), findsNothing);

    // Unknown emoji: falls back to text, exactly as before the split.
    await tester.pumpWidget(const MaterialApp(
      home: Center(child: EmojiGlyph('🛸', size: 30)),
    ));
    expect(EmojiGlyph.has('🛸'), isFalse);
    expect(find.text('🛸'), findsOneWidget);
  });
}
