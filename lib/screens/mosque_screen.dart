import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/docs/house.dart';
import '../data/family/family.dart';
import '../data/halaqa.dart';
import '../l10n/app_localizations.dart';
import '../logic/khatma.dart' show juzStartPage;
import '../logic/prayer_schedule.dart' show timeProvider;
import '../providers/companion_provider.dart' show speaksToHerProvider;
import '../providers/mosque_provider.dart';
import '../theme/app_palette.dart';
import '../widgets/family/khatma_circle.dart';
import '../widgets/illustrations/room.dart' show Mosque;
import '../widgets/quran/flag_picker.dart';
import '../widgets/quran/halaqa.dart' show arabicOr;
import '../widgets/quran/halaqa_room.dart';
import '../widgets/quran/together_buttons.dart' show showKhatmaWithLovedOnes;
import '../widgets/room/majlis.dart' show SlipPaper;
import '../widgets/room/notebook.dart' show InkWord;
import '../widgets/room/room_door.dart';
import '../providers/door_provider.dart';
import '../widgets/family/door_parts.dart';
import '../widgets/family/door_slips.dart';
import '../widgets/family/gathering_slips.dart';
import 'clubs_screen.dart';
import 'hara_screen.dart';
import 'mushaf_screen.dart';

/// The circle, sitting in a mosque: the family's khatma, or those reading the
/// same page anywhere.
class MosqueScreen extends ConsumerStatefulWidget {
  const MosqueScreen({super.key});

  static Future<void> open(BuildContext context, WidgetRef ref, MosqueCircle circle) {
    ref.read(mosqueCircleProvider.notifier).state = circle;
    return Navigator.of(context).push(PageRouteBuilder<void>(
      transitionDuration: const Duration(milliseconds: 480),
      pageBuilder: (_, __, ___) => const MosqueScreen(),
      transitionsBuilder: (_, a, __, child) => FadeTransition(opacity: CurvedAnimation(parent: a, curve: Curves.easeOut), child: child),
    ));
  }

  @override
  ConsumerState<MosqueScreen> createState() => _MosqueScreenState();
}

class _MosqueScreenState extends ConsumerState<MosqueScreen> {
  late final _halaqa = ref.read(halaqaProvider.notifier);

