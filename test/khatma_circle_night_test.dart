import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muslim_leader/data/family/family.dart';
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/family/khatma_circle.dart';
import 'helpers/test_helper.dart';

/// The names round the khatma are on cream paper labels, by day and by night,
/// so their ink has to stand out from cream in both.
void main() {
  setUpAll(openTestBoxes);

  const state = FamilyState(
    family: FamilyGroup(id: 'f', name: 'f', code: 'c', createdBy: 'a'),
    myId: 'a',
    members: [FamilyMember(userId: 'a', name: 'أحمد', avatar: '🧔'), FamilyMember(userId: 'b', name: 'منى', avatar: '🧕')],
    khatma: SharedKhatma(parts: {3: KhatmaPart(juz: 3, taker: 'b')}),
  );

  double contrast(Color a, Color b) {
    final x = a.computeLuminance(), y = b.computeLuminance();
    return ((x > y ? x : y) + 0.05) / ((x > y ? y : x) + 0.05);
  }

  for (final night in [false, true]) {
    testWidgets('names round the khatma can be read by ${night ? 'night' : 'day'}', (tester) async {
      await tester.pumpWidget(ProviderScope(child: MaterialApp(
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: const [AppLocalizations.delegate, GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate, GlobalCupertinoLocalizations.delegate],
        theme: AppThemes.getTheme(UserRole.adultMale, brightness: night ? Brightness.dark : Brightness.light, lang: 'ar'),
        home: const Scaffold(body: KhatmaCircle(state: state)),
      )));
      await tester.pump(const Duration(milliseconds: 300));
      final name = tester.widget<Text>(find.text('منى')), none = tester.widget<Text>(find.textContaining(RegExp('3|٣')).first);
      for (final t in [name, none]) {
        expect(contrast(t.style!.color!, const Color(0xFFFFFBF2)), greaterThan(4.5), reason: t.data);
      }
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });
  }
}
