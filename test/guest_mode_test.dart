import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/models/daily_entry.dart';
import 'package:muslim_leader/models/gamification_stats.dart';
import 'package:muslim_leader/providers/guest_mode_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'helpers/test_helper.dart';

/// The first thirty seconds of this app.
///
/// Until this existed, opening Korrasti for the first time put an email field
/// and a password field in front of you before you had been told a single
/// thing about what the app does. For a private, offline-first habit tracker
/// whose stated standard is that somebody with almost no experience of
/// technology can use it, that was the product failing on its own front door.
///
/// These tests hold the door open.
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    HttpOverrides.global = TestHttpOverrides();
    SharedPreferences.setMockInitialValues({});
    await initializeDateFormatting();
    await openTestBoxes();
    Supabase.initialize(url: 'https://example.supabase.co', anonKey: 'fake-anon-key', debug: false);
  });

  setUp(() async {
    await Hive.box('settings').clear();
  });

  tearDownAll(() async {
    await Hive.close();
  });

  group('carrying on without an account', () {
    test('is off until somebody chooses it', () {
      // A first launch must not silently decide for her either way.
      expect(GuestModeNotifier().state, isFalse);
    });

    test('is remembered once chosen', () async {
      final n = GuestModeNotifier();
      n.continueAsGuest();
      expect(n.state, isTrue);
      expect(Hive.box('settings').get('guestMode'), isTrue,
          reason: 'she must not be asked again every time she opens the app');

      // And a fresh notifier, as after a restart, reads it back.
      expect(GuestModeNotifier().state, isTrue);
    });

    test('is spent the moment a real account is signed into', () {
      final n = GuestModeNotifier();
      n.continueAsGuest();
      n.clear();
      expect(n.state, isFalse);
      expect(Hive.box('settings').get('guestMode'), isFalse,
          reason: 'signing out later must offer the way back in, not silently become a guest');
    });

    test('clearing when already clear writes nothing and does not throw', () {
      final n = GuestModeNotifier();
      expect(() => n.clear(), returnsNormally);
      expect(n.state, isFalse);
    });
  });

  group('the rule about what to show first', () {
    test('no session and no choice yet -> the screen that offers both', () {
      expect(isGuestRun(hasSession: false, guestChosen: false), isFalse);
    });

    test('no session but she chose to carry on -> her pages', () {
      expect(isGuestRun(hasSession: false, guestChosen: true), isTrue);
    });

    test('a real session is never a guest run, whatever the flag says', () {
      expect(isGuestRun(hasSession: true, guestChosen: true), isFalse);
      expect(isGuestRun(hasSession: true, guestChosen: false), isFalse);
    });
  });

  group('the words on that screen exist in both languages', () {
    test('every string the no-account path needs is translated', () {
      final en = AppLocalizations(const Locale('en'));
      final ar = AppLocalizations(const Locale('ar'));
      const keys = [
        'guestStart',
        'guestStartWhy',
        'guestStartNote',
        'guestYouAre',
        'guestMakeAccount',
        'guestSignIn',
        'firstRunWelcome',
      ];
      for (final k in keys) {
        expect(en.get(k), isNot(k), reason: 'no English for "$k" — the screen would show the raw key');
        expect(ar.get(k), isNot(k), reason: 'no Arabic for "$k"');
        expect(en.get(k).trim(), isNotEmpty);
        expect(ar.get(k).trim(), isNotEmpty);
      }
    });

    test('the promise about privacy is actually made, in both languages', () {
      // This is the sentence that replaces the password field. If it is empty
      // or untranslated, the screen is asking for trust it has not earned.
      final ar = AppLocalizations(const Locale('ar')).get('guestStartWhy');
      expect(ar, contains('موبايلك'));
      expect(ar, contains('من غير'));
      final en = AppLocalizations(const Locale('en')).get('guestStartWhy');
      expect(en.toLowerCase(), contains('this phone'));
      expect(en.toLowerCase(), contains('no email'));
    });

    test('she is addressed in the feminine in Arabic, like the rest of the app', () {
      // The app addresses women in the feminine everywhere else. A first
      // screen that suddenly talked to her like a man would undo all of it.
      final ar = AppLocalizations(const Locale('ar')).get('guestStart');
      expect(ar, 'ابدئي من غير حساب');
    });
  });

  test('the provider builds and reads without any widget tree', () {
    final c = ProviderContainer();
    expect(c.read(guestModeProvider), isFalse);
    c.dispose();
  });

  test('a real box type is still open for the rest of the app', () {
    // The guest path must not be the thing that quietly stops the typed boxes
    // being opened — several other providers read them on the first frame.
    expect(Hive.isBoxOpen('daily_entries'), isTrue);
    expect(Hive.isBoxOpen('gamification_stats'), isTrue);
    expect(Hive.box<DailyEntry>('daily_entries').isEmpty, isTrue);
    expect(Hive.box<GamificationStats>('gamification_stats').isEmpty, isTrue);
  });
}
