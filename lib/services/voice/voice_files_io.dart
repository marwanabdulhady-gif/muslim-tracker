import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../../logic/voice_audio.dart';
import 'voice_files.dart';

VoiceFiles createVoiceFiles() => PhoneVoiceFiles();

class PhoneVoiceFiles implements VoiceFiles {
  /// [root]: where to keep recordings, instead of the usual place (tests).
  PhoneVoiceFiles({this.root});

  final String? root;
  final _open = <String>{}; // drafts being recorded now

  static const _shortest = Duration(milliseconds: 700);

  Future<String> _root() async {
    if (root != null) return root!;
    final files = await getApplicationSupportDirectory();
    return Platform.isAndroid ? '${files.parent.path}/no_backup/voice' : '${files.path}/voice';
  }

  @override
  Future<List<VoiceNote>> list(String uid, String day) async {
    final dir = Directory('${await _root()}/$uid/$day');
    if (!await dir.exists()) return const [];
    final out = <VoiceNote>[];
    for (final f in (await dir.list().toList()).whereType<File>()) {
      if (f.path.endsWith('.wav')) {
        final n = await _note(f);
        if (n != null) out.add(n);
      } else if (f.path.endsWith('.part') && !_open.contains(f.path)) {
        // The app was closed in the middle of recording: keep what was said.
        final n = await keep(f.path);
        if (n != null) out.add(n);
      }
    }
    return out..sort((a, b) => a.at.compareTo(b.at));
  }

  Future<VoiceNote?> _note(File f) async {
    final at = int.tryParse(f.uri.pathSegments.last.split('.').first);
    if (at == null) return null;
    final words = File(_textPath(f.path));
    return VoiceNote(f.path, DateTime.fromMillisecondsSinceEpoch(at), voiceDuration(await f.length()),
        await words.exists() ? await words.readAsString() : null);
  }

  String _textPath(String wav) => '${wav.substring(0, wav.length - 4)}.txt';

  @override
  Future<String> draft(String uid, String day, DateTime at) async {
    var dir = Directory('${await _root()}/$uid/$day');
    // Left behind if the app was closed while talking to the coach.
    if (day == talkFolder && await dir.exists()) await dir.delete(recursive: true);
    dir = await dir.create(recursive: true);
    final path = '${dir.path}/${at.millisecondsSinceEpoch}.part';
    _open.add(path);
    return path;
  }

  @override
  Future<VoiceNote?> keep(String draft) async {
    _open.remove(draft);
    final f = File(draft);
    if (!await f.exists()) return null;
    final size = await f.length();
    if (voiceDuration(size) < _shortest) {
      await f.delete();
      return null;
    }
    final raf = await f.open(mode: FileMode.append);
    try {
      await raf.setPosition(0);
      await raf.writeFrom(wavHeader(size - wavHeaderBytes));
    } finally {
      await raf.close();
    }
    return _note(await f.rename('${draft.substring(0, draft.length - 5)}.wav'));
  }

  @override
  Future<void> discard(String draft) async {
    _open.remove(draft);
    final f = File(draft);
    if (await f.exists()) await f.delete();
  }

  @override
  Future<void> saveText(VoiceNote note, String text) async {
    // The note may have been deleted while its words were being written out.
    if (await File(note.path).exists()) await File(_textPath(note.path)).writeAsString(text);
  }

  @override
  Future<void> delete(VoiceNote note) async {
    for (final f in [File(note.path), File(_textPath(note.path))]) {
      if (await f.exists()) await f.delete();
    }
  }

  @override
  Future<void> wipe(String uid) async {
    final dir = Directory('${await _root()}/$uid');
    if (await dir.exists()) await dir.delete(recursive: true);
  }
}
