import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'models/daily_entry.dart';
import 'widgets/settings/licences_card.dart';
import 'models/user_role.dart';
import 'models/gamification_stats.dart';
import 'providers/app_providers.dart';
import 'l10n/app_localizations.dart';
import 'theme/app_themes.dart';
import 'providers/seasonal_provider.dart';
import 'providers/theme_mode_provider.dart';
import 'providers/text_scale_provider.dart';
import 'package:muslim_leader/config/supabase_config.dart';
import 'package:muslim_leader/screens/auth_wrapper.dart';
import 'package:muslim_leader/services/adhan.dart';
import 'package:muslim_leader/services/notification_service.dart';
import 'package:muslim_leader/services/paper_sounds.dart';
import 'package:muslim_leader/services/local_coach.dart';
import 'package:muslim_leader/widgets/money/money_widgets.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  registerAppLicences();
  
  await Supabase.initialize(
    url: SupabaseConfig.url,
    anonKey: SupabaseConfig.anonKey,
  );
  
  await Hive.initFlutter();
  Hive.registerAdapter(DailyEntryAdapter());
  Hive.registerAdapter(PrayerDetailsAdapter());
  Hive.registerAdapter(UserRoleAdapter());
  Hive.registerAdapter(GamificationStatsAdapter());
  
  await Hive.openBox<DailyEntry>('daily_entries');
  await Hive.openBox('settings');
  await Hive.openBox('user_docs');
  await Hive.openBox('journal');
  await Hive.openBox<GamificationStats>('gamification_stats');
  
  // Local reminders (no-op on web / desktop)
  await NotificationService.init();
  await Adhan.init();

  // Bank messages the rules can't read go to the model on the phone, if there is one.
  if (localModelsSupported) extraSmsReader = (ref, msgs) => ref.read(localCoachProvider.notifier).readSms(msgs);

  runApp(const ProviderScope(child: MuslimLeaderApp()));
}

class MuslimLeaderApp extends ConsumerWidget {
  const MuslimLeaderApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locale = ref.watch(localeProvider);
    final userRole = ref.watch(userRoleProvider);
    final themeMode = ref.watch(themeModeProvider);
    final seasonal = ref.watch(seasonalProvider);
    final appScale = ref.watch(textScaleProvider);
    final lang = locale.languageCode;

    return MaterialApp(
      title: 'Wanas',
      debugShowCheckedModeBanner: false,
      theme: AppThemes.getTheme(
        userRole,
        lang: lang,
        light: ref.watch(paperTintProvider),
        season: seasonal.event,
        phase: seasonal.phase,
      ),
      darkTheme: AppThemes.getTheme(
        userRole,
        brightness: Brightness.dark,
        lang: lang,
        season: seasonal.event,
        phase: seasonal.phase,
      ),
      themeMode: themeMode,
      themeAnimationDuration: const Duration(milliseconds: 900),
      navigatorObservers: [paperRoutes],
      // Honours the phone's text size and the app's own switch.
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: composeTextScaler(context, appScale)),
        child: WritingSounds(child: child!),
      ),
      locale: locale,
      supportedLocales: const [
        Locale('en'),
        Locale('ar'),
      ],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: const AuthWrapper(),
    );
  }
}
