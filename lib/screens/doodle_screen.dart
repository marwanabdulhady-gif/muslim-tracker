import 'package:flutter/material.dart';
import '../widgets/room/room_door.dart' show RoomDoorHome;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart' show XFile;

import '../l10n/app_localizations.dart';
import '../logic/doodle.dart';
import '../logic/kid_room.dart' show kidDoodlesProvider;
import '../data/docs/kid_room.dart' show kidRoomProvider;
import '../data/kid_lines.dart' show kidPhoto;
import '../providers/companion_provider.dart';
import '../services/paper_sounds.dart';
import '../services/photos/photo_store.dart';
import '../theme/app_palette.dart';
import '../providers/app_providers.dart' show localeProvider;
import '../widgets/companion/photos.dart' show choosePhoto, photoOwner;
import '../widgets/doodles/doodle_board.dart';
import '../widgets/doodles/ink_paper.dart';
import '../widgets/journal/ink_text.dart';
import '../widgets/journal/paper.dart';
import '../widgets/room/notebook.dart';
import '../widgets/room/page_marks.dart';
import '../widgets/sky/page_air.dart';
import '../widgets/ui/motion.dart';
import 'paper_photo_screen.dart';

/// The user's drawings: a sheet to draw on, and all they've drawn under it.
/// A drawing they walk away from is kept. Closing with one just hung answers
/// true.
class DoodleScreen extends ConsumerStatefulWidget {
  /// The child's own sheets, with fewer crayons, and drawings of theirs on
  /// paper that they photograph.
  final bool kid;

  /// Goes straight to photographing one.
  final bool photo;

  /// A photo the phone hands over late, after closing the app for the camera.
  final XFile? late;
  const DoodleScreen({super.key, this.kid = false, this.photo = false, this.late});

  static Future<bool> open(BuildContext context, {bool kid = false, bool photo = false, XFile? late}) async =>
      await Navigator.of(context).push(MaterialPageRoute<bool>(builder: (_) => DoodleScreen(kid: kid, photo: photo, late: late))) ?? false;

  @override
  ConsumerState<DoodleScreen> createState() => _DoodleScreenState();
}

class _DoodleScreenState extends ConsumerState<DoodleScreen> {
  late final _doodles = widget.kid ? kidDoodlesProvider : doodlesProvider;
  late final DoodlesNotifier _all = ref.read(_doodles.notifier);
  Drawing _sheet = _blank();
  late InkPen _pen = DoodleBoard.fresh(simple: widget.kid);
  bool _full = false; // the wall had no room for it

  static Drawing _blank() => Drawing(id: DateTime.now().microsecondsSinceEpoch.toString(), strokes: const []);

