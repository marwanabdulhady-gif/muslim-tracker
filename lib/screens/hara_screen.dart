import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../logic/ambience.dart';
import '../providers/door_provider.dart';
import '../providers/library_room_provider.dart' show hallOpenProvider;
import '../providers/mosque_provider.dart';
import '../theme/app_palette.dart';
import '../widgets/family/door_parts.dart';
import '../widgets/family/door_slips.dart';
import '../widgets/family/gathering_slips.dart';
import '../widgets/illustrations/coach.dart' show CoachMood;
import '../widgets/illustrations/room.dart';
import '../widgets/quran/halaqa_room.dart' show figureOfAvatar;
import '../widgets/room/ink_name.dart';
import '../widgets/room/room_door.dart';
import '../widgets/sky/page_scene.dart' show CoachWhole;
import 'clubs_screen.dart';
import 'mosque_screen.dart';

/// The small square outside the house: my mosque on one side, the clubs' board
/// on the other, and a mat in the middle where the club sits.
class HaraScreen extends ConsumerStatefulWidget {
  final String? at; // the club to sit with first
  final bool knock; // someone is at its door
  const HaraScreen({super.key, this.at, this.knock = false});

  static Route<void> _route(Widget page) => PageRouteBuilder<void>(
        settings: const RouteSettings(name: 'hara'),
        transitionDuration: const Duration(milliseconds: 480),
        pageBuilder: (_, __, ___) => page,
        transitionsBuilder: (_, a, __, child) => FadeTransition(opacity: CurvedAnimation(parent: a, curve: Curves.easeOut), child: child),
      );

  static Future<void> open(BuildContext context, {String? at, bool knock = false}) async {
    // where the eye is, so that a knock seen here isn't told twice
    final place = ProviderScope.containerOf(context, listen: false).read(hallOpenProvider.notifier);
    place.state = 'hara';
    await Navigator.of(context).push(_route(HaraScreen(at: at, knock: knock)));
    if (place.mounted) place.state = 'room';
  }

  /// The rules, asked from a gathering's own door. True once they agreed.
  static Future<bool> askRules(BuildContext context) async => await showSlip<bool>(context, (c) => RulesSlip(onAgreed: () => Navigator.pop(c, true), onShut: () => Navigator.pop(c, false))) ?? false;

  @override
  ConsumerState<HaraScreen> createState() => _HaraScreenState();
}

class _HaraScreenState extends ConsumerState<HaraScreen> {
  late String? _at = widget.at;
  late bool _knock = widget.knock;
  String? _person;
  bool _later = false; // the knock was left for later
  static const _lift = 46.0; // the mat stands clear of the door home

