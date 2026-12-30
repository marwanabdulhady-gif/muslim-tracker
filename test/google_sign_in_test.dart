import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/services/auth_service.dart';

void main() {
  test('Google sign-in has an Arabic and English entry point', () {
    expect(AppLocalizations(const Locale('ar')).get('signInWithGoogle'), 'ادخل بجوجل');
    expect(AppLocalizations(const Locale('en')).get('signInWithGoogle'), 'Continue with Google');
  });

  test('Android receives the same Google OAuth redirect the service requests', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();

    final callback = Uri.parse(googleSignInRedirectUrl);
    expect(callback.scheme, 'com.marwanabdulhady.korrasti');
    expect(callback.host, 'login-callback');
    expect(manifest, contains('android:scheme="${callback.scheme}"'));
    expect(manifest, contains('android:host="${callback.host}"'));
    expect(manifest, contains('android.intent.action.VIEW'));
    expect(manifest, contains('android.intent.category.BROWSABLE'));
  });
}
