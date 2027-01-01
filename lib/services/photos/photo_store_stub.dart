import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';

import 'photo_store.dart';

PhotoStore createPhotoStore() => MemoryPhotoStore();

/// Keeps photos for as long as the app is open (web preview and tests).
class MemoryPhotoStore implements PhotoStore {
  final _photos = <String, Uint8List>{};

  @override
  Future<void> keep(String uid, String name, XFile from) async => _photos['$uid/$name'] = await from.readAsBytes();

  @override
  Future<Uint8List?> read(String uid, String name) async => _photos['$uid/$name'];

  @override
  Future<void> delete(String uid, String name) async => _photos.remove('$uid/$name');

  @override
  Future<void> wipe(String uid) async => _photos.removeWhere((k, _) => k.startsWith('$uid/'));
}
