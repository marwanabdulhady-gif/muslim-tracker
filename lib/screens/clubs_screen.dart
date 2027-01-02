import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../logic/ambience.dart';
import '../logic/door_link.dart';
import '../providers/door_provider.dart';
import '../services/gathering_paper.dart';
import '../theme/app_palette.dart';
import '../widgets/family/door_parts.dart';
import '../widgets/family/door_slips.dart';
import '../widgets/family/gathering_slips.dart';
import '../widgets/illustrations/base.dart';
import '../widgets/illustrations/room.dart';
import '../widgets/room/ink_name.dart';
import '../widgets/room/room_door.dart';
import '../widgets/sky/page_scene.dart' show RoomStill;

/// The clubs' board, close to: my own clubs' papers and a place for one more.
/// The area's own board isn't open, and nothing of it is asked of the server.
/// A sitting in my mosque keeps its paper here too, opened from there.
class ClubsScreen extends ConsumerStatefulWidget {
  final String? at; // the paper that's open
  final bool write, mosque; // writing a new one; in my mosque
  const ClubsScreen({super.key, this.at, this.write = false, this.mosque = false});

  static Future<void> open(BuildContext context, {String? at, bool write = false, bool mosque = false}) => Navigator.of(context).push(PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 380),
        pageBuilder: (_, __, ___) => ClubsScreen(at: at, write: write, mosque: mosque),
        transitionsBuilder: (_, a, __, child) => FadeTransition(opacity: CurvedAnimation(parent: a, curve: Curves.easeOut), child: child),
      ));

  @override
  ConsumerState<ClubsScreen> createState() => _ClubsScreenState();
}

class _ClubsScreenState extends ConsumerState<ClubsScreen> {
  late String? _at = widget.at;
  late bool _write = widget.write;
  bool _change = false;

  /// From a paper back to the board; from the one that was asked for, back out.
  void _back() {
    if (_change) return setState(() => _change = false);
    if ((_at ?? '') != (widget.at ?? '') || _write != widget.write) {
      return setState(() {
        _at = widget.at;
        _write = widget.write;
      });
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final w = DoorWords.of(context, ref), night = ref.watch(ambienceProvider).light.stars, hara = ref.watch(haraProvider), media = MediaQuery.of(context), size = media.size;
    final c = _at == null ? null : hara.of(_at!), mosque = c?.mosque ?? widget.mosque;
    // a paper that was left, or taken down, isn't on the board any more
    if (_at != null && c == null && hara.stage == HaraStage.inside) WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? (widget.at == _at ? Navigator.of(context).maybePop() : setState(() => _at = null)) : null);
    final onBoard = night > 0.4 ? const Color(0xFFF1E2C2) : const Color(0xFF5C4630);
    const papers = [Color(0xFFFFFAEC), Color(0xFFF1F4E4), Color(0xFFFBE9DA)];
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (popped, _) => popped ? null : _back(),
      child: Scaffold(
        backgroundColor: const Color(0xFFD9A06C),
        body: Stack(children: [
          Positioned(left: 0, top: 0, width: size.width, height: size.height, child: RoomStill(size: size, scale: media.devicePixelRatio.clamp(1.0, 3.0), painter: BoardPainter(night: night))),
          Positioned.fill(
            left: 26,
            right: 26,
            top: 106,
            bottom: 126,
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(8, 8, 8, 20 + media.viewInsets.bottom),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    if (!_write && c == null) Align(alignment: AlignmentDirectional.centerStart, child: InkName(w(mosque ? 'haraMosque' : 'haraClubs'))),
                    const SizedBox(height: 14),
                    if (_write || _change && c != null)
                      PinnedPaper(
                        padding: const EdgeInsets.fromLTRB(20, 24, 20, 14),
                        child: WritePaper(
                          key: ValueKey(_change),
                          mosque: mosque,
                          was: _change ? c : null,
                          onDone: (id) {
                            if (_change) return setState(() => _change = false);
                            if (id == null) return widget.write ? Navigator.of(context).pop() : setState(() => _write = false);
                            setState(() {
                              _write = false;
                              _at = id;
                            });
                          },
                        ),
                      )
                    else if (c != null)
                      _Paper(circle: c, onChange: () => setState(() => _change = true))
                    else ...[
                      for (final (i, club) in hara.clubs.indexed) ...[
                        _Small(circle: club, paper: papers[i % 3], turn: const [-0.014, 0.012, -0.008][i % 3], onTap: () => setState(() => _at = club.id)),
                        const SizedBox(height: 16),
                      ],
                      if (!hara.me.held) FreePlace(w('quietClub'), w('clubAbout'), night: night > 0.4, onTap: () => setState(() => _write = true)),
                      const SizedBox(height: 14),
                      Text(w('boardMine'), textAlign: TextAlign.center, style: context.text.bodyMedium?.copyWith(color: onBoard, height: 1.5)),
                      if (hara.hidden.isNotEmpty)
                        Center(child: slipWord(w('hiddenList', {'n': w.n(hara.hidden.length)}), () => showSlip<void>(context, (_) => const HiddenSlip()), small: true, color: onBoard)),
                    ],
                  ]),
                ),
              ),
            ),
          ),
          Positioned(
            right: 26,
            bottom: media.padding.bottom + 12,
            child: RoomDoor(
              label: w(mosque ? 'haraMosque' : 'haraDoor'),
              onTap: () => Navigator.of(context).pop(),
            ),
          ),
        ]),
      ),
    );
  }
}

