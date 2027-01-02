import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/docs/house.dart';
import '../../data/family/family.dart';
import '../../l10n/app_localizations.dart';
import '../../logic/ambience.dart';
import '../../providers/companion_provider.dart' show speaksToHerProvider;
import '../../providers/majlis_provider.dart';
import '../../theme/app_palette.dart';
import '../family/door_parts.dart' show DoorWords;
import '../family/door_slips.dart';
import '../family/family_widgets.dart' show cheerSheet;
import '../illustrations/figures.dart';
import '../illustrations/room.dart';
import '../sky/page_scene.dart' show CoachWhole, RoomStill;
import 'notebook.dart' show InkWord;

/// The sitting room and those in it, in the room's own measure.
class MajlisRoom extends ConsumerWidget {
  final Ambience around;
  final double dots;
  const MajlisRoom({super.key, required this.around, required this.dots});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final m = ref.watch(majlisProvider), night = around.light.stars;
    return Stack(clipBehavior: Clip.none, children: [
      Positioned.fill(
        child: RoomStill(
          scale: (1.7 * dots).clamp(2.0, 5.0),
          painter: MajlisPainter(
            around: around,
            taken: [for (final s in m.seats) s != null],
            khatmas: m.khatmas,
            next: m.next,
            cup: m.tea != null,
            letter: m.letter != null,
            mine: ref.watch(majlisTouchProvider.select((t) => t.left)),
          ),
        ),
      ),
      Positioned(
        left: -roomSize.width,
        top: -roomSize.height,
        width: roomSize.width * 3,
        height: roomSize.height * 3,
        child: IgnorePointer(child: RoomStill(size: roomSize * 3, scale: dots.clamp(1.0, 2.0), painter: MajlisBeyond(night, around.look))),
      ),
      Positioned.fromRect(rect: MajlisLamp.place, child: IgnorePointer(child: RoomStill(size: MajlisLamp.place.size, scale: (1.7 * dots).clamp(2.0, 5.0), painter: MajlisLamp(night)))),
      for (final (i, who) in m.seats.indexed)
        if (who != null)
          () {
            final size = who.style == FigureStyle.kid ? 76.0 : 98.0, at = MajlisPlaces.seats[i];
            return Positioned(
              left: at.dx - size / 2,
              top: at.dy - size * 0.95,
              child: CoachWhole(key: ValueKey(who.id), style: who.style, look: who.look, mood: who.mood, size: size, sits: true, room: true),
            );
          }(),
    ]);
  }
}

