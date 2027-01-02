import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../data/docs/synced_doc.dart' show dayKey;
import '../logic/voice_audio.dart';
import '../models/user_role.dart';
import '../services/paper_sounds.dart';
import '../services/voice/coach_voice_model.dart';
import '../services/voice/speech_model.dart';
import '../services/voice/voice_device.dart';
import '../services/voice/voice_files.dart';
import 'app_providers.dart';

String _uid(Ref ref) => ref.read(authServiceProvider).currentUser?.id ?? 'guest';

/// The recordings of one day ([dayKey]).
final voiceNotesProvider = FutureProvider.family<List<VoiceNote>, String>((ref, day) async {
  if (!VoiceDevice.supported) return const [];
  try {
    return await ref.read(voiceFilesProvider).list(_uid(ref), day);
  } catch (e) {
    debugPrint('voice notes: $e');
    return const [];
  }
});

/// Whether the coach talks in the woman's voice: a man hears a man and a woman
/// or a child hears a woman, until the user picks one.
class CoachWomanNotifier extends StateNotifier<bool> {
  CoachWomanNotifier(UserRole role) : super(_box.get(_key) as bool? ?? role != UserRole.adultMale);
  static const _key = 'coachVoiceWoman';
  static Box get _box => Hive.box('settings');

  void set(bool woman) {
    state = woman;
    _box.put(_key, woman);
  }
}

final coachWomanProvider =
    StateNotifierProvider<CoachWomanNotifier, bool>((ref) => CoachWomanNotifier(ref.watch(userRoleProvider)));

enum MicUse { none, starting, note, talk }

class VoiceState {
  final MicUse mic;
  final Duration elapsed; // of the recording
  final double level; // how loud it is now, 0 to 1
  final String? playing; // the note's path
  final Duration position;
  final bool speaking;
  final Set<String> writing; // notes being turned into text
  final bool hearing; // what was said to the coach is being written out

  const VoiceState({
    this.mic = MicUse.none,
    this.elapsed = Duration.zero,
    this.level = 0,
    this.playing,
    this.position = Duration.zero,
    this.speaking = false,
    this.writing = const {},
    this.hearing = false,
  });

  VoiceState copy({MicUse? mic, Duration? elapsed, double? level, bool? speaking, Set<String>? writing, bool? hearing}) => VoiceState(
        mic: mic ?? this.mic,
        elapsed: elapsed ?? this.elapsed,
        level: level ?? this.level,
        playing: playing,
        position: position,
        speaking: speaking ?? this.speaking,
        writing: writing ?? this.writing,
        hearing: hearing ?? this.hearing,
      );

  VoiceState play(String? path, [Duration at = Duration.zero]) => VoiceState(
      mic: mic, elapsed: elapsed, level: level, playing: path, position: at, speaking: speaking, writing: writing, hearing: hearing);
}

/// Recording, playing and talking: one at a time.
class VoiceNotifier extends StateNotifier<VoiceState> with WidgetsBindingObserver {
  VoiceNotifier(this._ref) : super(const VoiceState()) {
    _device
      ..onLevel = _onLevel
      ..onRecordEnded = _onRecordEnded
      ..onPlayDone = _onPlayDone
      ..onInterrupted = stopPlaying
      ..onSpoken = _onSpoken;
    WidgetsBinding.instance.addObserver(this);
  }

  static const longestNote = Duration(minutes: 15);
  static const longestTalk = Duration(minutes: 1);

  final Ref _ref;
  VoiceDevice get _device => _ref.read(voiceDeviceProvider);
  VoiceFiles get _files => _ref.read(voiceFilesProvider);

  String? _draft;
  String _day = '';
  bool _left = false; // the page closed, or it was cancelled, while the microphone was starting
  Completer<bool>? _talk; // true = finished, false = cancelled
  EndOfSpeech _end = EndOfSpeech();
  Timer? _tick;
  final _paused = <String, Duration>{};