  /// Sitting in the world's circle is being on the page you stopped at.
  void _sit(MosqueCircle on) => _halaqa.on(on == MosqueCircle.world ? MushafScreen.lastPage : 0);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? _sit(ref.read(mosqueCircleProvider)) : null);
  }

  @override
  void dispose() {
    if (_halaqa.mounted) _halaqa.on(0);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(mosqueCircleProvider, (_, on) => _sit(on));
    final on = ref.watch(mosqueCircleProvider), mosque = ref.watch(mosqueProvider), hour = ref.watch(timeProvider).hour;
    final media = MediaQuery.of(context), size = media.size;
    final family = ref.watch(familyProvider), count = ref.watch(halaqaProvider) ?? const HalaqaCount();
    // the slip stands taller in large text, and the circle sits above it
    final slip = 232 * (media.textScaler.scale(16) / 16).clamp(1.0, 1.5);
    final Widget circle = on == MosqueCircle.family
        ? KhatmaCircle(state: family, hour: hour)
        : on == MosqueCircle.mine
        ? _MineCircle(hour: hour)
        : HalaqaWorldScene(here: count.here, elsewhere: count.everywhere, countries: count.countries, mine: halaqaCountry, width: size.width, hour: hour);
    return Scaffold(
      backgroundColor: const Color(0xFF3B2A22),
      body: Stack(children: [
        Positioned.fill(
          child: HalaqaSetting(
            mosque: mosque,
            size: size,
            middle: (size.height - slip) * (on == MosqueCircle.mine ? (media.textScaler.scale(16) > 17.5 ? 0.48 : 0.6) : 0.66),
            child: AnimatedSwitcher(duration: const Duration(milliseconds: 420), child: KeyedSubtree(key: ValueKey((on, mosque)), child: circle)),
          ),
        ),
        Positioned(
          left: 14,
          right: 14,
          bottom: media.padding.bottom + 12,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Padding(padding: EdgeInsets.only(right: 12), child: Align(alignment: Alignment.centerRight, child: RoomDoorHome())),
                AnimatedSize(duration: const Duration(milliseconds: 260), curve: Curves.easeOut, alignment: Alignment.bottomCenter, child: const _MosqueSlip()),
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}

/// The slip of paper on the carpet: who you sit with, one thing to do, and
/// which mosque this is.
class _MosqueSlip extends ConsumerStatefulWidget {
  const _MosqueSlip();
  @override
  ConsumerState<_MosqueSlip> createState() => _MosqueSlipState();
}

class _MosqueSlipState extends ConsumerState<_MosqueSlip> {
  static const ink = Color(0xFF2A3350), green = Color(0xFF2F6B55);

  /// Who you sit with. My own mosque is there only once the square is.
  Widget _tabs(BuildContext context, AppLocalizations l10n, MosqueCircle on, bool mine) => Wrap(alignment: WrapAlignment.spaceEvenly, children: [
            for (final (k, w) in [(MosqueCircle.family, 'mosqueFamily'), if (mine) (MosqueCircle.mine, 'haraMosque'), (MosqueCircle.world, 'mosqueWorld')])
              Semantics(
                button: true,
                selected: on == k,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    ref.read(mosqueCircleProvider.notifier).state = k;
                  },
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 46, minWidth: 64),
                    child: Center(widthFactor: 1, heightFactor: 1, child: Text(l10n.get(w), style: context.text.titleSmall?.copyWith(color: on == k ? ink : const Color(0xFF75674F), fontWeight: on == k ? FontWeight.w800 : FontWeight.w500))),
                  ),
                ),
              ),
          ]);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context), her = ref.watch(speaksToHerProvider), on = ref.watch(mosqueCircleProvider);
    final title = context.text.titleLarge?.copyWith(color: ink, height: 1.3), body = context.text.bodyMedium?.copyWith(color: const Color(0xFF5C5140), height: 1.5);
    Widget word(String s, VoidCallback tap, {bool main = false}) => InkWord(s, on: main, color: green, patch: main ? const Color(0xFF6BAA8A) : const Color(0xFFE9A93C), onTap: tap);
    String n(int v) => arabicOr(l10n, v);
    final family = ref.watch(familyProvider), count = ref.watch(halaqaProvider) ?? const HalaqaCount();
    final hara = ref.watch(haraProvider), ours = hara.sittings;
    if (on == MosqueCircle.mine && ours.isNotEmpty && hara.stage == HaraStage.inside && !hara.me.held) return _Mine(top: _tabs(context, l10n, on, hara.shown));
    final mine = [for (final j in family.khatma.takenBy(family.myId ?? '')) if (family.khatma.of(j)?.done != true) j];
    final (String head, String says, List<Widget> doing) = on == MosqueCircle.family
        ? family.family == null
            ? (l10n.get('mosqueAlone', her: her), l10n.get('majStartLine', her: her), [word(l10n.get('majStartGo', her: her), () => showKhatmaWithLovedOnes(context), main: true)])
            : (
                l10n.fmt('khatmaRead', {'n': n(family.khatma.read)}),
                mine.isEmpty ? l10n.get('mosqueNoPart', her: her) : l10n.fmt('mosquePart', {'n': n(mine.first)}, her: her),
                [
                  if (mine.isNotEmpty) word(l10n.get('mosqueReadPart', her: her), () => MushafScreen.open(context, page: juzStartPage[mine.first - 1]), main: true),
                  word(l10n.get('mosqueParts'), () => showKhatmaWithLovedOnes(context), main: mine.isEmpty),
                ]
              )
        : on == MosqueCircle.mine
        ? hara.me.held
            ? (l10n.get('doorHeld', her: her), l10n.get('doorHeldLine', her: her), const [])
            : hara.stage == HaraStage.inside
                ? (l10n.get('mineAlone', her: her), l10n.get('mineAloneLine', her: her), [word(l10n.get('mineStart', her: her), () => ClubsScreen.open(context, write: true, mosque: true), main: true)])
                : (l10n.get('mineRules', her: her), l10n.get('mineRulesLine', her: her), [word(l10n.get('doorRules', her: her), () => HaraScreen.askRules(context), main: true)])
        : !halaqaOn
            ? (l10n.get('mosqueOut', her: her), l10n.get('halaqaQuiet', her: her), [
                word(l10n.get('mosqueIn', her: her), () {
                  ref.read(halaqaProvider.notifier).set(true, MushafScreen.lastPage);
                  setState(() {});
                }, main: true)
              ])
            : (
                count.here == 0 ? l10n.get('halaqaHere0', her: her) : count.here <= 2 ? l10n.get('halaqaHere${count.here}', her: her) : l10n.fmt('halaqaHere', {'n': n(count.here)}, her: her),
                count.everywhere == 0 ? l10n.get('mosqueQuiet') : '${l10n.fmt(count.here == 0 ? 'halaqaWorldLights' : 'halaqaWorld', {'n': n(count.everywhere)})}.\n${l10n.get('mosqueQuiet')}',
                [
                  word(l10n.get('mosqueRead', her: her), () async {
                    await MushafScreen.open(context, halaqa: true);
                    // closing the mushaf leaves the circle, so sit down again
                    if (context.mounted) ref.read(halaqaProvider.notifier).on(MushafScreen.lastPage);
                  }, main: true),
                  word(l10n.get(halaqaCountry == null ? 'flagPickShort' : 'flagChangeShort', her: her), () async {
                    if (await showFlagPicker(context) && mounted) setState(() {});
                  }),
                ]
              );
    return CustomPaint(
      painter: const SlipPaper(),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 12),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _tabs(context, l10n, on, hara.shown),
          Container(height: 1, margin: const EdgeInsets.only(bottom: 10), color: const Color(0x33805038)),
          Text(head, textAlign: TextAlign.center, style: title),
          Padding(padding: const EdgeInsets.only(top: 2), child: Text(says, textAlign: TextAlign.center, style: body)),
          Padding(padding: const EdgeInsets.only(top: 6), child: Wrap(spacing: 14, runSpacing: 2, alignment: WrapAlignment.center, children: doing)),
          const _Where(),
        ]),
      ),
    );
  }
}

