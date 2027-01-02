import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../data/docs/kid_diary.dart';
import '../data/docs/kid_room.dart';
import '../data/docs/synced_doc.dart' show dayKey;
import '../data/home_words.dart';
import '../l10n/app_localizations.dart';
import '../logic/ambience.dart';
import '../logic/companion.dart' show Say;
import '../logic/day_score.dart' show fardPrayers;
import '../logic/kid_age.dart';
import '../logic/prayer_schedule.dart';
import '../models/daily_entry.dart';
import '../providers/app_providers.dart';
import '../services/paper_sounds.dart';
import '../theme/app_palette.dart';
import '../widgets/family/door_parts.dart' show SceneOver, Slip;
import '../widgets/illustrations/coach.dart';
import '../widgets/illustrations/flipbook.dart';
import '../widgets/illustrations/room.dart';
import '../widgets/kid/kid_notes.dart';
import '../widgets/kid/own_day.dart';
import '../widgets/kid/kid_room_art.dart' show loopOf, person;
import '../widgets/room/page_marks.dart' show PageMark;
import '../widgets/illustrations/base.dart' show fillP;
import '../widgets/ui/motion.dart';
import 'family_tree_screen.dart';
import 'kid_room.dart';
import 'room_home.dart' show dayListProvider, roomPageProvider;
import '../providers/looks_provider.dart';
import '../logic/coach_look.dart';
import 'wardrobe_screen.dart';

/// A teenager starts on the roof and goes down to their room when they like.
final inRoomProvider = StateProvider<bool>((ref) => false);