/// One of my clubs, on the board.
class _Small extends ConsumerWidget {
  final HaraCircle circle;
  final Color paper;
  final double turn;
  final VoidCallback onTap;
  const _Small({required this.circle, required this.paper, required this.turn, required this.onTap});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final w = DoorWords.of(context, ref), g = circle.about, line = context.text.bodyMedium?.copyWith(color: slipSoft, height: 1.5);
    return PinnedPaper(
      paper: paper,
      turn: turn,
      onTap: onTap,
      child: Row(children: [
        PaperArt(g.what, size: 70),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(circle.group.name, style: context.text.titleLarge?.copyWith(color: slipInk, height: 1.3)),
            Text(w('whenLine', {'day': w.day(g), 'time': w.time(g)}), style: line),
            Text(g.place, style: line),
            Text(w('paperTaken', {'n': w.n(circle.people.length), 'of': w.n(g.places)}), style: line?.copyWith(color: slipGreen, fontWeight: FontWeight.w700)),
          ]),
        ),
      ]),
    );
  }
}

/// A drawing in the paper's own ink, by day and by night.
class PaperArt extends StatelessWidget {
  final String what;
  final double size;
  const PaperArt(this.what, {super.key, this.size = 74});
  @override
  Widget build(BuildContext context) {
    final (paint, accent) = gatheringArt(what);
    return ExcludeSemantics(child: CustomPaint(size: Size.square(size), painter: _Art(paint, accent)));
  }
}

class _Art extends CustomPainter {
  final IlloPainterFn art;
  final Color accent;
  const _Art(this.art, this.accent);
  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..scale(size.width / 100); // they are all drawn 100 wide
    art(canvas, const Size.square(100), 0.6, 0, IlloColors(ink: slipInk, accent: accent, paper: const Color(0xFFFFFBF2), soft: accent.withValues(alpha: 0.16)));
    canvas.restore();
  }
  @override
  bool shouldRepaint(_Art old) => old.art != art || old.accent != accent;
}

/// A paper close to: what it is, its code, and what can be done with it.
class _Paper extends ConsumerStatefulWidget {
  final HaraCircle circle;
  final VoidCallback onChange;
  const _Paper({required this.circle, required this.onChange});
  @override
  ConsumerState<_Paper> createState() => _PaperState();
}

class _PaperState extends ConsumerState<_Paper> {
  bool _busy = false;

