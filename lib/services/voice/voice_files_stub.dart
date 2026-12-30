import 'voice_files.dart';

/// There are no recordings in the browser.
VoiceFiles createVoiceFiles() => _NoFiles();

class _NoFiles implements VoiceFiles {
  @override
  Future<List<VoiceNote>> list(String uid, String day) async => const [];
  @override
  Future<String> draft(String uid, String day, DateTime at) => throw UnsupportedError('voice');
  @override
  Future<VoiceNote?> keep(String draft) async => null;
  @override
  Future<void> discard(String draft) async {}
  @override
  Future<void> saveText(VoiceNote note, String text) async {}
  @override
  Future<void> delete(VoiceNote note) async {}
  @override
  Future<void> wipe(String uid) async {}
}
