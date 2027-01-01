import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'voice_files_stub.dart' if (dart.library.io) 'voice_files_io.dart';

/// One recording: its sound and, once it's written out, its words.
class VoiceNote {
  final String path;
  final DateTime at;
  final Duration length;
  final String? text;
  const VoiceNote(this.path, this.at, this.length, [this.text]);
}

/// In place of the day, for what is said to the coach: never kept.
const talkFolder = 'talk';

/// Where recordings are kept: on the phone only, in a folder that Google's
/// phone backup skips. `<account>/<day>/<time>.wav`, words beside it in `.txt`.
abstract class VoiceFiles {
  Future<List<VoiceNote>> list(String uid, String day);

  /// The file to record into; [keep] turns it into a note.
  Future<String> draft(String uid, String day, DateTime at);

  /// Saves a finished draft. Null, and the draft is gone, if it's too short.
  Future<VoiceNote?> keep(String draft);
  Future<void> discard(String draft);
  Future<void> saveText(VoiceNote note, String text);
  Future<void> delete(VoiceNote note);

  /// Deletes every recording of a deleted account.
  Future<void> wipe(String uid);
}

final voiceFilesProvider = Provider<VoiceFiles>((ref) => createVoiceFiles());
