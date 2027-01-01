import 'dart:async';
import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';

import 'package:ffi/ffi.dart';

import '../../logic/voice_audio.dart';

typedef _Load = Pointer<Void> Function(Pointer<Utf8>);
typedef _FreeNative = Void Function(Pointer<Void>);
typedef _Free = void Function(Pointer<Void>);
typedef _HearNative = Pointer<Utf8> Function(Pointer<Void>, Pointer<Float>, Int, Int, Int);
typedef _Hear = Pointer<Utf8> Function(Pointer<Void>, Pointer<Float>, int, int, int);
typedef _Error = Pointer<Utf8> Function(Pointer<Void>);

/// Writes out a recording with the speech [model] (parakeet.cpp, built by
/// android/app/src/main/cpp). Runs beside the app, and frees the model after.
/// Gives up between pieces once past the [limit].
Future<String> transcribeWav(String model, String wav, Duration limit) => Isolate.run(() {
      final clock = Stopwatch()..start();
      final lib = DynamicLibrary.open(Platform.isAndroid ? 'libkorrasti_speech.so' : Platform.environment['KORRASTI_SPEECH_LIB']!);
      final free = lib.lookupFunction<_FreeNative, _Free>('parakeet_capi_free');
      final freeString = lib.lookupFunction<_FreeNative, _Free>('parakeet_capi_free_string');
      final hear = lib.lookupFunction<_HearNative, _Hear>('parakeet_capi_transcribe_pcm');
      final lastError = lib.lookupFunction<_Error, _Error>('parakeet_capi_last_error');

      final samples = wavSamples(File(wav).readAsBytesSync());
      final path = model.toNativeUtf8();
      final ctx = lib.lookupFunction<_Load, _Load>('parakeet_capi_load')(path);
      malloc.free(path);
      if (ctx == nullptr) throw StateError('speech model did not load');
      try {
        final words = <String>[];
        for (final part in splitAtPauses(samples)) {
          if (part.length < voiceRate ~/ 5) continue;
          if (clock.elapsed > limit) throw TimeoutException('transcribe', limit);
          final pcm = malloc<Float>(part.length);
          pcm.asTypedList(part.length).setAll(0, part);
          final out = hear(ctx, pcm, part.length, voiceRate, 0);
          malloc.free(pcm);
          if (out == nullptr) throw StateError(lastError(ctx).toDartString());
          words.add(out.toDartString().trim());
          freeString(out.cast());
        }
        return words.where((w) => w.isNotEmpty).join(' ');
      } finally {
        free(ctx);
      }
    });