/// A child's home in the shape that suits their age.
class KidHome extends ConsumerWidget {
  const KidHome({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final teen = ref.watch(kidAgeProvider) == KidAge.teen, inside = ref.watch(inRoomProvider);
    if (!teen) return const KidRoomScreen();
    return AnimatedSwitcher(
      duration: MediaQuery.maybeDisableAnimationsOf(context) ?? false ? Duration.zero : const Duration(milliseconds: 420),
      child: inside ? KidRoomScreen(key: const ValueKey('room'), onRoof: () => ref.read(inRoomProvider.notifier).state = false) : const TeenRoof(key: ValueKey('roof')),
    );
  }
}

/// Up on the roof: what time it is, and a few quiet words.
class TeenRoof extends ConsumerWidget {
  const TeenRoof({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final room = ref.watch(kidRoomProvider), girl = room.girl ?? false, lang = ref.watch(localeProvider).languageCode, l10n = AppLocalizations.of(context);
    final around = ref.watch(ambienceProvider), now = ref.watch(timeProvider), times = ref.watch(scheduleProvider), day = ref.watch(dailyEntryProvider);
    final fard = times.currentFard(now), prayed = fard != null && day.prayerStatus[fard]?.fard == true;
    String w(Say s, {String? p, String? t}) => s.of(lang, her: girl).replaceAll('{p}', p ?? '').replaceAll('{t}', t ?? '');
    final next = fardPrayers.where((k) => times.stateOf(k, now) == PrayerState.upcoming).firstOrNull;
    final says = fard != null && !prayed
        ? w(roofNow, p: l10n.get(fard))
        : [w(roofCalm), if (next != null && times.windowOf(next) != null) w(roofNext, p: l10n.get(next), t: DateFormat.jm(lang).format(times.windowOf(next)!.$1))].join(' ');
    // the adhan asked for, from outside: it is right here
    ref.listen(roomPageProvider, (_, page) => page == null ? null : WidgetsBinding.instance.addPostFrameCallback((_) => ref.read(roomPageProvider.notifier).state = null));
    void pray() {
      HapticFeedback.mediumImpact();
      PaperSounds.play(PaperSound.check);
      final was = day.prayerStatus[fard!] ?? PrayerDetails();
      ref.read(dailyEntryProvider.notifier).updatePrayer(fard, PrayerDetails(sunnahBefore: was.sunnahBefore, sunnahAfter: was.sunnahAfter, fard: true, onTime: times.isOnTime(fard, now)));
    }

    return Stack(children: [
      Positioned.fill(
        child: SceneOver(
          needs: 642,
          least: 800,
          ground: const Color(0xFFB99A7C),
          painter: (size) => RoofPainter(around.light, around.light.stars),
          things: (_) => [Positioned.fill(child: _OnMattress(look: ref.watch(kidWearsProvider), girl: girl)),
            Positioned.fromRect(
              rect: Rect.fromLTWH(_Sitting.at.dx - 52, _Sitting.at.dy - 128, 104, 132),
              child: Semantics(button: true, label: w(wearMe), child: GestureDetector(key: const ValueKey('me'), behavior: HitTestBehavior.opaque, onTap: () => WardrobeScreen.open(context))),
            ),
          ],
          slip: Slip(
            head: w(onRoof),
            says: says,
            doing: [
              if (fard != null && !prayed) kidWord(w(roofPray, p: l10n.get(fard)), pray, main: true),
              kidWord(w(roofDiary), () => KidDiaryScreen.open(context), main: fard == null || prayed),
              kidWord(w(myDay), () => showDay(context)),
              kidWord(w(roofRoom), () {
                PaperSounds.play(PaperSound.page);
                ref.read(inRoomProvider.notifier).state = true;
              }),
              if (ref.watch(kidHasTreeProvider)) kidWord(w(myTree), () => FamilyTreeScreen.open(context)),
            ],
          ),
        ),
      ),
      PositionedDirectional(
        top: MediaQuery.viewPaddingOf(context).top + 8,
        end: 10,
        child: Semantics(
          button: true,
          label: l10n.get('viewCards'),
          excludeSemantics: true,
          child: TapScale(
            onTap: () {
              PaperSounds.play(PaperSound.page);
              ref.read(dayListProvider.notifier).state = true;
            },
            child: PageMark(const Size(56, 56), (c, s, dark) {
              c
                ..translate(s.width / 2, s.height / 2)
                ..rotate(-0.12)
                ..drawPath(Path()..addRRect(RRect.fromRectAndRadius(const Rect.fromLTRB(-15, -19, 17, 21), const Radius.circular(4))), fillP(const Color(0xFF3F8A82)))
                ..drawPath(Path()..addRRect(RRect.fromRectAndRadius(const Rect.fromLTRB(-13, -20, 14, 18), const Radius.circular(3))), fillP(const Color(0xFFFFFBEF)));
              for (var i = 0; i < 4; i++) {
                c.drawLine(Offset(-9, -12 + i * 7), Offset(i == 3 ? 2 : 10, -12 + i * 7), fillP(const Color(0xFF8DB4CE))
                  ..style = PaintingStyle.stroke
                  ..strokeWidth = 2);
              }
            }),
          ),
        ),
      ),
    ]);
  }

  /// The day's list over the roof.
  static Future<void> showDay(BuildContext context) => showModalBottomSheet<void>(
        context: context,
        backgroundColor: Colors.transparent,
        elevation: 0,
        isScrollControlled: true,
        builder: (c) => Padding(
          padding: EdgeInsets.fromLTRB(14, 0, 14, 14 + MediaQuery.viewInsetsOf(c).bottom),
          child: SafeArea(child: Center(heightFactor: 1, child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 460), child: const SingleChildScrollView(child: OwnDaySlip())))),
        ),
      );
}

/// Whoever is up there, writing or looking at the sky.
class _OnMattress extends StatefulWidget {
  final CoachLook look;
  final bool girl;
  const _OnMattress({required this.look, required this.girl});
  @override
  State<_OnMattress> createState() => _OnMattressState();
}

class _OnMattressState extends State<_OnMattress> with FlipbookState {
  @override
  bool get smooth => true;
  @override
  Widget build(BuildContext context) => IgnorePointer(child: RepaintBoundary(child: CustomPaint(painter: _Sitting(page, widget.look, widget.girl), size: Size.infinite)));
}

class _Sitting extends CustomPainter {
  final ValueNotifier<int> page;
  final CoachLook look;
  final bool girl;
  _Sitting(this.page, this.look, this.girl) : super(repaint: page);
  static final at = RoofPainter.place(5.9, 5.3, 0.55);
  @override
  void paint(Canvas canvas, Size size) => person(canvas, look, CoachMood.write, page.value / 30 / loopOf(CoachMood.write), at, 1.62, her: girl, sits: true);
  @override
  bool shouldRepaint(_Sitting old) => old.girl != girl || old.look != look;
}