  @override
  Widget build(BuildContext context) {
    final w = DoorWords.of(context, ref), around = ref.watch(ambienceProvider), night = around.light.stars, hara = ref.watch(haraProvider);
    final inside = hara.stage == HaraStage.inside, clubs = hara.clubs;
    final club = clubs.where((c) => c.id == _at).firstOrNull ?? clubs.firstOrNull;
    final knocks = [for (final k in ref.watch(knocksProvider)) if (k.circle.kind == 'club' && (club == null || k.circle.id == club.id)) k];
    final person = club?.others.where((p) => p.userId == _person).firstOrNull;
    final knocking = knocks.isNotEmpty && (_knock || !_later) && person == null ? knocks.first : null;

    final Widget slip;
    if (hara.stage == HaraStage.loading) {
      slip = const Slip(middle: SizedBox(height: 90, child: Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: slipGreen)))));
    } else if (hara.stage == HaraStage.offline || hara.stage == HaraStage.away) {
      slip = Slip(head: w('hara'), says: w('doorOffline'), doing: [slipWord(w.l10n.get('refresh'), () => ref.read(haraProvider.notifier).load(), main: true)]);
    } else if (!inside) {
      slip = RulesSlip(onAgreed: () {}, onShut: () => Navigator.maybePop(context));
    } else if (hara.me.held) {
      slip = Slip(head: w('doorHeld'), says: w('doorHeldLine'));
    } else if (club == null) {
      slip = Slip(head: w('quietHead'), says: w('quietLine'), doing: [
        slipWord(w('quietClub'), () => ClubsScreen.open(context, write: true), main: true),
        slipWord(w('quietMosque'), _toMosque),
      ]);
    } else if (person != null) {
      slip = PersonSlip(key: ValueKey(person.userId), circle: club, person: person, onShut: () => setState(() => _person = null));
    } else if (knocking != null) {
      slip = KnockSlip(
        key: ValueKey(knocking.id),
        knock: knocking,
        onShut: () => mounted ? setState(() {
          _knock = false;
          _later = true;
        }) : null,
      );
    } else {
      slip = SittingSlip(circle: club, onPaper: () => ClubsScreen.open(context, at: club.id), onWho: () => showSlip<void>(context, (_) => PeopleSlip(club.id)));
    }

    // the back, the two sides, then the front seat for me
    final others = club?.others.take(3).toList() ?? const [];
    final sits = inside && hara.me.held == false;
    return Stack(children: [
      SceneOver(
        needs: sits ? 702 - _lift : 470,
        besideCorner: sits && club != null ? 642 - _lift : 0,
        least: sits ? 760 : 720,
        painter: (size) => HaraPainter(around: around, night: night, papers: hara.clubs.length.clamp(0, 4), rug: sits, lift: _lift),
        things: (shift) => [
          // under the people: a name beside a sign is the person's to touch
          if (inside && !hara.me.held) ...[
            _name(w('haraMosque'), const Offset(84, 440), _toMosque),
            _name(w('haraClubs'), const Offset(322, 466), () => ClubsScreen.open(context)),
          ],
          if (sits) ...[
            for (final (i, p) in others.indexed)
              () {
                final seat = HaraPainter.seats[const [3, 0, 2][i]] - const Offset(0, _lift), size = i == 0 ? 92.0 : 104.0;
                final (style, look) = figureOfAvatar(p.avatar, p.userId.hashCode + i);
                return Positioned(
                  left: seat.dx - size / 2,
                  top: seat.dy - size * 0.95,
                  child: GestureDetector(onTap: () => setState(() => _person = p.userId), child: CoachWhole(key: ValueKey(p.userId), style: style, look: look, mood: const [CoachMood.read, CoachMood.tea, CoachMood.calm][i], size: size, sits: true, room: true)),
                );
              }(),
            () {
              final seat = HaraPainter.seats[1] - const Offset(0, _lift);
              final (style, look) = figureOfAvatar(club?.me?.avatar ?? ref.watch(haraAvatarProvider), 1);
              return Positioned(left: seat.dx - 52, top: seat.dy - 99, child: IgnorePointer(child: CoachWhole(style: style, look: look, mood: CoachMood.tea, size: 104, sits: true, room: true)));
            }(),
            for (final (i, p) in others.indexed) NameTag(p.name, const [Offset(262, 516 - _lift), Offset(92, 630 - _lift), Offset(300, 630 - _lift)][i], onTap: () => setState(() => _person = p.userId)),
            if (club != null) NameTag(w.l10n.get('khatmaSeatYou'), const Offset(196, 676 - _lift)),
            if (club != null && club.others.length > 3) NameTag('+${w.n(club.others.length - 3)}', const Offset(338, 556 - _lift), onTap: () => showSlip<void>(context, (_) => PeopleSlip(club.id))),
          ],
        ],
        corner: person != null || !inside ? null : RoomDoor(label: w('haraHome'), onTap: () => Navigator.of(context).popUntil((r) => r.isFirst)),
        slip: AnimatedSwitcher(
          duration: const Duration(milliseconds: 240),
          layoutBuilder: (now, old) => Stack(alignment: Alignment.bottomCenter, children: [...old, if (now != null) now]),
          child: KeyedSubtree(key: ValueKey((hara.stage, hara.me.held, club?.id, person?.userId, knocking?.id)), child: slip),
        ),
      ),
    ]);
  }

  void _toMosque() {
    HapticFeedback.selectionClick();
    MosqueScreen.open(context, ref, MosqueCircle.mine);
  }

  Widget _name(String says, Offset at, VoidCallback onTap) => Positioned(
        left: at.dx - 80,
        top: at.dy - 24,
        width: 160,
        height: 48,
        child: Center(
          child: Semantics(
            button: true,
            label: says,
            excludeSemantics: true,
            child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: onTap, child: InkName(says)),
          ),
        ),
      );
}

/// What everyone agrees to before the first time out, once.
class RulesSlip extends ConsumerStatefulWidget {
  final VoidCallback onAgreed, onShut;
  const RulesSlip({super.key, required this.onAgreed, required this.onShut});
  @override
  ConsumerState<RulesSlip> createState() => _RulesSlipState();
}

class _RulesSlipState extends ConsumerState<RulesSlip> {
  bool _adult = false, _busy = false, _more = false, _ask = false;
  String? _wrong;

  Future<void> _go() async {
    if (_busy) return;
    if (!_adult) return setState(() => _ask = true); // only they can say it
    setState(() => _busy = true);
    final wrong = await ref.read(haraProvider.notifier).agree();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _wrong = wrong;
    });
    if (wrong == null) widget.onAgreed();
  }

  @override
  Widget build(BuildContext context) {
    final w = DoorWords.of(context, ref);
    return Slip(
      head: w('rulesHead'),
      middle: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const SizedBox(height: 4),
        for (final (icon, k) in const [
          (Icons.groups_2_outlined, 'rulesSides'),
          (Icons.place_outlined, 'rulesPublic'),
          (Icons.speaker_notes_off_outlined, 'rulesChat'),
          (Icons.flag_outlined, 'rulesReport'),
        ])
          SlipLine(icon, w(k)),
        Semantics(
          checked: _adult,
          child: SlipLine(_adult ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded, w('rulesTick'), color: _ask && !_adult ? slipRed : (_adult ? slipGreen : slipInk), onTap: () {
            HapticFeedback.selectionClick();
            setState(() => _adult = !_adult);
          }),
        ),
        if (_more) Padding(padding: const EdgeInsets.only(top: 4), child: Text(w('rulesSaved'), style: context.text.bodyMedium?.copyWith(color: slipSoft, height: 1.5))),
        if (_wrong != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(w('notNow'), textAlign: TextAlign.center, style: context.text.bodyMedium?.copyWith(color: slipRed))),
      ]),
      doing: [
        slipWord(w('rulesGo'), _go, main: _adult),
        slipWord(w('doorLater'), widget.onShut),
        if (!_more) slipWord(w('rulesMore'), () => setState(() => _more = true), small: true, color: const Color(0xFF6B4A2E)),
      ],
    );
  }
}
