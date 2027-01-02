import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/docs/kid_room.dart';
import '../data/docs/relatives.dart';
import '../data/home_words.dart';
import '../l10n/app_localizations.dart';
import '../logic/ambience.dart';
import '../logic/companion.dart' show Say;
import '../logic/kid_age.dart';
import '../logic/prayer_schedule.dart' show timeProvider;
import '../models/user_role.dart';
import '../providers/app_providers.dart';
import '../providers/companion_provider.dart';
import '../services/paper_sounds.dart';
import '../theme/app_palette.dart';
import '../widgets/family/door_parts.dart' show Slip, slipWord;
import '../widgets/family/face_round.dart';
import '../widgets/family/grown_door.dart';
import '../widgets/illustrations/coach.dart' show CoachMood;
import '../widgets/illustrations/room.dart' show FacesWallPainter;
import '../widgets/kid/kid_room_art.dart' show kidOwn;
import '../widgets/quran/halaqa.dart' show arabicOr;
import '../widgets/room/notebook.dart' show InkWord;
import '../widgets/sky/page_scene.dart' show RoomStill;
import '../widgets/ui/motion.dart';
import 'home_shell.dart' show littleCardsProvider;
import 'kid_timetable_screen.dart';
import 'room_home.dart' show dayListProvider;
import 'settings_screen.dart';
import '../providers/looks_provider.dart';

/// What the parent keeps about the child: how old they are, how a girl looks,
/// who they are in the family, and the number on the grown-ups' door.
class KeeperScreen extends ConsumerStatefulWidget {
  const KeeperScreen({super.key});

  /// Through the grown-ups' door, when it's in a child's hands.
  static Future<void> open(BuildContext context, WidgetRef ref) async {
    if (!await askGrown(context, ref) || !context.mounted) return;
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const KeeperScreen()));
  }

  @override
  ConsumerState<KeeperScreen> createState() => _KeeperScreenState();
}

class _KeeperScreenState extends ConsumerState<KeeperScreen> {
  String? _first, _typed; // a number being set
  bool _differs = false;

  bool get _her => ref.read(speaksToHerProvider);
  String _w(Say s) => s.of(ref.read(localeProvider).languageCode, her: _her);

  void _keep(void Function(KidRoomNotifier n) what) {
    HapticFeedback.selectionClick();
    PaperSounds.play(PaperSound.check);
    final n = ref.read(kidRoomProvider.notifier);
    what(n);
    // said by the parent on their own page: these are their people
    if (ref.read(userRoleProvider) != UserRole.child && ref.read(kidRoomProvider).mothers != _her) n.setMothers(_her);
  }

