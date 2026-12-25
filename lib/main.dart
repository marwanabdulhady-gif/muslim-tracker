import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'models/daily_entry.dart';
import 'models/user_role.dart';
import 'models/gamification_stats.dart';
import 'providers/app_providers.dart';
import 'l10n/app_localizations.dart';
import 'l10n/generated/app_localizations_gen.dart';
import 'theme/app_themes.dart';
import 'providers/seasonal_provider.dart';
import 'providers/theme_mode_provider.dart';
import 'providers/text_scale_provider.dart';
import 'package:muslim_leader/config/supabase_config.dart';
import 'package:muslim_leader/screens/auth_wrapper.dart';
import 'package:muslim_leader/services/notification_service.dart';
import 'package:muslim_leader/services/local_coach.dart';
import 'package:muslim_leader/widgets/money/money_widgets.dart';
import 'package:muslim_leader/widgets/settings/wellbeing_card.dart';
import 'package:muslim_leader/widgets/share/share_sheet.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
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
  await Hive.openBox<GamificationStats>('gamification_stats');
  
  // Bank messages the rules can't read go to the model on the phone, if there is one.
  if (localModelsSupported) extraSmsReader = (ref, msgs) => ref.read(localCoachProvider.notifier).readSms(msgs);

  runApp(const ProviderScope(child: MuslimLeaderApp()));

  // Local reminders are not needed to draw the first screen, so their
  // plugin + timezone setup happens after the first frame instead of
  // blocking it. Every NotificationService entry point already awaits
  // init() itself, so nothing can be scheduled before this finishes.
  WidgetsBinding.instance.addPostFrameCallback((_) {
    NotificationService.init();
  });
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
      title: 'Korrasti',
      debugShowCheckedModeBanner: false,
      // Grandmother test: honor the OS font size AND the in-app «أكبر» switch.
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: composeTextScaler(context, appScale)),
        // OS bold-text: Flutter reports it but never applies it to the
        // Material text theme, so apply it here, above the navigator.
        child: Theme(
          data: AppThemes.withBoldText(Theme.of(context),
              bold: MediaQuery.boldTextOf(context)),
          child: WellbeingSessionRecorder(child: ShareReceiverHost(child: AutoBankImportHost(child: child ?? const SizedBox.shrink()))),
        ),
      ),
      theme: AppThemes.getTheme(
        userRole,
        lang: lang,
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
      themeAnimationDuration: const Duration(milliseconds: 450),
      locale: locale,
      supportedLocales: const [
        Locale('en'),
        Locale('ar'),
      ],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        // Typed gen-l10n, wired beside the legacy map while call sites
        // migrate group by group (first: fatigue + saved-days note).
        // Both read the same ARB-parity strings; see
        // test/l10n_typed_migration_test.dart.
        AppLocalizationsGen.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: const AuthWrapper(),
    );
  }
}
