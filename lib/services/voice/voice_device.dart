import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// How starting to record, or to read aloud, went.
enum VoiceStart { ok, denied, failed, noVoice }

/// The microphone, the speaker and reading aloud (see Voice.kt).
class VoiceDevice {
  static const _ch = MethodChannel('korrasti/voice');

  static bool get supported => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Loudness in dBFS, ten times a second while recording.
  void Function(double level)? onLevel;

  /// Recording stopped by itself, for example because the phone is full.
  VoidCallback? onRecordEnded;
  VoidCallback? onPlayDone;

  /// Another app or a call took over the sound.
  VoidCallback? onInterrupted;
  VoidCallback? onSpoken;

  VoiceDevice() {
    if (supported) _ch.setMethodCallHandler(_event);
  }

  Future<void> _event(MethodCall call) async {
    switch (call.method) {
      case 'level':
        onLevel?.call((call.arguments as num).toDouble());
      case 'recordEnded':
        onRecordEnded?.call();
      case 'playDone':
        onPlayDone?.call();
      case 'interrupted':
        onInterrupted?.call();
      case 'spoken':
        onSpoken?.call();
    }
  }

  Future<T?> _call<T>(String method, [Object? args]) async {
    try {
      return await _ch.invokeMethod<T>(method, args);
    } catch (e) {
      debugPrint('voice $method: $e');
      return null;
    }
  }

  VoiceStart _start(String? s) => VoiceStart.values.asNameMap()[s] ?? VoiceStart.failed;

  /// Asks for the microphone the first time, then records into [path].
  Future<VoiceStart> record(String path) async => _start(await _call('start', path));
  Future<void> stopRecording() => _call('stop');
  Future<bool> play(String path, Duration from) async => await _call<bool>('play', {'path': path, 'from': from.inMilliseconds}) ?? false;
  Future<void> stopPlaying() => _call('stopPlaying');

  /// Reads [text] aloud: in the coach's own Egyptian voices if [woman] says
  /// which, to a man or [toWoman]; otherwise in the phone's voice.
  /// [model] is the downloaded voice file; without it the phone's voice speaks.
  Future<VoiceStart> speak(String text, String lang, {bool? woman, bool toWoman = false, String? model}) async =>
      _start(await _call('speak', {'text': text, 'lang': lang, 'woman': woman, 'toWoman': toWoman, 'model': model}));

  /// Whether this phone can run the coach's own voices (not old 32-bit ones).
  Future<bool> canSpeakOwn() async => await _call<bool>('canSpeakOwn') ?? false;

  /// Whether the phone is on Wi-Fi, or another network that isn't counted.
  Future<bool> unmetered() async => await _call<bool>('unmetered') ?? false;
  Future<void> stopSpeaking() => _call('stopSpeaking');

  /// Keeps the screen on while [why] is going on.
  Future<void> awake(String why, bool on) => _call('awake', {'why': why, 'on': on});
  Future<void> openSettings() => _call('openSettings');
  Future<void> getVoices() => _call('getVoices');
}

final voiceDeviceProvider = Provider<VoiceDevice>((ref) => VoiceDevice());
