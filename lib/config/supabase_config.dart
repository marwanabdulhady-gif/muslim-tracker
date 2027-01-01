/// Supabase project "muslim-leader" (ap-south-1).
///
/// The anon key is public by design: data is protected by Row Level Security,
/// so each signed-in user can only read and write their own rows.
class SupabaseConfig {
  static const String url = 'https://bakhswdvsuxbuivhtkmh.supabase.co';

  /// Deep link Google sign-in returns to on Android/iOS.
  ///
  /// Must stay in sync in three places: here, the intent-filter in
  /// `android/app/src/main/AndroidManifest.xml` (and the URL types in
  /// `ios/Runner/Info.plist`), and the redirect-URL allow list in the
  /// Supabase dashboard (Authentication → URL Configuration).
  static const String authRedirectUrl = 'com.marwanabdulhady.korrasti://login-callback/';
  static const String anonKey =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImJha2hzd2R2c3V4YnVpdmh0a21oIiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTU4MDg0NzMsImV4cCI6MjExMTM4NDQ3M30.-zM6nzzEwcmxGFDruK-2VF1HJaMGnQ5tpYN1lcGbOew';
}