/// Those of my own mosque, sitting round: first names, once the door was
/// opened for me.
class _MineCircle extends ConsumerWidget {
  final int hour;
  const _MineCircle({required this.hour});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context), all = ref.watch(haraProvider).sittings;
    final c = all.isEmpty ? null : all[ref.watch(mosqueSittingProvider) % all.length];
    HalaqaPerson seat(FamilyMember p, bool you, int k) {
      final (style, look) = figureOfAvatar(p.avatar, you ? 1 : p.userId.hashCode + k);
      return HalaqaPerson(style: style, look: look, you: you, lit: true, label: SeatTag([(you ? l10n.get('khatmaSeatYou') : p.name, true)]));
    }

    final me = c?.me ?? FamilyMember(userId: '', name: '', avatar: ref.watch(haraAvatarProvider));
    final people = [seat(me, true, 0), for (final (k, p) in (c?.others ?? const <FamilyMember>[]).indexed) seat(p, false, k)];
    // an odd number of places, so nobody sits right in front of another
    var n = (people.length + 1).clamp(5, 13);
    if (n.isEven) n++;
    return MediaQuery.withClampedTextScaling(maxScaleFactor: 1.2, child: HalaqaRoomScene(people: people, places: n, width: 390, hour: hour));
  }
}

/// A sitting in my own mosque: when it meets, and whether I'm coming.
class _Mine extends ConsumerStatefulWidget {
  final Widget top;
  const _Mine({required this.top});
  @override
  ConsumerState<_Mine> createState() => _MineState();
}

class _MineState extends ConsumerState<_Mine> {
  final _later = <String>{}; // knocks left for later

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(haraProvider).sittings, at = ref.watch(mosqueSittingProvider);
    if (all.isEmpty) return const SizedBox.shrink();
    final c = all[at % all.length];
    final knock = ref.watch(knocksProvider).where((k) => k.circle.id == c.id && !_later.contains(k.id)).firstOrNull;
    if (knock != null) return KnockSlip(key: ValueKey(knock.id), knock: knock, onShut: () => mounted ? setState(() => _later.add(knock.id)) : null);
    return SittingSlip(
      key: ValueKey(c.id),
      circle: c,
      top: widget.top,
      onPaper: () => ClubsScreen.open(context, at: c.id, mosque: true),
      onWho: () => showSlip<void>(context, (_) => PeopleSlip(c.id)),
      onNext: all.length < 2 ? null : () => ref.read(mosqueSittingProvider.notifier).state = (at + 1) % all.length,
    );
  }
}

/// Which mosque this is, with the way to the next one on each side.
class _Where extends ConsumerWidget {
  const _Where();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context), mosque = ref.watch(mosqueProvider);
    Widget go(int by, IconData icon, String label) => Semantics(
          button: true,
          label: l10n.get(label),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              HapticFeedback.selectionClick();
              ref.read(houseProvider.notifier).sitIn(Mosque.values[(mosque.index + by) % Mosque.values.length].name);
            },
            child: SizedBox(width: 48, height: 46, child: Icon(icon, size: 24, color: const Color(0xFF8A6A4E))),
          ),
        );
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(children: [
        go(-1, Icons.chevron_left_rounded, 'mosqueBefore'),
        Expanded(child: Text(l10n.get('mosque_${mosque.name}'), textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.text.bodyMedium?.copyWith(color: const Color(0xFF6B5A45)))),
        go(1, Icons.chevron_right_rounded, 'mosqueAfter'),
      ]),
    );
  }
}