/// A slip of paper over the sitting room's floor: what was left, what to
/// leave, or what's on the wall.
class MajlisSlipCard extends ConsumerWidget {
  final VoidCallback onFamily, onMosque; // to the family's page, and to the khatma's circle
  const MajlisSlipCard({super.key, required this.onFamily, required this.onMosque});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context), her = ref.watch(speaksToHerProvider), m = ref.watch(majlisProvider), t = ref.watch(majlisTouchProvider), f = ref.watch(familyProvider);
    if (t.slip == MajlisSlip.none) return const SizedBox.shrink();
    void to(MajlisTouch next) => ref.read(majlisTouchProvider.notifier).state = next;
    void shut({bool left = false}) {
      if (t.slip == MajlisSlip.wall) ref.read(houseProvider.notifier).sawKhatmas(m.khatmas);
      to(MajlisTouch(left: t.left || left));
    }

    String say(String key, [String name = '']) => l10n.fmt(key, {'name': name}, her: her);
    const ink = Color(0xFF2A3350), green = Color(0xFF2F6B55);
    final title = context.text.titleLarge?.copyWith(color: ink, height: 1.3), body = context.text.bodyMedium?.copyWith(color: const Color(0xFF5C5140), height: 1.45);
    Widget word(String s, VoidCallback tap, {bool main = false}) => InkWord(s, on: main, color: green, patch: main ? const Color(0xFF6BAA8A) : const Color(0xFFE9A93C), onTap: tap);
    if (t.slip == MajlisSlip.invite && f.family != null) return InviteSlip(circle: f.family!, iKeep: f.iKeep, keeper: f.nameOf(f.keeper ?? ''), onClose: shut);
    if (t.slip == MajlisSlip.knock && m.knock != null) return KnockSlip(key: ValueKey(m.knock!.id), knock: m.knock!, onShut: shut, onCameIn: (who) => to(MajlisTouch(slip: MajlisSlip.came, to: who.userId, left: t.left)));
    final others = f.members.where((o) => o.userId != f.myId).toList(), one = others.length == 1 ? others.first : others.where((o) => o.userId == t.to).firstOrNull;

    Future<void> tea(FamilyMember who) async {
      HapticFeedback.lightImpact();
      shut(left: true);
      final messenger = ScaffoldMessenger.of(context);
      final error = await ref.read(familyProvider.notifier).cheer(who.userId, teaEmoji, say('majTeaWords'));
      if (error != null) {
        ref.read(majlisTouchProvider.notifier).state = const MajlisTouch();
        messenger.showSnackBar(SnackBar(content: Text(l10n.get('familyOffline'))));
      }
    }

    void taken(Cheer c) => unawaited(ref.read(familyProvider.notifier).seen(c.id));
    FamilyMember? from(Cheer c) => others.where((o) => o.userId == c.fromUser).firstOrNull;
    final (String head, String? says, List<Widget> doing) = switch (t.slip) {
      MajlisSlip.tea when m.tea != null => (
          say('majTea', m.teaFrom),
          m.tea!.message,
          [
            word(say('majTeaTake'), () {
              taken(m.tea!);
              shut();
            }, main: true),
            if (from(m.tea!) case final who?)
              word(say('majTeaBack', who.name), () {
                taken(m.tea!);
                tea(who);
              }),
          ]
        ),
      MajlisSlip.letter when m.letter != null => (
          say('majLetter', m.letterFrom),
          '${m.letter!.emoji}  ${m.letter!.message}',
          [
            word(say('majLetterTake'), () {
              taken(m.letter!);
              shut();
            }, main: true),
            if (from(m.letter!) case final who?)
              word(say('majLetterBack'), () {
                taken(m.letter!);
                shut();
                cheerSheet(context, ref, 'family', who);
              }),
          ]
        ),
      MajlisSlip.leave when others.isNotEmpty && one == null => (say('majLeaveWho'), null, [
          for (final o in others) word(o.name, () => to(MajlisTouch(slip: MajlisSlip.leave, to: o.userId, left: t.left))),
          word(l10n.get('inviteTitle', her: her), () => to(MajlisTouch(slip: MajlisSlip.invite, left: t.left)), main: true),
        ]),
      MajlisSlip.leave when one != null => (
          say('majLeave', one.name),
          say('majLeaveLine'),
          [
            word(say('majLeaveTea'), () => tea(one), main: true),
            word(say('majLeaveWord'), () {
              shut();
              cheerSheet(context, ref, 'family', one);
            }),
            word(l10n.get('inviteTitle', her: her), () => to(MajlisTouch(slip: MajlisSlip.invite, left: t.left))),
          ]
        ),
      // just let in: the first thing between you is a glass of tea or a word
      MajlisSlip.came when others.any((o) => o.userId == t.to) => () {
          final who = others.firstWhere((o) => o.userId == t.to), w = DoorWords(l10n, her);
          return (
            w.about('cameIn', who.avatar, {'name': who.name}),
            w('cameInLine'),
            [
              word(w.about('cameTea', who.avatar), () => tea(who), main: true),
              word(w.about('cameWord', who.avatar), () {
                shut();
                cheerSheet(context, ref, 'family', who);
              }),
            ]
          );
        }(),
      MajlisSlip.wall => (
          say('majWall'),
          m.khatmas == 0 ? say('majWallFirst') : say(m.fresh ? 'majWallNew' : 'majWallLine'),
          [
            word(say('majWallSit'), () {
              shut();
              onMosque();
            }, main: true)
          ]
        ),
      MajlisSlip.me => (say('majMe'), say('majMeLine'), [word(say(ref.watch(houseProvider).seen ? 'majMeOff' : 'majMeOn'), () {
          ref.read(houseProvider.notifier).beSeen(!ref.read(houseProvider).seen);
          shut();
        }, main: true)]),
      // nobody to sit with yet
      _ => (say('majStart'), say('majStartLine'), [word(say('majStartGo'), () {
          shut();
          onFamily();
        }, main: true)]),
    };
    return Semantics(
      container: true,
      child: CustomPaint(
        painter: const SlipPaper(),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 14),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(child: Text(head, style: title)),
              Semantics(
                button: true,
                label: l10n.get('close'),
                child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: shut, child: const SizedBox(width: 44, height: 40, child: Icon(Icons.close_rounded, size: 20, color: Color(0xFF8A7A62)))),
              ),
            ]),
            if (says != null && says.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: Text(says, style: body)),
            const SizedBox(height: 8),
            Wrap(spacing: 14, runSpacing: 4, alignment: WrapAlignment.center, children: doing),
          ]),
        ),
      ),
    );
  }
}

/// A slip of cream paper, by day and by night.
class SlipPaper extends CustomPainter {
  const SlipPaper();
  @override
  void paint(Canvas canvas, Size s) {
    final p = Path()
      ..moveTo(10, 3)
      ..quadraticBezierTo(s.width / 2, -2, s.width - 9, 4)
      ..quadraticBezierTo(s.width, 5, s.width - 1, 15)
      ..quadraticBezierTo(s.width - 4, s.height / 2, s.width - 1, s.height - 13)
      ..quadraticBezierTo(s.width - 1, s.height - 2, s.width - 12, s.height - 2)
      ..quadraticBezierTo(s.width / 2, s.height + 1, 12, s.height - 3)
      ..quadraticBezierTo(1, s.height - 3, 2, s.height - 14)
      ..quadraticBezierTo(5, s.height / 2, 1, 14)
      ..quadraticBezierTo(0, 4, 10, 3)
      ..close();
    canvas
      ..drawPath(p.shift(const Offset(0, 4)), Paint()
        ..color = const Color(0x40352A20)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6))
      ..drawPath(p, Paint()..color = const Color(0xFFFFFAEC))
      ..drawPath(p, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.7
        ..color = const Color(0xFF8A6A4E));
  }

  @override
  bool shouldRepaint(SlipPaper old) => false;
}

