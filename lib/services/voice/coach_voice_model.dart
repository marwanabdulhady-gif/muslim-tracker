import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:llamadart/llamadart.dart';

import '../local_model/platform.dart';
import 'voice_device.dart';

/// The coach's own Egyptian voices (tiny-voca, by Oddadmix, Apache 2.0) are no
/// longer inside the app: the voice file comes from the makers' own page, at
/// the revision the app was built with, once, when wanted. Its sum is checked,
/// so no other file can take its place. Until then the phone's voice speaks.
class CoachVoiceFile {
  static const uri =
      'hf://oddadmix/tiny-voca-neural-egyptian-code-switching@608ae27657690b44f18559a44f68b743e7c5604e/tiny-voca-neural-egyptian-fp32.onnx';
  static const sha256 = 'f3099dc042bfb9c66d0f61802c23e11c0f601102c618a751deb3dee4e8716a64';

  /// About how big it is. The download shows the real size as it goes.
  static const mb = 45;
}

enum VoiceFileStage { checking, absent, downloading, ready, error, cannot }

class VoiceFileState {
  final VoiceFileStage stage;
  final double? fraction; // download progress, null = unknown
  final int? bytes; // the whole file, once the download knows it
  final String? path; // where it is, when ready
  const VoiceFileState(this.stage, {this.fraction, this.bytes, this.path});
}

/// The voice file: downloaded once (picking up where a cut left off), then offline.
class CoachVoiceNotifier extends StateNotifier<VoiceFileState> {
  CoachVoiceNotifier(this._device) : super(const VoiceFileState(VoiceFileStage.checking)) {
    unawaited(check());
  }

  /// Starts from a known state without looking (tests, previews).
  @visibleForTesting
  CoachVoiceNotifier.seeded(this._device, VoiceFileState initial) : super(initial);

  final VoiceDevice _device;
  ModelDownloadCancelToken? _cancel;
  DefaultModelDownloadManager? _manager;

  Future<ModelDownloadManager> _files() async =>
      _manager ??= DefaultModelDownloadManager(defaultCacheDirectory: await localModelsFolder());

  Future<String?> _path() async {
    try {
      final e = await (await _files())
          .ensureModel(ModelSource.parse(CoachVoiceFile.uri), options: ModelLoadOptions(cachePolicy: ModelCachePolicy.cacheOnly));
      return e.filePath;
    } catch (_) {
      return null;
    }
  }

  @protected
  Future<void> check() async {
    if (!VoiceDevice.supported || !await _device.canSpeakOwn()) {
      if (mounted) state = const VoiceFileState(VoiceFileStage.cannot);
      return;
    }
    final path = await _path();
    if (mounted && state.stage == VoiceFileStage.checking) {
      state = path == null ? const VoiceFileState(VoiceFileStage.absent) : VoiceFileState(VoiceFileStage.ready, path: path);
    }
  }

  /// Where the voice file is, or null: then the phone's voice speaks.
  String? get path => state.stage == VoiceFileStage.ready ? state.path : null;

  /// Whether the phone is on Wi-Fi (or another network that isn't counted).
  Future<bool> unmetered() => _device.unmetered();

  Future<void> download() async {
    if (state.stage == VoiceFileStage.downloading || state.stage == VoiceFileStage.cannot) return;
    final cancel = _cancel = ModelDownloadCancelToken();
    state = const VoiceFileState(VoiceFileStage.downloading, fraction: 0);
    unawaited(_device.awake('voiceFile', true));
    var shown = -1;
    try {
      final e = await (await _files()).ensureModel(
        ModelSource.parse(CoachVoiceFile.uri),
        options: ModelLoadOptions(cancelToken: cancel, sha256: CoachVoiceFile.sha256),
        onProgress: (p) {
          final percent = ((p.fraction ?? 0) * 100).floor();
          if (!mounted || _cancel != cancel || percent == shown) return;
          shown = percent;
          state = VoiceFileState(VoiceFileStage.downloading, fraction: p.fraction, bytes: p.totalBytes);
        },
      );
      if (mounted && _cancel == cancel) state = VoiceFileState(VoiceFileStage.ready, path: e.filePath);
    } catch (e) {
      debugPrint('coach voice file: $e');
      if (mounted && _cancel == cancel) state = const VoiceFileState(VoiceFileStage.error);
    } finally {
      if (_cancel == cancel) _cancel = null;
      if (_cancel == null) unawaited(_device.awake('voiceFile', false));
    }
  }

  /// Stops the download; what came so far stays, and the next try goes on from there.
  void cancelDownload() {
    final cancel = _cancel;
    if (cancel == null) return;
    _cancel = null;
    cancel.cancel();
    if (mounted) state = const VoiceFileState(VoiceFileStage.absent);
  }

  Future<void> remove() async {
    try {
      await (await _files()).remove(ModelSource.parse(CoachVoiceFile.uri).cacheKey);
    } catch (_) {}
    if (mounted) state = const VoiceFileState(VoiceFileStage.absent);
  }

  @override
  void dispose() {
    cancelDownload();
    super.dispose();
  }
}

final coachVoiceProvider =
    StateNotifierProvider<CoachVoiceNotifier, VoiceFileState>((ref) => CoachVoiceNotifier(ref.watch(voiceDeviceProvider)));