  void _digit(String d) {
    HapticFeedback.selectionClick();
    final typed = d == '<' ? (_typed!.isEmpty ? '' : _typed!.substring(0, _typed!.length - 1)) : _typed! + d;
    setState(() {
      _typed = typed;
      _differs = false;
      if (typed.length < 4) return;
      if (_first == null) {
        _first = typed;
        _typed = '';
      } else if (_first == typed) {
        GrownCode.set(typed);
        PaperSounds.play(PaperSound.check);
        _first = _typed = null;
      } else {
        _first = null;
        _typed = '';
        _differs = true;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(speaksToHerProvider);
    final room = ref.watch(kidRoomProvider), lang = ref.watch(localeProvider).languageCode, l10n = AppLocalizations.of(context), now = ref.watch(timeProvider), night = ref.watch(ambienceProvider).light.stars, role = ref.watch(userRoleProvider);
    final people = ref.watch(relativesProvider).people, kids = [for (final p in people) if (p.relation == 'child' && !p.passedAway) p];
    final years = room.born == null ? null : yearsOn(room.born!, now), age = years == null ? null : KidAge.of(years), girl = room.girl ?? false, child = role == UserRole.child;
    final media = MediaQuery.of(context), name = people.where((p) => p.id == room.who).firstOrNull?.name.trim() ?? '';
    final user = ref.watch(authServiceProvider).currentUser;
    Widget pick(String s, bool on, VoidCallback tap, {Key? key}) => InkWord(s, key: key, on: on, color: const Color(0xFF2A3350), patch: const Color(0xFF6BAA8A), onTap: tap);
    Widget picks(List<Widget> w) => Padding(padding: const EdgeInsets.only(top: 2), child: Wrap(alignment: WrapAlignment.center, spacing: 8, children: w));

    return Scaffold(
      backgroundColor: const Color(0xFFE9C38E),
      body: Stack(fit: StackFit.expand, children: [
        Positioned.fill(child: LayoutBuilder(builder: (c, box) => RoomStill(size: box.biggest, scale: media.devicePixelRatio.clamp(1.0, 3.0), painter: FacesWallPainter(night: night)))),
        SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(14, media.padding.top + 30, 14, 24 + media.padding.bottom),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Center(child: FaceRound(ref.watch(kidWearsProvider), her: girl, size: 116, ring: const Color(0xFFB4463A), light: const Color(0xFFFFE9A6), mood: CoachMood.wave, seed: 0.35)),
                const SizedBox(height: 4),
                Text(name.isEmpty ? _w(keeperTitle) : name, textAlign: TextAlign.center, style: context.text.headlineMedium?.copyWith(color: const Color(0xFF2A3350), fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Slip(
                  head: _w(room.girl == null ? keeperHowPlain : (girl ? keeperHowHer : keeperHow)),
                  middle: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    picks([for (var y = youngest; y <= oldest; y++) pick(arabicOr(l10n, y), years == y, () => _keep((n) => n.setBorn(bornFor(y, now))), key: ValueKey('age $y'))]),
                    const SizedBox(height: 4),
                    Text(
                      age == null ? _w(ageNone) : '${(girl ? ageSaysHer : ageSays)[age]!.of(lang)}\n${_w(bornIn).replaceAll('{y}', arabicOr(l10n, room.born!))}',
                      textAlign: TextAlign.center,
                      style: context.text.bodyLarge?.copyWith(color: const Color(0xFF5C5140), height: 1.5),
                    ),
                  ]),
                  doing: [if (age != null) slipWord(_w(ageClear), () => _keep((n) => n.setBorn(null)), small: true)],
                ),
                const SizedBox(height: 12),
                Slip(
                  head: _w(keeperWhose),
                  middle: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    picks([pick(_w(aBoy), room.girl == false, () => _keep((n) => n.setGirl(false))), pick(_w(aGirl), girl, () => _keep((n) => n.setGirl(true)))]),
                    if (girl) ...[
                      const SizedBox(height: 6),
                      Text(_w(keeperHair), style: context.text.titleMedium?.copyWith(color: const Color(0xFF2A3350))),
                      const SizedBox(height: 6),
                      Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                        for (final plaits in const [false, true])
                          Expanded(child: Semantics(
                            button: true,
                            selected: room.plaits == plaits,
                            label: _w(plaits ? hairPlaits : hairScarf),
                            excludeSemantics: true,
                            child: TapScale(
                              key: ValueKey('plaits $plaits'),
                              onTap: () => _keep((n) => n.setPlaits(plaits)),
                              child: Column(children: [
                                FaceRound(kidOwn(room, plaits: plaits, teen: age == KidAge.teen), her: true, size: 92, ring: room.plaits == plaits ? const Color(0xFF3F8A82) : const Color(0xFFD9BE94), light: room.plaits == plaits ? const Color(0xFFDDEFE6) : const Color(0xFFFFF6E0)),
                                Text(_w(plaits ? hairPlaits : hairScarf), style: context.text.titleMedium?.copyWith(color: const Color(0xFF2A3350), fontWeight: room.plaits == plaits ? FontWeight.w800 : FontWeight.w500)),
                              ]),
                            ),
                          )),
                      ]),
                    ],
                  ]),
                ),
                if (people.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Slip(
                    head: _w(girl ? keeperWhoHer : keeperWho),
                    middle: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      picks([
                        for (final k in kids) pick(k.name, room.who == k.id, () => _keep((n) => n.setWho(k.id))),
                        pick(_w(whoNone), kids.every((k) => k.id != room.who), () => _keep((n) => n.setWho(''))),
                      ]),
                      if (child) ...[
                        const SizedBox(height: 4),
                        Text(_w(keeperSide), style: context.text.titleMedium?.copyWith(color: const Color(0xFF2A3350))),
                        picks([pick(_w(sideDad), !(room.mothers ?? false), () => _keep((n) => n.setMothers(false))), pick(_w(sideMum), room.mothers ?? false, () => _keep((n) => n.setMothers(true)))]),
                      ],
                    ]),
                  ),
                ],
                if (age != null) ...[
                  const SizedBox(height: 12),
                  Slip(
                    head: _w(keeperCode),
                    says: _typed != null ? (_differs ? _w(codeDiffers) : _w(_first == null ? codeNew : codeAgain)) : _w(GrownCode.on ? codeOn : codeOff),
                    middle: _typed == null ? null : DigitPad(typed: _typed!, of: 4, hidden: true, onKey: _digit),
                    doing: [
                      // without an account there would be no way in for a forgotten one
                      if (_typed == null && !GrownCode.on && user != null) slipWord(_w(codeSet), () => setState(() => _typed = ''), main: true),
                      if (_typed == null && GrownCode.on) slipWord(_w(codeDrop), () => setState(() => GrownCode.set(null))),
                      if (_typed != null) slipWord(l10n.get('cancel'), () => setState(() => _first = _typed = null)),
                    ],
                  ),
                ],
                if (child) ...[
                  const SizedBox(height: 10),
                  Wrap(alignment: WrapAlignment.center, spacing: 16, children: [
                    if (age == KidAge.little) ...[
                      InkWord(_w(keeperCards), color: const Color(0xFF2A3350), onTap: () {
                        ref.read(littleCardsProvider.notifier).state = true;
                        ref.read(dayListProvider.notifier).state = true;
                        Navigator.of(context).pop();
                      }),
                      InkWord(_w(timetable), color: const Color(0xFF2A3350), onTap: () => KidTimetableScreen.open(context)),
                    ],
                    InkWord(_w(keeperAll), color: const Color(0xFF2A3350), onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => Scaffold(backgroundColor: context.palette.paper, body: const SettingsScreen(grown: true))))),
                    InkWord(_w(keeperSwap), color: const Color(0xFF2A3350), onTap: () {
                      Navigator.of(context).popUntil((r) => r.isFirst);
                      ref.read(userRoleProvider.notifier).backToGrown(her: room.mothers ?? false);
                    }),
                  ]),
                ],
              ]),
            ),
          ),
        ),
        PositionedDirectional(top: media.padding.top + 20, start: 4, child: IconButton(tooltip: MaterialLocalizations.of(context).backButtonTooltip, icon: const Icon(Icons.arrow_back_rounded, color: Color(0xFF6B4A2E)), onPressed: () => Navigator.of(context).maybePop())),
      ]),
    );
  }
}
