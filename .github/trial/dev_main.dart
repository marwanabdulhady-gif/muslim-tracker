import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'config/supabase_config.dart';
import 'l10n/app_localizations.dart';
import 'models/daily_entry.dart';
import 'models/gamification_stats.dart';
import 'models/user_role.dart';
import 'providers/app_providers.dart';
import 'theme/app_themes.dart';
import 'widgets/companion/floating_pictures.dart';
import 'widgets/companion/floating_settings.dart';
import 'widgets/companion/floating_questions.dart';
import 'providers/companion_provider.dart';
import 'services/floating_coach.dart';
import 'logic/together.dart';
import 'screens/together_screen.dart';
final nav = GlobalKey<NavigatorState>();

const _her = bool.fromEnvironment('HER');

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(url: SupabaseConfig.url, anonKey: SupabaseConfig.anonKey);
  await Hive.initFlutter();
  Hive.registerAdapter(DailyEntryAdapter());
  Hive.registerAdapter(PrayerDetailsAdapter());
  Hive.registerAdapter(UserRoleAdapter());
  Hive.registerAdapter(GamificationStatsAdapter());
  await Hive.openBox<DailyEntry>('daily_entries');
  await Hive.openBox('settings');
  await Hive.box('settings').putAll({'locale': 'ar', 'remindPrayers': true, 'companionName': _her ? 'سارة' : 'مروان', 'userRole': (_her ? UserRole.adultFemale : UserRole.adultMale).index});
  await Hive.openBox('user_docs');
  await Hive.openBox<GamificationStats>('gamification_stats');
  await initializeDateFormatting();
  runApp(const ProviderScope(child: _App()));
}

class _App extends ConsumerStatefulWidget {
  const _App();
  @override
  ConsumerState<_App> createState() => _AppState();
}

class _AppState extends ConsumerState<_App> {
  late final AppLifecycleListener life;
  Future<void> _sync() async {
    if (Hive.box('settings').get('seeded') != true) {
      final n = ref.read(dailyEntryProvider.notifier);
      n.updatePrayer('fajr', PrayerDetails(fard: true, onTime: true));
      n.updateAzkar('morning', true);
      n.updateWaterIntake(2);
      await Hive.box('settings').put('seeded', true);
    }
    await ref.read(prayerRestProvider.notifier).look();
    await writeFloatingAnswers(ref);
    await updateFloatingAsks(ref);
    await updateFloatingCoach(ref);
    final opens = await FloatingCoach.opens();
    debugPrint('SYNCED $opens');
    if (opens != null && opens.startsWith('together_') && mounted) TogetherScreen.open(nav.currentContext!, ref, Deed.values.byName(opens.substring(9)));
  }

  @override
  void initState() {
    super.initState();
    life = AppLifecycleListener(onResume: _sync);
    FloatingCoach.listen(_sync);
    _sync();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(floatingTurnedProvider, (_, __) => _sync());
    final d = ref.watch(dailyEntryProvider);
    return MaterialApp(navigatorKey: nav,
      theme: AppThemes.getTheme(_her ? UserRole.adultFemale : UserRole.adultMale, lang: 'ar'),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: const [AppLocalizations.delegate, GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate, GlobalCupertinoLocalizations.delegate],
      home: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              const FloatingCoachRow(),
              const SizedBox(height: 30),
              Text('LOG water:${d.waterIntake} ${[for (final e in d.prayerStatus.entries) if (e.value.fard) '${e.key}:${e.value.onTime}'].join(' ')} ${d.azkar} quran:${d.quranRead} rest:${ref.watch(prayerRestProvider)?.covers(DateTime.now())}', textDirection: TextDirection.ltr),
            ]),
          ),
        ),
      ),
    );
  }
}
