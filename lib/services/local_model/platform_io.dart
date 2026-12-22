import 'dart:ffi' show Abi;
import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// Whether this device can run a model: 64-bit Android phones (and Linux, for
/// tests). llama.cpp has no 32-bit Android build.
final bool localModelsSupported =
    const [Abi.androidArm64, Abi.androidX64, Abi.linuxX64].contains(Abi.current());

/// Where the model files live. On Android this is the app's "no backup"
/// folder: unlike the cache folder, the phone never clears it to free space,
/// and gigabytes of model don't count toward the app's Google backup.
Future<String?> localModelsFolder() async {
  if (!Platform.isAndroid) return null; // the package's default
  final files = await getApplicationSupportDirectory();
  return '${files.parent.path}/no_backup/models';
}
