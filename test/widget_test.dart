// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:muslim_leader/main.dart';

import 'package:hive_flutter/hive_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:muslim_leader/models/daily_entry.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/models/gamification_stats.dart';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'helpers/test_helper.dart'; // Import helper

void main() {
  setUpAll(() async {
    // Mock HTTP interactions
    HttpOverrides.global = TestHttpOverrides();

    // Mock PathProvider
    TestWidgetsFlutterBinding.ensureInitialized();
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall methodCall) async {
      return '.';
    });
    
    // Mock SharedPreferences
    SharedPreferences.setMockInitialValues({});
    
    // Config Google Fonts to ALLOW fetching (it will use our mock HTTP)
    GoogleFonts.config.allowRuntimeFetching = true;
    
    // Init Intl
    await initializeDateFormatting();

    // Hive Init
    await Hive.initFlutter();
    if (!Hive.isAdapterRegistered(0)) Hive.registerAdapter(DailyEntryAdapter()); // Check ID
    if (!Hive.isAdapterRegistered(1)) Hive.registerAdapter(UserRoleAdapter());
    if (!Hive.isAdapterRegistered(3)) Hive.registerAdapter(GamificationStatsAdapter());
    if (!Hive.isAdapterRegistered(4)) Hive.registerAdapter(PrayerDetailsAdapter());
    
    // Open Boxes
    await Hive.openBox<DailyEntry>('daily_entries');
    await Hive.openBox('settings');
    await Hive.openBox('user_docs');
    await Hive.openBox<GamificationStats>('gamification_stats');

    // Supabase Fake Init
    Supabase.initialize(
      url: 'https://example.supabase.co',
      anonKey: 'fake-anon-key',
      debug: false,
    );
  });

  testWidgets('App launches without crashing', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(const ProviderScope(child: MuslimLeaderApp()));
    
    // Verify app renders
    expect(find.byType(MaterialApp), findsOneWidget);
  });
}