  /// The paper's own link. It is made when it's first needed, and kept on this
  /// phone: the server keeps only its fingerprint.
  Future<String?> _link() async {
    final c = widget.circle, kept = PaperLink.of(c.id);
    if (kept != null) return kept;
    setState(() => _busy = true);
    try {
      final made = await ref.read(doorsBackendProvider).link(c.id, many: true);
      await PaperLink.keep(c.id, made.code);
      return made.code;
    } catch (_) {
      if (mounted) sayBelow(context, DoorWords.read(context, ref)('notNow'));
      return null;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _send() async {
    final code = await _link();
    if (code == null || !mounted) return;
    final w = DoorWords.read(context, ref), name = widget.circle.group.name;
    await SharePlus.instance.share(ShareParams(text: inviteHost.isEmpty ? w('inviteMessageGathering', {'name': name, 'code': code}) : w('linkMessageGathering', {'name': name, 'link': doorLink(code)})));
  }

  Future<void> _print() async {
    final code = await _link();
    if (code == null || !mounted) return;
    await printGathering(context, DoorWords.read(context, ref), widget.circle, doorLink(code));
  }

  Future<void> _close() async {
    try {
      await ref.read(doorsBackendProvider).closeLinks(widget.circle.id);
      await PaperLink.drop(widget.circle.id);
      if (mounted) {
        setState(() {});
        sayBelow(context, DoorWords.read(context, ref)('paperClosed'));
      }
    } catch (_) {
      if (mounted) sayBelow(context, DoorWords.read(context, ref)('notNow'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final w = DoorWords.of(context, ref), c = widget.circle, g = c.about, code = PaperLink.of(c.id), night = ref.watch(ambienceProvider).light.stars > 0.4, small = night ? const Color(0xFFF1E2C2) : const Color(0xFF6B4A2E), main = night ? const Color(0xFFCBEBD8) : slipGreen;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      PinnedPaper(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (c.iKeep && code != null && inviteHost.isNotEmpty) ...[
            Text(c.group.name, textAlign: TextAlign.center, style: context.text.headlineSmall?.copyWith(color: slipInk, height: 1.3)),
            Text('${w.when(g)}، ${g.place}'.replaceAll('،', w.l10n.isRtl ? '،' : ','), textAlign: TextAlign.center, style: context.text.bodyMedium?.copyWith(color: slipSoft, height: 1.5)),
            const SizedBox(height: 12),
            Center(child: InkQr(doorLink(code), size: 186)),
            const SizedBox(height: 10),
            Text(w('paperRead'), textAlign: TextAlign.center, style: context.text.titleMedium?.copyWith(color: slipInk, fontWeight: FontWeight.w700)),
            Text(w('paperLong'), textAlign: TextAlign.center, style: context.text.bodySmall?.copyWith(color: slipSoft, height: 1.5)),
          ] else ...[
            Center(child: PaperArt(g.what, size: 104)),
            const SizedBox(height: 8),
            Text(c.group.name, style: context.text.headlineSmall?.copyWith(color: slipInk, height: 1.3)),
            if (g.about.isNotEmpty) Text(g.about, style: context.text.bodyMedium?.copyWith(color: slipSoft, height: 1.55)),
            const SizedBox(height: 6),
            SlipLine(Icons.schedule_rounded, w.when(g)),
            SlipLine(Icons.place_outlined, g.place),
            const SizedBox(height: 4),
            PlacesRow(c.people.length, of: g.places),
            if (c.iKeep && code != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(w('paperLong'), style: context.text.bodySmall?.copyWith(color: slipSoft, height: 1.5))),
          ],
        ]),
      ),
      const SizedBox(height: 8),
      if (_busy) const SizedBox(height: 46, child: Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: slipGreen)))),
      if (!_busy)
        Wrap(alignment: WrapAlignment.center, spacing: 12, children: [
          if (c.iKeep) ...[
            slipWord(w('paperSend'), _send, main: true, color: main),
            if (inviteHost.isNotEmpty) slipWord(w('paperPrint'), _print, color: main),
          ] else
            slipWord(w('paperOne'), () => showSlip<void>(context, (s) => InviteSlip(circle: c.group, iKeep: false, keeper: _keeper(c), onClose: () => Navigator.maybePop(s))), main: true, color: main),
        ]),
      Wrap(alignment: WrapAlignment.center, spacing: 12, children: [
        slipWord(w('whoIsHere'), () => showSlip<void>(context, (_) => PeopleSlip(c.id)), small: true, color: small),
        if (c.iKeep) slipWord(w('paperChange'), widget.onChange, small: true, color: small),
        if (c.iKeep && code != null) slipWord(w('paperClose'), _close, small: true, color: small),
        if (c.mosque) slipWord(w('mineAnother'), () => ClubsScreen.open(context, write: true, mosque: true), small: true, color: small),
        slipWord(w('paperLeave'), () => leaveGathering(context, ref, c), small: true, color: small),
      ]),
    ]);
  }

  String _keeper(HaraCircle c) => (c.people.where((p) => p.userId == c.group.createdBy).firstOrNull ?? c.people.firstOrNull)?.name ?? '';
}
