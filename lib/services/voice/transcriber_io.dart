import 'dart:async';
import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

import '../../logic/voice_audio.dart';

typedef _LoadNative = Pointer<Void> Function(Pointer<Utf8>, Int);
typedef _Load = Pointer<Void> Function(Pointer<Utf8>, int);
typedef _LoadLight = Pointer<Void> Function(Pointer<Utf8>);
typedef _FreeNative = Void Function(Pointer<Void>);
typedef _Free = void Function(Pointer<Void>);
typedef _HearNative = Pointer<Utf8> Function(Pointer<Void>, Pointer<Float>, Int, Int);
typedef _Hear = Pointer<Utf8> Function(Pointer<Void>, Pointer<Float>, int, int);
typedef _HearLightNative = Pointer<Utf8> Function(Pointer<Void>, Pointer<Float>, Int, Int, Int);
typedef _HearLight = Pointer<Utf8> Function(Pointer<Void>, Pointer<Float>, int, int, int);

DynamicLibrary _open(String name, String env) =>
    DynamicLibrary.open(Platform.isAndroid ? 'lib$name.so' : Platform.environment[env]!);

/// Whether the phone's processor and memory are enough for the accurate model.
final bool accurateSpeechSupported = () {
  try {
    final kb = RegExp(r'MemTotal:\s+(\d+)').firstMatch(File('/proc/meminfo').readAsStringSync());
    if (int.parse(kb![1]!) < 5000000) return false; // what a 6 GB phone says
    return _open('korrasti_hear', 'KORRASTI_HEAR_LIB').lookupFunction<Int Function(), int Function()>('hear_supported')() != 0;
  } catch (_) {
    return false; // a 32-bit phone doesn't have the library
  }
}();

/// Writes out a recording with a speech [model]: the [accurate] one runs on
/// CrispASR (android/hear), the light one on parakeet.cpp (android/app).
/// Runs beside the app, and frees the model after. Gives up between pieces
/// once past the [limit].
Future<String> transcribeWav(String model, String wav, Duration limit, {required bool accurate}) => Isolate.run(() {
      final clock = Stopwatch()..start();
      final samples = wavSamples(File(wav).readAsBytesSync());
      final engine = accurate ? _Accurate(model) : _Light(model);
      try {
        final words = <String>[];
        for (final part in splitAtPauses(samples)) {
          if (part.length < voiceRate ~/ 5) continue;
          if (clock.elapsed > limit) throw TimeoutException('transcribe', limit);
          final pcm = malloc<Float>(part.length);
          pcm.asTypedList(part.length).setAll(0, part);
          final Pointer<Utf8> out;
          try {
            out = engine.hear(pcm, part);
          } finally {
            malloc.free(pcm);
          }
          if (out == nullptr) throw StateError('speech model failed');
          words.add(out.toDartString().trim());
          engine.freeText(out.cast());
        }
        return words.where((w) => w.isNotEmpty).join(' ');
      } finally {
        engine.free();
      }
    });

abstract class _Engine {
  final Pointer<Void> ctx;
  _Engine(this.ctx) {
    if (ctx == nullptr) throw StateError('speech model did not load');
  }

  static Pointer<Void> load(String model, Pointer<Void> Function(Pointer<Utf8>) with_) {
    final path = model.toNativeUtf8();
    try {
      return with_(path);
    } finally {
      malloc.free(path);
    }
  }

  Pointer<Utf8> hear(Pointer<Float> pcm, Float32List part);
  void freeText(Pointer<Void> text);
  void free();
}

class _Accurate extends _Engine {
  static final _lib = _open('korrasti_hear', 'KORRASTI_HEAR_LIB');

  // Half the cores: the small ones would only hold the big ones up.
  _Accurate(String model)
      : super(_Engine.load(
            model, (path) => _lib.lookupFunction<_LoadNative, _Load>('hear_load')(path, (Platform.numberOfProcessors ~/ 2).clamp(2, 4))));

  @override
  Pointer<Utf8> hear(Pointer<Float> pcm, Float32List part) {
    // Nobody says more than this, and it can't go on for ever.
    final most = 24 + part.length * 12 ~/ voiceRate;
    return _lib.lookupFunction<_HearNative, _Hear>('hear_pcm')(ctx, pcm, part.length, most);
  }

  @override
  void freeText(Pointer<Void> text) => _lib.lookupFunction<_FreeNative, _Free>('hear_free_string')(text);
  @override
  void free() => _lib.lookupFunction<_FreeNative, _Free>('hear_free')(ctx);
}

class _Light extends _Engine {
  static final _lib = _open('korrasti_speech', 'KORRASTI_SPEECH_LIB');

  _Light(String model) : super(_Engine.load(model, _lib.lookupFunction<_LoadLight, _LoadLight>('parakeet_capi_load')));

  @override
  Pointer<Utf8> hear(Pointer<Float> pcm, Float32List part) =>
      _lib.lookupFunction<_HearLightNative, _HearLight>('parakeet_capi_transcribe_pcm')(ctx, pcm, part.length, voiceRate, 0);
  @override
  void freeText(Pointer<Void> text) => _lib.lookupFunction<_FreeNative, _Free>('parakeet_capi_free_string')(text);
  @override
  void free() => _lib.lookupFunction<_FreeNative, _Free>('parakeet_capi_free')(ctx);
}
