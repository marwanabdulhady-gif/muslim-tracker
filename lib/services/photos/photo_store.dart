import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import 'photo_store_stub.dart' if (dart.library.io) 'photo_store_io.dart';

/// Photos the user adds, kept in the app's own folder on this phone. They are
/// never uploaded.
///
/// The phone's camera app takes the picture, so the app has no camera
/// permission to ask for.
abstract class PhotoStore {
  static bool get supported => !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

  /// Keeps a copy of [from] under [name].
  Future<void> keep(String uid, String name, XFile from);
  Future<Uint8List?> read(String uid, String name);
  Future<void> delete(String uid, String name);
  Future<void> wipe(String uid);
}

final photoStoreProvider = Provider<PhotoStore>((ref) => createPhotoStore());

/// Whether to offer the camera at all.
final photosSupportedProvider = Provider<bool>((ref) => PhotoStore.supported);

typedef TakePhoto = Future<XFile?> Function({required bool camera});

final takePhotoProvider = Provider<TakePhoto>((ref) => ({required camera}) async {
      return ImagePicker().pickImage(
        source: camera ? ImageSource.camera : ImageSource.gallery,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 82,
      );
    });

/// Android may close the app while the camera is open; the picture is handed
/// over the next time it starts.
Future<XFile?> lostPhoto() async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return null;
  try {
    return (await ImagePicker().retrieveLostData()).file;
  } catch (e) {
    debugPrint('lost photo: $e');
    return null;
  }
}

/// A kept photo's bytes, or null if it isn't on this phone.
final photoProvider = FutureProvider.autoDispose.family<Uint8List?, (String, String)>((ref, id) => ref.watch(photoStoreProvider).read(id.$1, id.$2));
