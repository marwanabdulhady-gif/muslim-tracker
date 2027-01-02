import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:llamadart/llamadart.dart';

import '../../logic/heard_words.dart';
import '../local_model/platform.dart';
import 'transcriber_stub.dart' if (dart.library.io) 'transcriber_io.dart';
import 'voice_device.dart';

/// The models that write out Arabic speech, the best first. On the same 12
/// clips of Egyptian television, [accurate] got 18% of the words wrong and
/// [light] 35%.
enum SpeechModel {
  /// Cohere Transcribe Arabic (Cohere Labs, Apache 2.0), packed for phones by
  /// Hanspeter420.
  accurate(
    'hf://Hanspeter420/cohere-transcribe-arabic-android-GGUF/cohere-transcribe-arabic-iq4nl-q4ffn.gguf',
    '052fde8b98ee41d33216d5b086af286dc8b8eda61f4ce7eced49550d1658b54d',
    1290,
  ),

  /// Lemura Arabic ASR Lite (Lemura AI Labs, CC BY 4.0).
  light(
    'hf://yosef0H4/lemura-arabic-asr-lite-GGUF/lemura-arabic-asr-lite-q8_0.gguf',
    'b0aa3f0f316551a45bbd76d1ac7674102a3b221d5fd8c4cd6cac1c2bc4ccce86',
    160,
  );

  final String uri, sha256;
  final int mb;
  const SpeechModel(this.uri, this.sha256, this.mb);

  /// How long a recording may take. Phones need less than its [length]; the
  /// accurate model also takes some seconds to open.
  Duration limit(Duration length) => switch (this) {
        accurate => const Duration(seconds: 60) + length * 3,
        light => const Duration(seconds: 30) + length * 2,
      };
}

bool get speechSupported => VoiceDevice.supported && localModelsSupported;

enum SpeechStage { checking, absent, downloading, ready, error }

class SpeechState {
  final SpeechStage stage;
  final double? fraction; // download progress, null = unknown
  final Set<SpeechModel> has; // on the phone
  const SpeechState(this.stage, {this.fraction, this.has = const {}});

  /// The one that is used.
  SpeechModel? get best => SpeechModel.values.where(has.contains).firstOrNull;
}

/// The models that turn speech into text: downloaded once, then offline.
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

  /// Whether this phone can run the accurate model: it needs a processor from
  /// 2018 or later and 6 GB of memory.
  bool get canBeAccurate => speechSupported && accurateSpeechSupported;

  Future<String?> _path(SpeechModel m) async {
    try {
      final e = await (await _files())
          .ensureModel(ModelSource.parse(m.uri), options: ModelLoadOptions(cachePolicy: ModelCachePolicy.cacheOnly));
      return e.filePath;
    } catch (_) {
      return null;
    }
  }

  Future<Set<SpeechModel>> _have() async => {
        if (speechSupported)
          for (final m in SpeechModel.values)
            if ((m == SpeechModel.light || canBeAccurate) && await _path(m) != null) m,
      };

  SpeechState _with(Set<SpeechModel> has) => SpeechState(has.isEmpty ? SpeechStage.absent : SpeechStage.ready, has: has);

  @protected
  Future<void> check() async {
    final has = await _have();
    if (mounted && state.stage == SpeechStage.checking) state = _with(has);
  }

  /// Whether there is a model to write with, also while a better one downloads.
  Future<bool> get ready async {
    await _checked;
    return mounted && state.has.isNotEmpty;
  }

  /// Whether to show, once, that there is a more accurate model.
  bool offerAccurate() {
    if (state.stage != SpeechStage.ready || state.has.contains(SpeechModel.accurate) || !canBeAccurate) return false;
    final box = Hive.box('settings');
    if (box.get('accurateSpeechOffered') == true) return false;
    box.put('accurateSpeechOffered', true);
    return true;
  }

  Future<void> download(SpeechModel model) async {
    if (state.stage == SpeechStage.downloading) return;
    final cancel = _cancel = ModelDownloadCancelToken();
    final has = state.has;
    state = SpeechState(SpeechStage.downloading, fraction: 0, has: has);
    unawaited(_device.awake('speech', true));
    var shown = 0;
    try {
      await (await _files()).ensureModel(
        ModelSource.parse(model.uri),
        options: ModelLoadOptions(cancelToken: cancel, sha256: model.sha256),
        onProgress: (p) {
          final percent = ((p.fraction ?? 0) * 100).floor();
          if (!mounted || _cancel != cancel || percent == shown) return;
          shown = percent;
          state = SpeechState(SpeechStage.downloading, fraction: p.fraction, has: has);
        },
      );
      if (mounted && _cancel == cancel) state = _with({...has, model});
    } catch (e) {
      debugPrint('speech model: $e');
      if (mounted && _cancel == cancel) state = SpeechState(SpeechStage.error, has: has);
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
    if (mounted) state = _with(state.has);
  }

  Future<void> remove(SpeechModel model) async {
    try {
      await (await _files()).remove(ModelSource.parse(model.uri).cacheKey);
    } catch (_) {}
    if (mounted) state = _with({...state.has}..remove(model));
  }

  @visibleForTesting
  static Future<String> write(SpeechModel model, String path, String wav, Duration limit) =>
      transcribeWav(path, wav, limit, accurate: model == SpeechModel.accurate);

  Future<void> _queue = Future.value();
  DateTime _due = DateTime(0); // when everything asked for so far should be done

  /// The words in a recording of this [length], one recording at a time.
  /// A [TimeoutException] if the phone is too slow for it.
  Future<String> transcribe(String wav, Duration length) {
    final model = state.best;
    if (model == null) return Future.error(StateError('no speech model'));
    final now = DateTime.now(), most = model.limit(length);
    _due = (_due.isAfter(now) ? _due : now).add(most);
    final done = _queue.then((_) async {
      final path = await _path(model);
      if (path == null) throw StateError('no speech model');
      return fixHeard(await write(model, path, wav, most));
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
