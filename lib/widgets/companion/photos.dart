import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart' show XFile;

import '../../data/docs/moments.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/app_providers.dart';
import '../../services/paper_sounds.dart';
import '../../services/photos/photo_store.dart';
import '../../theme/app_palette.dart';
import '../journal/decor.dart';
import '../journal/doodle_icons.dart';
import '../journal/ink_text.dart';

String photoOwner(WidgetRef ref) => ref.read(authServiceProvider).currentUser?.id ?? 'guest';

/// Camera or gallery, then the picture; null if the user backed out.
Future<XFile?> choosePhoto(BuildContext context, WidgetRef ref) async {
  final l10n = AppLocalizations.of(context);
  final camera = await showModalBottomSheet<bool>(
    context: context,
    builder: (context) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        for (final (cam, icon, key) in [
          (true, Icons.photo_camera_rounded, 'photoTake'),
          (false, Icons.photo_library_rounded, 'photoPick'),
        ])
          ListTile(
            leading: Doodle(icon, size: 28, color: context.palette.pen),
            title: Text(l10n.get(key), style: context.text.titleMedium),
            onTap: () => Navigator.pop(context, cam),
          ),
        const SizedBox(height: 10),
      ]),
    ),
  );
  if (camera == null) return null;
  try {
    return await ref.read(takePhotoProvider)(camera: camera);
  } catch (e) {
    debugPrint('photo: $e');
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.get('photoFailed'))));
    return null;
  }
}

/// Adds a photo to today.
Future<void> addDayPhoto(BuildContext context, WidgetRef ref) async {
  final photo = await choosePhoto(context, ref);
  if (photo != null) await keepDayPhoto(ref, photo);
}

Future<void> keepDayPhoto(WidgetRef ref, XFile photo) async {
  final now = DateTime.now();
  final name = 'd_${now.millisecondsSinceEpoch}.jpg';
  final moments = ref.read(momentsProvider.notifier);
  await ref.read(photoStoreProvider).keep(photoOwner(ref), name, photo);
  if (!moments.mounted) return;
  PaperSounds.play(PaperSound.crinkle);
  moments.add(now, kind: 'photo', photo: name);
}

/// The receipt that goes with an expense.
String receiptName(String expenseId) => 'r_$expenseId.jpg';

/// A photo from this phone, taped to the page. Tap to see it whole.
class KeptPhoto extends ConsumerWidget {
  final String name;
  final double width;

  /// Show nothing instead of a note when the photo is on another phone.
  final bool quiet;
  const KeptPhoto({super.key, required this.name, this.width = 170, this.quiet = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final photo = ref.watch(photoProvider((photoOwner(ref), name)));
    if (photo.isLoading) return SizedBox(width: width, height: quiet ? 0 : width * 0.75);
    final bytes = photo.valueOrNull;
    if (bytes == null) {
      return quiet
          ? const SizedBox.shrink()
          : InkText('📷 ${AppLocalizations.of(context).get('photoElsewhere')}', style: context.text.labelMedium?.copyWith(color: p.muted));
    }
    final angle = (name.hashCode % 7 - 3) * math.pi / 360;
    return GestureDetector(
      onTap: () => showDialog<void>(
        context: context,
        builder: (context) => GestureDetector(
          onTap: () => Navigator.pop(context),
          child: InteractiveViewer(child: Center(child: Image.memory(bytes))),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Polaroid(
          angle: angle,
          tape: p.tapes[name.hashCode % p.tapes.length],
          child: Image.memory(bytes, width: width, height: width * 0.78, fit: BoxFit.cover, cacheWidth: (width * 3).round(), gaplessPlayback: true),
        ),
      ),
    );
  }
}

Future<void> keepReceipt(WidgetRef ref, String expenseId, XFile photo) async {
  final owner = photoOwner(ref), name = receiptName(expenseId);
  final container = ProviderScope.containerOf(ref.context, listen: false);
  await ref.read(photoStoreProvider).keep(owner, name, photo);
  container.invalidate(photoProvider((owner, name)));
}