  @override
  void initState() {
    super.initState();
    if (widget.photo || widget.late != null) WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? _photograph(widget.late) : null);
  }

  /// A paper drawing: photographed, laid flat, and hung.
  Future<void> _photograph([XFile? taken]) async {
    final photo = taken ?? await choosePhoto(context, ref);
    if (photo == null || !mounted) return;
    final flat = await PaperPhotoScreen.open(context, photo);
    if (flat == null || !mounted) return;
    final name = 'w_${DateTime.now().millisecondsSinceEpoch}.png';
    await ref.read(photoStoreProvider).keep(photoOwner(ref), name, XFile.fromData(flat, name: name, mimeType: 'image/png'));
    if (!mounted) return;
    _keep();
    setState(() => _sheet = Drawing(id: _blank().id, strokes: const [], photo: name));
    _hang();
  }

  @override
  void dispose() {
    _pen.dispose();
    super.dispose();
  }

  /// Keeps what is on the sheet; an empty sheet isn't kept.
  bool _keep({bool? hung}) {
    if (_sheet.photo != null) {
      if (hung == null) return _sheet.hung;
      _sheet = _sheet.copyWith(hung: hung);
      final hangs = _all.keep(_sheet);
      _sheet = _sheet.copyWith(hung: hangs);
      return hangs;
    }
    if (_pen.isEmpty) return false;
    if (hung == null && identical(_sheet.strokes, _pen.strokes)) return _sheet.hung;
    _sheet = _sheet.copyWith(strokes: _pen.strokes, hung: hung);
    final hangs = _all.keep(_sheet);
    _sheet = _sheet.copyWith(hung: hangs);
    return hangs;
  }

  void _take(Drawing? d) {
    _keep();
    PaperSounds.play(PaperSound.page);
    final old = _pen;
    setState(() {
      _sheet = d ?? _blank();
      _pen = DoodleBoard.fresh(strokes: _sheet.strokes, simple: widget.kid)..hold(color: old.color, width: old.width);
      if (d != null && d.photo == null) _sheet = _sheet.copyWith(strokes: _pen.strokes);
      _full = false;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
  }

  void _hang() {
    if (_keep(hung: true)) {
      PaperSounds.play(PaperSound.check);
      Navigator.of(context).pop(true);
    } else {
      setState(() => _full = true);
    }
  }

  void _throwAway() {
    final l10n = AppLocalizations.of(context), back = _all.remove(_sheet.id), photo = _sheet.photo, store = ref.read(photoStoreProvider), owner = photoOwner(ref);
    setState(() {
      _sheet = _blank();
      _pen = DoodleBoard.fresh(simple: widget.kid);
      _full = false;
    });
    final bar = (ScaffoldMessenger.of(context)..hideCurrentSnackBar()).showSnackBar(SnackBar(content: InkText(l10n.get('boardGone')), persist: false, action: SnackBarAction(label: l10n.get('undo'), onPressed: back)));
    if (photo != null) bar.closed.then((how) => how == SnackBarClosedReason.action ? null : store.delete(owner, photo));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context), her = widget.kid ? ref.watch(kidRoomProvider).girl ?? false : ref.watch(speaksToHerProvider), all = ref.watch(_doodles);
    final kept = all.any((d) => d.id == _sheet.id);
    return PopScope(
      onPopInvokedWithResult: (_, __) => _keep(),
      child: Scaffold(
        backgroundColor: context.palette.paper,
        body: Airy(
          child: PaperBackground(
            child: SafeArea(
              child: Stack(children: [
              Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: (MediaQuery.sizeOf(context).height * 0.62).clamp(280, 560)),
                  child: ListView(padding: const EdgeInsetsDirectional.fromSTEB(44, 12, 20, 16), children: [
                    // the page's name, and the way back to the room beside it, clear of the sheet
                    Row(textDirection: TextDirection.ltr, children: [
                      if (!widget.kid) const SizedBox(width: 64),
                      Expanded(child: Text(l10n.get('boardTitle'), textAlign: TextAlign.center, style: context.text.displaySmall?.copyWith(color: context.palette.ink, fontSize: 32))),
                      if (!widget.kid) const RoomDoorHome(), // on the right, for the thumb
                    ]),
                    const SizedBox(height: 10),
                    if (_sheet.photo case final name?) PhotoSheet(name) else DoodleBoard(key: ValueKey(_sheet.id), pen: _pen, simple: widget.kid),
                    ListenableBuilder(
                      listenable: _pen,
                      builder: (context, _) => Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, spacing: 12, children: [
                        if (_pen.isEmpty && _sheet.photo == null)
                          SizedBox(height: 46, child: Center(widthFactor: 1, child: Text(l10n.get('boardHint', her: her), style: context.text.bodyMedium?.copyWith(color: context.pencil))))
                        else ...[
                          if (_sheet.hung)
                            InkWord(l10n.get('boardDown', her: her), onTap: () => setState(() => _keep(hung: false)))
                          else
                            InkWord(l10n.get('boardHang', her: her), on: true, patch: const Color(0xFF6BAA8A), onTap: _hang),
                          InkWord(l10n.get('boardNew'), small: true, onTap: () => _take(null)),
                          if (kept) InkWord(l10n.get('boardDelete', her: her), small: true, color: context.pencil, patch: context.pencil.withValues(alpha: 0.5), onTap: _throwAway),
                        ],
                        if (widget.kid && ref.watch(photosSupportedProvider)) InkWord(kidPhoto.of(ref.watch(localeProvider).languageCode), onTap: _photograph),
                      ]),
                    ),
                    if (_full) Padding(padding: const EdgeInsets.only(top: 4), child: Handwritten(l10n.get('boardFull', her: her), color: context.coachInk, size: 22, writes: true)),
                    const SizedBox(height: 10),
                    Wrap(spacing: 12, runSpacing: 14, children: [
                      for (final (i, d) in all.indexed)
                        if (d.id != _sheet.id)
                          Semantics(
                            button: true,
                            label: l10n.fmt('boardSheet', {'n': '${all.length - i}'}),
                            child: TapScale(onTap: () => _take(d), child: Transform.rotate(angle: (i % 3 - 1) * 0.025, child: _Small(d))),
                          ),
                    ]),
                    const SizedBox(height: 12),
                    Text(l10n.get('boardStay'), textAlign: TextAlign.center, style: context.text.bodySmall?.copyWith(color: context.pencil)),
                  ]),
                ),
              ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// A drawing kept, as a small sheet; the ones on the wall have their frame.
class _Small extends StatelessWidget {
  final Drawing doodle;
  const _Small(this.doodle);

  @override
  Widget build(BuildContext context) => Container(
        width: 96,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(color: doodle.hung ? const Color(0xFFC98F55) : doodlePaper, boxShadow: const [BoxShadow(color: Color(0x33402A10), blurRadius: 5, offset: Offset(1, 2))]),
        child: doodle.photo != null ? PhotoSheet(doodle.photo!, height: 90 * Drawing.shape) : ColoredBox(color: doodlePaper, child: ClipRect(child: InkPicture(doodle.strokes, height: 90 * Drawing.shape))),
      );
}

/// A paper drawing's photo, as its sheet.
class PhotoSheet extends ConsumerWidget {
  final String name;
  final double? height;
  const PhotoSheet(this.name, {super.key, this.height});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bytes = ref.watch(photoProvider((photoOwner(ref), name))).valueOrNull;
    return bytes == null ? AspectRatio(aspectRatio: 1 / Drawing.shape, child: const ColoredBox(color: doodlePaper)) : Image.memory(bytes, height: height, fit: BoxFit.contain, gaplessPlayback: true);
  }
}
