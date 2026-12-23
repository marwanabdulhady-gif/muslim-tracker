import 'dart:io';
import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import 'photo_store.dart';

PhotoStore createPhotoStore() => PhonePhotoStore();

class PhonePhotoStore implements PhotoStore {
  /// [root]: where to keep photos, instead of the usual place (tests).
  PhonePhotoStore({this.root});

  final String? root;

  // Beside the voice notes: outside Android's own cloud backup.
  Future<Directory> _folder(String uid) async {
    if (root != null) return Directory('$root/$uid');
    final files = await getApplicationSupportDirectory();
    return Directory(Platform.isAndroid ? '${files.parent.path}/no_backup/photos/$uid' : '${files.path}/photos/$uid');
  }

  Future<File> _file(String uid, String name) async => File('${(await _folder(uid)).path}/$name');

  @override
  Future<void> keep(String uid, String name, XFile from) async {
    await (await _folder(uid)).create(recursive: true);
    await from.saveTo((await _file(uid, name)).path);
    // The picker leaves its own copy in the cache.
    try {
      await File(from.path).delete();
    } catch (_) {}
  }

  @override
  Future<Uint8List?> read(String uid, String name) async {
    final f = await _file(uid, name);
    return await f.exists() ? await f.readAsBytes() : null;
  }

  @override
  Future<void> delete(String uid, String name) async {
    final f = await _file(uid, name);
    if (await f.exists()) await f.delete();
  }

  @override
  Future<void> wipe(String uid) async {
    final d = await _folder(uid);
    if (await d.exists()) await d.delete(recursive: true);
  }
}
