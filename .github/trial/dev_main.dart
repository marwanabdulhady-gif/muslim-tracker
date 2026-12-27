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
import 'services/floating_coach.dart';
import 'services/notification_service.dart';
import 'services/adhan.dart';
import 'screens/home_shell.dart';
import 'logic/floating_move.dart';
import 'logic/sport_day.dart';
import 'logic/companion.dart' show Say;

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
  await Hive.box('settings').putAll({'locale': 'ar', 'remindPrayers': true, 'onboarded': true, 'newsSeen': 9999, 'habitsSeenMoney': true, 'habitsSeenCare': true, 'companionName': _her ? 'سارة' : 'مروان', 'userRole': (_her ? UserRole.adultFemale : UserRole.adultMale).index});
  await Hive.openBox('user_docs');
  await Hive.openBox('journal');
  await Hive.openBox<GamificationStats>('gamification_stats');
  await initializeDateFormatting();
  await NotificationService.init();
  await Adhan.init();
  final n = DateTime.now();
  runApp(ProviderScope(overrides: [
    floatingMoveProvider.overrideWithValue(FloatingMove(from: DateTime(n.year, n.month, n.day, 10), until: DateTime(n.year, n.month, n.day, 10, 40), minutes: 10,
        line: const Say('تمرين النهارده 10 دقايق. نبدأ؟', 'Ten minutes today. Shall we start?'))),
  ], child: const _App()));
}

class _App extends ConsumerStatefulWidget {
  const _App();
  @override
  ConsumerState<_App> createState() => _AppState();
}

class _AppState extends ConsumerState<_App> {
  bool ready = false;
  Future<void> _start() async {
    if (Hive.box('settings').get('seeded') != true) {
      final n = ref.read(dailyEntryProvider.notifier);
      n.updatePrayer('fajr', PrayerDetails(fard: true, onTime: true));
      n.updateAzkar('morning', true);
      n.updateWaterIntake(2);
      await Hive.box('settings').put('seeded', true);
    }
    await FloatingCoach.turnOn();
    setState(() => ready = true);
  }

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppThemes.getTheme(_her ? UserRole.adultFemale : UserRole.adultMale, lang: 'ar'),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: const [AppLocalizations.delegate, GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate, GlobalCupertinoLocalizations.delegate],
      home: ready ? const HomeShell() : const Scaffold());
}
