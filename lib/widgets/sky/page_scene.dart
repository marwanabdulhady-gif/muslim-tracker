import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/page_lines.dart';
import '../../logic/ambience.dart';
import '../../logic/companion.dart' show Say, finishedNow;
import '../../logic/day_score.dart';
import '../../logic/prayer_schedule.dart';
import '../../models/daily_entry.dart';
import '../../models/user_role.dart';
import '../../providers/app_providers.dart';
import '../../providers/companion_provider.dart';
import '../../providers/preferences_provider.dart';
import '../illustrations/coach_pose.dart' show coachLoop;
import '../illustrations/figures.dart';
import '../../theme/app_tokens.dart';
import 'sky_strip.dart';

/// What the coach does on a section's page.
CoachMood moodForPage(String id, {bool resting = false, bool fasting = false}) => switch (id) {
      'prayer' => resting ? CoachMood.tea : CoachMood.dua,
      'quran' => resting ? CoachMood.care : CoachMood.read,
      'tasks' || 'reflection' => CoachMood.write,
      'household' => CoachMood.sweep,
      'parents' => CoachMood.call,
      'knowledge' => CoachMood.read,
      'fitness' || 'activities' => resting ? CoachMood.stretch : CoachMood.run,
      'water' => fasting ? CoachMood.point : CoachMood.water,
      'money' => CoachMood.money,
      'habits' => CoachMood.brush,
      'us' || 'care' => CoachMood.flower,
      'mood' || 'voice' => CoachMood.listen,
      'niyyah' || 'selfCare' => CoachMood.care,
      'family' => CoachMood.hug,
      'treasure' => CoachMood.gift,
      'learnPlay' || 'stats' => CoachMood.think,
      'settings' => CoachMood.key,
      _ => CoachMood.calm,
    };

/// The top of every page but Today's: the same hour outside, the same lanterns
/// and season, and the coach busy with what the page is about. It's glad the
/// moment something is recorded, and says a line when it's tapped.
class PageScene extends ConsumerStatefulWidget {
  static const height = 134.0;

  /// The section's id, or 'stats' or 'settings'.
  final String page;
  final CoachMood? mood;

  /// Laid over the wall, at the start of the line.
  final Widget? corner;
  const PageScene({super.key, required this.page, this.mood, this.corner});

  @override
  ConsumerState<PageScene> createState() => _PageSceneState();
}

class _PageSceneState extends ConsumerState<PageScene> {
  String? _says;
  CoachMood? _glad;
  Timer? _hush;
  int _turn = 0;

  @override
  void didUpdateWidget(PageScene old) {
    super.didUpdateWidget(old);
    if (old.page == widget.page) return;
    _hush?.cancel();
    _says = null;
    _glad = null;
  }

  @override
  void dispose() {
    _hush?.cancel();
    super.dispose();
  }

  void _say(List<Say> lines, {CoachMood? glad}) {
    final line = lines[_turn++ % lines.length].named(ref.read(companionPrefsProvider).name);
    setState(() {
      _says = line.of(ref.read(localeProvider).languageCode, her: ref.read(speaksToHerProvider));
      _glad = glad;
    });
    _hush?.cancel();
    _hush = Timer(coachLoop * 0.55, () {
      if (mounted) {
        setState(() {
          _says = null;
          _glad = null;
        });
      }
    });
  }

  /// Something was added to the day while this page was open.
  void _recorded(DailyEntry? before, DailyEntry after) {
    if (before == null || before.id != after.id) return;
    if (!(ModalRoute.of(context)?.isCurrent ?? true) || !TickerMode.valuesOf(context).enabled) return;
    if (finishedNow(before, after) != null) return; // the bigger celebration comes by itself
    final role = ref.read(userRoleProvider), habits = role == UserRole.child ? null : ref.read(habitsProvider);
    if (DayScore.of(after, role, habits: habits).hasanat <= DayScore.of(before, role, habits: habits).hasanat) return;
    final worship = widget.page == 'prayer' || widget.page == 'quran';
    _say(
      worship ? acceptedLines : recordedLines,
      glad: worship ? CoachMood.happy : const [CoachMood.clap, CoachMood.thumb, CoachMood.proud][_turn % 3],
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(dailyEntryProvider, _recorded);
    // a small phone with the keyboard open needs the room for writing
    if (MediaQuery.viewInsetsOf(context).bottom > 0) return const SizedBox(width: double.infinity);
    final around = ref.watch(ambienceProvider);
    final (prayers, water) = ref.watch(dailyEntryProvider.select((e) => (e.prayerStatus, e.waterIntake)));
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final says = _says;
    return SizedBox(
      height: PageScene.height,
      child: LayoutBuilder(
        builder: (context, box) => Stack(children: [
          ExcludeSemantics(
            child: SkyPicture(
              light: around.light,
              moonDay: tonightsMoon(around.light, currentTime(ref)),
              height: PageScene.height,
              onCoach: () => _say(pageLines[widget.page] ?? anyPageLines),
              roof: Roof(
                lanterns: [for (final k in fardPrayers) prayers[k]?.fard == true],
                water: water,
                coach: coachFigure(ref),
                mood: _glad ?? widget.mood ?? moodForPage(widget.page, resting: around.resting, fasting: around.fasting),
                look: ref.watch(coachLookProvider),
                season: around.season,
                resting: around.resting,
                coachAt: rtl ? 0.2 : 0.8,
                plantAt: rtl ? 0.42 : 0.58,
              ),
            ),
          ),
          if (widget.corner != null) PositionedDirectional(start: 12, bottom: 12, child: widget.corner!),
          Positioned(
            left: rtl ? box.maxWidth * 0.2 + 42 : 14,
            right: rtl ? 14 : box.maxWidth * 0.2 + 42,
            top: 22,
            height: 62,
            child: AnimatedSwitcher(
              duration: AppMotion.medium,
              child: says == null
                  ? const SizedBox.shrink()
                  : SkySpeech(key: ValueKey(says), text: says, coachOnLeft: rtl, lines: 2, onTap: () => setState(() => _says = null)),
            ),
          ),
        ]),
      ),
    );
  }
}