/// The teenager's notebook: today's page, and the ones before.
class KidDiaryScreen extends ConsumerStatefulWidget {
  const KidDiaryScreen({super.key});
  static Future<void> open(BuildContext context) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const KidDiaryScreen()));

  @override
  ConsumerState<KidDiaryScreen> createState() => _KidDiaryScreenState();
}

class _KidDiaryScreenState extends ConsumerState<KidDiaryScreen> {
  late String _day = dayKey(ref.read(timeProvider));
  late final _text = TextEditingController(text: ref.read(kidDiaryProvider)[_day] ?? '');

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _to(String day) {
    PaperSounds.play(PaperSound.page);
    FocusScope.of(context).unfocus();
    setState(() {
      _day = day;
      _text.text = ref.read(kidDiaryProvider)[day] ?? '';
    });
  }

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(localeProvider).languageCode, girl = ref.watch(kidRoomProvider).girl ?? false, pages = ref.watch(kidDiaryProvider), today = dayKey(ref.watch(timeProvider));
    String w(Say s) => s.of(lang, her: girl);
    String name(String day) => DateFormat('EEEE d MMMM', lang).format(DateTime.parse(day));
    final before = pages.keys.where((d) => d != _day).toList()..sort((a, b) => b.compareTo(a));
    const ink = Color(0xFF2A3350), soft = Color(0xFF7A6C55);
    final line = 36.0 * MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.3);
    return Scaffold(
      backgroundColor: const Color(0xFFFFF9EA),
      body: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.3,
        child: SafeArea(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              IconButton(tooltip: MaterialLocalizations.of(context).backButtonTooltip, icon: const Icon(Icons.arrow_back_rounded, color: soft), onPressed: () => Navigator.of(context).maybePop()),
              Expanded(child: Text(w(diaryTitle), textAlign: TextAlign.center, style: context.text.headlineMedium?.copyWith(color: ink, fontWeight: FontWeight.w700))),
              const SizedBox(width: 48),
            ]),
            Text(name(_day), textAlign: TextAlign.center, style: context.text.titleMedium?.copyWith(color: const Color(0xFF3F8A82))),
            Expanded(
              child: CustomPaint(
                painter: _Ruled(line),
                child: TextField(
                  controller: _text,
                  maxLines: null,
                  expands: true,
                  textAlignVertical: TextAlignVertical.top,
                  keyboardType: TextInputType.multiline,
                  textCapitalization: TextCapitalization.sentences,
                  onChanged: (t) => ref.read(kidDiaryProvider.notifier).write(_day, t),
                  style: context.text.titleMedium?.copyWith(color: ink, height: 36 / (context.text.titleMedium?.fontSize ?? 18), fontWeight: FontWeight.w500),
                  strutStyle: StrutStyle(fontSize: context.text.titleMedium?.fontSize, height: 36 / (context.text.titleMedium?.fontSize ?? 18), forceStrutHeight: true),
                  decoration: InputDecoration(filled: false, border: InputBorder.none, enabledBorder: InputBorder.none, focusedBorder: InputBorder.none, hintText: w(diaryHint), hintStyle: context.text.titleMedium?.copyWith(color: soft.withValues(alpha: 0.7)), contentPadding: const EdgeInsets.fromLTRB(26, 6, 26, 12)),
                ),
              ),
            ),
            if (before.isNotEmpty || _day != today)
              SizedBox(
                height: 52,
                child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 14), children: [
                  if (_day != today) kidWord(name(today), () => _to(today), main: true),
                  for (final d in before) if (d != today) Padding(padding: const EdgeInsetsDirectional.only(start: 8), child: kidWord(name(d), () => _to(d))),
                ]),
              ),
            Padding(padding: const EdgeInsets.fromLTRB(20, 2, 20, 10), child: Text(w(diaryKept), textAlign: TextAlign.center, style: context.text.labelMedium?.copyWith(color: soft))),
          ]),
        ),
      ),
    );
  }
}

class _Ruled extends CustomPainter {
  final double line;
  const _Ruled(this.line);
  @override
  void paint(Canvas canvas, Size s) {
    final p = Paint()
      ..color = const Color(0x337D9AC0)
      ..strokeWidth = 1;
    for (var y = line + 2; y < s.height; y += line) {
      canvas.drawLine(Offset(0, y), Offset(s.width, y), p);
    }
  }

  @override
  bool shouldRepaint(_Ruled old) => old.line != line;
}
