import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:llamadart/llamadart.dart';

import '../../logic/heard_words.dart';
import '../local_model/platform.dart';
import 'transcriber_stub.dart' if (dart.library.io) 'transcriber_io.dart';
import 'voice_device.dart';

/// Arabic speech to text: Lemura Arabic ASR Lite (Lemura AI Labs, CC BY 4.0),
/// trained on Egyptian, Gulf, Levantine, Maghrebi and standard Arabic.
const speechModelUri = 'hf://yosef0H4/lemura-arabic-asr-lite-GGUF/lemura-arabic-asr-lite-q8_0.gguf';
const speechModelSha256 = 'b0aa3f0f316551a45bbd76d1ac7674102a3b221d5fd8c4cd6cac1c2bc4ccce86';
const speechModelMb = 160;

bool get speechSupported => VoiceDevice.supported && localModelsSupported;

enum SpeechStage { checking, absent, downloading, ready, error }

class SpeechState {
  final SpeechStage stage;
  final double? fraction; // download progress, null = unknown
  const SpeechState(this.stage, [this.fraction]);
}

/// The model that turns speech into text: downloaded once, then offline.
class SpeechNotifier extends StateNotifier<SpeechState> {
  SpeechNotifier(this._device) : super(const SpeechState(SpeechStage.checking)) {
    _checked = check();
  }

  final VoiceDevice _device;
  late final Future<void> _checked;
  ModelDownloadCancelToken? _cancel;
  DefaultModelDownloadManager? _manager;

  Future<ModelDownloadManager> _files() async =>
      _manager ??= DefaultModelDownloadManager(defaultCacheDirectory: await localModelsFolder());

  Future<String?> _path() async {
    try {
      final e = await (await _files())
          .ensureModel(ModelSource.parse(speechModelUri), options: ModelLoadOptions(cachePolicy: ModelCachePolicy.cacheOnly));
      return e.filePath;
    } catch (_) {
      return null;
    }
  }

  @protected
  Future<void> check() async {
    final there = speechSupported && await _path() != null;
    if (mounted && state.stage == SpeechStage.checking) state = SpeechState(there ? SpeechStage.ready : SpeechStage.absent);
  }

  Future<bool> get ready async {
    await _checked;
    return mounted && state.stage == SpeechStage.ready;
  }

  Future<void> download() async {
    if (state.stage == SpeechStage.downloading) return;
    final cancel = _cancel = ModelDownloadCancelToken();
    state = const SpeechState(SpeechStage.downloading, 0);
    unawaited(_device.awake('speech', true));
    var shown = 0;
    try {
      await (await _files()).ensureModel(
        ModelSource.parse(speechModelUri),
        options: ModelLoadOptions(cancelToken: cancel, sha256: speechModelSha256),
        onProgress: (p) {
          final percent = ((p.fraction ?? 0) * 100).floor();
          if (!mounted || _cancel != cancel || percent == shown) return;
          shown = percent;
          state = SpeechState(SpeechStage.downloading, p.fraction);
        },
      );
      if (mounted && _cancel == cancel) state = const SpeechState(SpeechStage.ready);
    } catch (e) {
      debugPrint('speech model: $e');
      if (mounted && _cancel == cancel) state = const SpeechState(SpeechStage.error);
    } finally {
      if (_cancel == cancel) _cancel = null;
      if (_cancel == null) unawaited(_device.awake('speech', false));
    }
  }

  void cancelDownload() {
    final cancel = _cancel;
    if (cancel == null) return;
    _cancel = null;
    cancel.cancel();
    if (mounted) state = const SpeechState(SpeechStage.absent);
  }

  Future<void> remove() async {
    try {
      await (await _files()).remove(ModelSource.parse(speechModelUri).cacheKey);
    } catch (_) {}
    if (mounted) state = const SpeechState(SpeechStage.absent);
  }

  @visibleForTesting
  static Future<String> write(String model, String wav, Duration limit) => transcribeWav(model, wav, limit);

  Future<void> _queue = Future.value();
  DateTime _due = DateTime(0); // when everything asked for so far should be done

  /// How long a recording may take. Phones need a fraction of its [length].
  static Duration limit(Duration length) => const Duration(seconds: 30) + length * 2;

  /// The words in a recording of this [length], one recording at a time.
  /// A [TimeoutException] if the phone is too slow for it.
  Future<String> transcribe(String wav, Duration length) {
    final now = DateTime.now(), most = limit(length);
    _due = (_due.isAfter(now) ? _due : now).add(most);
    final done = _queue.then((_) async {
      final model = await _path();
      if (model == null) throw StateError('no speech model');
      return fixHeard(await write(model, wav, most));
    });
    _queue = done.then((_) {}, onError: (_) {});
    return done.timeout(_due.difference(now));
  }

  @override
  void dispose() {
    cancelDownload();
    super.dispose();
  }
}

final speechProvider = StateNotifierProvider<SpeechNotifier, SpeechState>((ref) => SpeechNotifier(ref.watch(voiceDeviceProvider)));
