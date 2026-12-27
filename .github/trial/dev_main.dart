import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:path_provider/path_provider.dart';

import 'l10n/app_localizations.dart';
import 'logic/adhan_plan.dart';
import 'models/user_role.dart';
import 'providers/adhan_provider.dart';
import 'services/adhan.dart';
import 'services/notification_service.dart';
import 'theme/app_themes.dart';
import 'widgets/settings/adhan_settings.dart';

/// Twenty seconds of a soft tone, in place of an adhan.
Uint8List tone() {
  const rate = 8000, n = rate * 20;
  final b = ByteData(44 + n * 2);
  void s(int at, String t) => t.codeUnits.indexed.forEach((e) => b.setUint8(at + e.$1, e.$2));
  s(0, 'RIFF'); b.setUint32(4, 36 + n * 2, Endian.little); s(8, 'WAVEfmt ');
  b.setUint32(16, 16, Endian.little); b.setUint16(20, 1, Endian.little); b.setUint16(22, 1, Endian.little);
  b.setUint32(24, rate, Endian.little); b.setUint32(28, rate * 2, Endian.little); b.setUint16(32, 2, Endian.little); b.setUint16(34, 16, Endian.little);
  s(36, 'data'); b.setUint32(40, n * 2, Endian.little);
  for (var i = 0; i < n; i++) {
    b.setInt16(44 + i * 2, (6000 * sin(i * 2 * pi * 330 / rate)).round(), Endian.little);
  }
  return b.buffer.asUint8List();
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting();
  await Hive.initFlutter();
  await Hive.openBox('settings');
  await NotificationService.init();
  await Adhan.init();
  final own = File('${(await getApplicationSupportDirectory()).path}/adhan_own');
  if (!own.existsSync()) {
    own.writeAsBytesSync(tone());
    const prefs = AdhanPrefs(on: true, file: 'رفعت.mp3');
    AdhanPrefsNotifier().set(prefs);
    final now = DateTime.now();
    await Adhan.plan(prefs: prefs, lang: 'ar', calls: [
      for (final (k, s) in [('fajr', 90), ('dhuhr', 150), ('asr', 210), ('maghrib', 270), ('isha', 360), ('fajr', 440), ('dhuhr', 520)]) (prayer: k, at: now.add(Duration(seconds: s))),
    ]);
    debugPrint('TRIAL planned ${now.millisecondsSinceEpoch}');
  }
  Adhan.sounding.addListener(() => debugPrint('TRIAL sounding ${Adhan.sounding.value}'));
  NotificationService.opened.addListener(() => debugPrint('TRIAL opened ${NotificationService.opened.value}'));
  debugPrint('TRIAL opened ${NotificationService.opened.value}, sounding ${Adhan.sounding.value}, onTime ${await Adhan.canBeOnTime()}');
  runApp(ProviderScope(
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppThemes.getTheme(UserRole.adultMale, lang: 'ar'),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [AppLocalizations.delegate, GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate, GlobalCupertinoLocalizations.delegate],
      home: const Scaffold(body: SafeArea(child: SingleChildScrollView(padding: EdgeInsets.all(16), child: AdhanSettings()))),
    ),
  ));
}
// run 3
