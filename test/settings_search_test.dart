import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/logic/settings_search.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/settings/settings_search.dart';

void main() {
  group('normalisation forgives Arabic spelling', () {
    test('hamza, ta marbuta, diacritics, tatweel', () {
      expect(matchesSettingsQuery('طريقه الحساب', ['طريقة الحساب']), isTrue);
      expect(matchesSettingsQuery('إعدادات', ['اعدادات']), isTrue);
      expect(matchesSettingsQuery('العَصر', ['العصر بيبدأ إمتى عندك؟']), isTrue);
      expect(matchesSettingsQuery('حســاب', ['طريقة الحساب']), isTrue);
      expect(matchesSettingsQuery('زكاه', ['زكاة المال']), isTrue);
    });
    test('english case-insensitive, multi-word AND', () {
      expect(matchesSettingsQuery('CALC method', ['Calculation method', 'angles']), isTrue);
      expect(matchesSettingsQuery('calc zakat', ['Calculation method']), isFalse);
      expect(matchesSettingsQuery('', ['anything']), isTrue);
      expect(matchesSettingsQuery('  ', ['anything']), isTrue);
    });
  });

  testWidgets('search field: hint, clear button appears and clears', (tester) async {
    final controller = TextEditingController();
    var query = '';
    await tester.pumpWidget(MaterialApp(
      theme: AppThemes.getTheme(UserRole.adultFemale, lang: 'ar'),
      locale: const Locale('ar'),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('en'), Locale('ar')],
      home: Scaffold(body: StatefulBuilder(builder: (context, setState) {
        return SettingsSearchField(
          controller: controller,
          onChanged: (q) => setState(() => query = q),
        );
      })),
    ));
    await tester.pump();
    expect(find.byType(IconButton), findsNothing);
    await tester.enterText(find.byType(TextField), 'حساب');
    await tester.pump();
    expect(query, 'حساب');
    expect(find.byType(IconButton), findsOneWidget);
    await tester.tap(find.byType(IconButton));
    await tester.pump();
    expect(query, '');
    expect(controller.text, isEmpty);
  });

  testWidgets('empty state is gentle and offers clear', (tester) async {
    var cleared = false;
    await tester.pumpWidget(MaterialApp(
      theme: AppThemes.getTheme(UserRole.adultFemale, lang: 'en'),
      locale: const Locale('en'),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('en'), Locale('ar')],
      home: Scaffold(body: SettingsSearchEmpty(onClear: () => cleared = true)),
    ));
    await tester.pump();
    expect(find.textContaining('Nothing here matches'), findsOneWidget);
    await tester.tap(find.text('Clear search'));
    expect(cleared, isTrue);
  });
}