  /// Android stops the microphone of an app that isn't on screen.
  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.paused) leave();
  }

  Future<VoiceStart> _open(MicUse use, String day) async {
    if (state.mic != MicUse.none) return VoiceStart.failed;
    stopPlaying();
    stopSpeaking();
    _left = false;
    PaperSounds.muted = true; // no paper sounds in the recording
    state = state.copy(mic: MicUse.starting, elapsed: Duration.zero, level: 0);
    var how = VoiceStart.failed;
    String? draft;
    try {
      draft = await _files.draft(_uid(_ref), day, DateTime.now());
      how = await _device.record(draft);
    } catch (e) {
      debugPrint('record: $e');
    }
    if (!mounted) return VoiceStart.failed;
    if (how != VoiceStart.ok || _left) {
      if (how == VoiceStart.ok) await _device.stopRecording();
      if (draft != null) await _files.discard(draft);
      PaperSounds.muted = false;
      if (mounted) state = state.copy(mic: MicUse.none);
      return how == VoiceStart.ok ? VoiceStart.failed : how;
    }
    _draft = draft;
    _day = day;
    _end = EndOfSpeech();
    state = state.copy(mic: use);
    return how;
  }

  /// Stops the microphone and gives the file it wrote.
  Future<String?> _close() async {
    final draft = _draft;
    _draft = null;
    if (draft == null) return null;
    await _device.stopRecording();
    PaperSounds.muted = false;
    if (mounted) state = state.copy(mic: MicUse.none, level: 0);
    return draft;
  }

  // Each level is a tenth of a second of sound.
  void _onLevel(double db) {
    if (_draft == null) return;
    final elapsed = state.elapsed + const Duration(milliseconds: 100);
    state = state.copy(elapsed: elapsed, level: ((db + 55) / 45).clamp(0.0, 1.0));
    if (state.mic == MicUse.note && elapsed >= longestNote) finishNote();
    if (state.mic == MicUse.talk && (_end.add(db, elapsed) || elapsed >= longestTalk)) finishTalk();
  }

  void _onRecordEnded() => state.mic == MicUse.talk ? finishTalk() : finishNote();

  // ---------------------------------------------------------------- notes

  Future<VoiceStart> startNote(DateTime day) => _open(MicUse.note, dayKey(day));

  /// Saves the note, then writes out its words if it can.
  /// False if nothing was saved (too short).
  Future<bool> finishNote() async {
    final day = _day;
    final draft = await _close();
    if (draft == null) return false;
    final note = await _files.keep(draft);
    if (!mounted) return note != null;
    _ref.invalidate(voiceNotesProvider(day));
    if (note != null && await _ref.read(speechProvider.notifier).ready) unawaited(write(note, day));
    return note != null;
  }

  Future<void> discardNote() async {
    final draft = await _close();
    if (draft != null) await _files.discard(draft);
  }

  /// Turns a note into text. If that fails, the key of the message to show.
  Future<String?> write(VoiceNote note, String day) async {
    if (state.writing.contains(note.path)) return null;
    state = state.copy(writing: {...state.writing, note.path});
    String? problem;
    try {
      await _files.saveText(note, await _ref.read(speechProvider.notifier).transcribe(note.path, note.length));
    } catch (e) {
      debugPrint('transcribe: $e');
      problem = e is TimeoutException ? 'voiceTooSlow' : 'voiceWriteFailed';
    }
    if (!mounted) return problem;
    state = state.copy(writing: {...state.writing}..remove(note.path));
    _ref.invalidate(voiceNotesProvider(day));
    return problem;
  }

  /// Keeps the words as the person put them right.
  Future<void> fixText(VoiceNote note, String text, String day) async {
    await _files.saveText(note, text);
    if (mounted) _ref.invalidate(voiceNotesProvider(day));
  }

  Future<void> delete(VoiceNote note, String day) async {
    if (state.playing == note.path) stopPlaying();
    _paused.remove(note.path);
    await _files.delete(note);
    if (mounted) _ref.invalidate(voiceNotesProvider(day));
  }

  Duration pausedAt(VoiceNote n) => _paused[n.path] ?? Duration.zero;

  Future<bool> play(VoiceNote note) async {
    if (state.mic != MicUse.none) return true;
    stopPlaying();
    stopSpeaking();
    final from = _paused.remove(note.path) ?? Duration.zero;
    state = state.play(note.path, from);
    if (!await _device.play(note.path, from)) {
      if (mounted && state.playing == note.path) state = state.play(null);
      return false;
    }
    if (!mounted || state.playing != note.path) return true;
    final watch = Stopwatch()..start();
    _tick?.cancel();
    _tick = Timer.periodic(const Duration(milliseconds: 200), (_) {
      final at = from + watch.elapsed;
      state = state.play(note.path, at > note.length ? note.length : at);
    });
    return true;
  }

  /// Pauses; the next [play] carries on from here.
  void stopPlaying() {
    final path = state.playing;
    if (path == null) return;
    _paused[path] = state.position;
    _tick?.cancel();
    unawaited(_device.stopPlaying());
    state = state.play(null);
  }

  void _onPlayDone() {
    _tick?.cancel();
    if (state.playing != null) state = state.play(null);
  }

  // ----------------------------------------------------- talking to the coach

  /// Listens until the user stops talking and returns the words: '' if none
  /// were made out, null if it was cancelled. A [TimeoutException] if the
  /// phone was too slow to write them out.
  Future<(VoiceStart, String?)> listen() async {
    if (state.mic != MicUse.none) return (VoiceStart.ok, null); // already on: it's not another app's
    final how = await _open(MicUse.talk, talkFolder);
    if (_left) return (VoiceStart.ok, null);
    if (how != VoiceStart.ok) return (how, null);
    final talk = _talk = Completer<bool>();
    final finished = await talk.future;
    final draft = await _close();
    if (draft == null) return (how, null);
    if (!finished || !mounted) {
      await _files.discard(draft);
      return (how, null);
    }
    final said = await _files.keep(draft); // null: too short
    if (said == null) return (how, '');
    if (mounted) state = state.copy(hearing: true);
    try {
      return (how, await _ref.read(speechProvider.notifier).transcribe(said.path, said.length));
    } on TimeoutException {
      rethrow;
    } catch (e) {
      debugPrint('listen: $e');
      return (how, '');
    } finally {
      await _files.delete(said); // only the words are kept, in the chat
      if (mounted) state = state.copy(hearing: false);
    }
  }

  void _endTalk(bool finished) {
    final talk = _talk;
    _talk = null;
    if (talk != null && !talk.isCompleted) talk.complete(finished);
  }

  void finishTalk() => _endTalk(true);
  void cancelTalk() {
    if (state.mic == MicUse.starting) _left = true;
    _endTalk(false);
  }

  Future<VoiceStart> speak(String text, String lang) async {
    final words = speakable(text);
    if (words.isEmpty) return VoiceStart.ok;
    state = state.copy(speaking: true);
    final how = await _device.speak(
      words,
      lang,
      woman: lang == 'ar' ? _ref.read(coachWomanProvider) : null, // the coach's own voices are Egyptian
      toWoman: _ref.read(userRoleProvider) == UserRole.adultFemale,
      model: _ref.read(coachVoiceProvider.notifier).path, // without it, the phone's voice
    );
    if (mounted && how != VoiceStart.ok) state = state.copy(speaking: false);
    return how;
  }

  void stopSpeaking() {
    if (!state.speaking) return;
    state = state.copy(speaking: false);
    unawaited(_device.stopSpeaking());
  }

  void _onSpoken() {
    if (state.speaking) state = state.copy(speaking: false);
  }

  /// The page closed or the app went away: a note is saved, the rest stops.
  void leave() {
    if (!mounted) return;
    if (state.mic == MicUse.note) unawaited(finishNote());
    cancelTalk();
    stopPlaying();
    stopSpeaking();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tick?.cancel();
    cancelTalk();
    PaperSounds.muted = false;
    super.dispose();
  }
}

final voiceProvider = StateNotifierProvider<VoiceNotifier, VoiceState>((ref) => VoiceNotifier(ref));
