# Flutter / llamadart release rules.
# Keep platform-channel entry points R8 cannot see through reflection.

# Flutter embedding
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }

# flutter_local_notifications (desugared java.time + plugin channels)
-keep class com.dexterous.flutterlocalnotifications.** { *; }

# home_widget
-keep class es.antonborri.home_widget.** { *; }

# llama.cpp JNI bridge (llamadart)
-keep class com.llamadart.** { *; }
-keepclasseswithmembernames class * {
    native <methods>;
}

# Supabase / gotrue native bits if present
-keep class io.supabase.** { *; }

# Don't warn about optional Play services / missing classes in release
-dontwarn io.flutter.embedding.**
-dontwarn com.google.android.play.**
