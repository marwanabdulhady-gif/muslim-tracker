import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../data/adhkar.dart';
import '../../l10n/app_localizations.dart';
import '../../logic/companion.dart' show Say, pickDaily;
import '../../logic/prayer_schedule.dart';
import '../../providers/app_providers.dart';
import '../../providers/companion_provider.dart';
import '../../providers/rukhsah_provider.dart';
import '../../providers/seasonal_provider.dart' show hijriOffsetProvider;
import '../../screens/adhkar_screen.dart';
import '../../theme/app_palette.dart';
import '../companion/coach_moment.dart' show bigTitle, CoachPicture;
import '../illustrations/coach.dart';
import '../illustrations/coach_scenes.dart';
import '../journal/doodle_icons.dart';
import '../journal/ink_text.dart';
import '../journal/sketch.dart';
import '../sky/coach_stage.dart';
import '../ui/cards.dart';
import '../ui/motion.dart';
import '../ui/paper_button.dart';

/// Said as the days begin, and one for each day of them. None asks why.
const _begins = [Say('ارتاحي{n}، ودلّعي نفسك شوية. أنا جنبك.', 'Rest{n}, and be kind to yourself. I am right here.')];
const _days = [
  Say('خدي الدنيا على مهلك النهارده{n}.', 'Take today slowly{n}.'),
  Say('راحتك دي مش تقصير{n}. إنتِ بخير.', 'Resting is not falling short{n}. You are all right.'),
  Say('حاجة دافية تشربيها، وبطانية، وخلاص كده.', 'Something warm to drink, a blanket, and that is enough.'),
  Say('النهارده يومك إنتِ{n}. عاملة إيه؟', 'Today is yours{n}. How are you?'),
  Say('ولو كلمة طيبة لنفسك، تكفي النهارده.', 'One kind word to yourself is enough today.'),
  Say('مفيش حاجة مستعجلة{n}.', 'Nothing is in a hurry{n}.'),
];

void startRest(BuildContext context, WidgetRef ref) {
  HapticFeedback.lightImpact();
  final messenger = ScaffoldMessenger.of(context), l10n = AppLocalizations.of(context);
  final flag = ref.read(rukhsahProvider.notifier), days = ref.read(restDaysProvider);
  final line = _say(ref, _begins.first);
  flag.set(true);
  if (CoachStage.maybeOf(context) case final stage?) {
    stage.comfort(CoachMood.hug, _begins);
  } else {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
          content: InkText(line), persist: false, action: SnackBarAction(label: l10n.get('undo'), onPressed: () => flag.restore(false, days))));
  }
}

/// She's back. What comes first is said once, and stays on the prayer page
/// until the first prayer.
void endRest(BuildContext context, WidgetRef ref) {
  HapticFeedback.lightImpact();
  final messenger = ScaffoldMessenger.of(context), l10n = AppLocalizations.of(context);
  final flag = ref.read(rukhsahProvider.notifier), days = ref.read(restDaysProvider);
  flag.set(false);
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: InkText(_say(ref, _back)),
      duration: const Duration(seconds: 6),
      persist: false,
      action: SnackBarAction(label: l10n.get('undo'), onPressed: () => flag.restore(true, days)),
    ));
}

const _back = Say('نوّرتِ{n}! اغتسلي الأول، وبعدها نصلّي سوا.', 'Welcome back{n}! Take your ghusl first, then we pray together.');

String _say(WidgetRef ref, Say s) => s.named(ref.read(companionPrefsProvider).name).of(ref.read(localeProvider).languageCode, her: true);

String _date(DateTime d, String lang) => DateFormat('EEEE d MMMM', lang).format(d);

/// The prayer page on days of rest: no boxes and no zeros, only the coach at
/// ease and a few small things to do if she feels like it.
class RestCorner extends ConsumerWidget {
  final int index;
  const RestCorner({super.key, this.index = 0});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context), p = context.palette, lang = l10n.locale.languageCode;
    final data = ref.watch(dailyEntryProvider), day = ref.read(dailyEntryProvider.notifier);
    final rest = ref.watch(restDaysProvider), now = ref.watch(timeProvider);
    final today = isSameDay(ref.watch(currentDateProvider), now);
    ref.watch(companionPrefsProvider);
    void azkar(AdhkarTime t) => AdhkarScreen.open(context, t);
    final after = !now.isBefore(ref.watch(scheduleProvider).asr);
    return SectionCard(
      index: index,
      title: l10n.get('rukhsahTitle'),
      subtitle: rest.open == null || !today ? null : l10n.fmt('restDay', {'n': rest.dayNumber(now)}),
      emoji: '🌸',
      color: p.accent,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const CoachPicture(CoachScene.rest, size: 112),
          const SizedBox(width: 10),
          Expanded(child: Text(_say(ref, pickDaily(_days, now, 0)), style: bigTitle(context).copyWith(fontSize: 20, height: 1.45))),
        ]),
        const SizedBox(height: 14),
        Text(l10n.get('restThings'), style: context.text.titleSmall?.copyWith(color: p.muted)),
        const SizedBox(height: 4),
        after
            ? _Thing('🌙', l10n.get('restAdhkarPm'), data.azkar['evening'] == true, () => azkar(AdhkarTime.evening))
            : _Thing('🌅', l10n.get('restAdhkarAm'), data.azkar['morning'] == true, () => azkar(AdhkarTime.morning)),
        _Thing('💧', l10n.get('restWater'), data.waterIntake >= 8, () => day.updateWaterIntake(data.waterIntake + 1), count: data.waterIntake),
        _Thing('📞', l10n.get('restCall'), data.silatRahim, () => day.updateSilatRahim(!data.silatRahim)),
        if (after) _Thing('😴', l10n.get('restAdhkarSleep'), data.azkar['sleep'] == true, () => azkar(AdhkarTime.sleep)),
        if (rest.open case final open? when today) ...[
          const SizedBox(height: 16),
          Center(child: PaperButton(label: l10n.get('restBack'), color: p.accent, filled: true, onTap: () => endRest(context, ref))),
          Center(
            child: TextButton(
              onPressed: () async {
                final day = await _pick(context, now, open.from);
                if (day != null) ref.read(restDaysProvider.notifier).put(ref.read(restDaysProvider).beganOn(day));
              },
              child: Text(l10n.fmt('restBegan', {'d': _date(open.from, lang)}), style: context.text.labelMedium?.copyWith(color: p.muted, decoration: TextDecoration.underline)),
            ),
          ),
        ],
      ]),
    );
  }
}

Future<DateTime?> _pick(BuildContext context, DateTime now, DateTime? at) =>
    showDatePicker(context: context, initialDate: at ?? now, firstDate: DateTime(now.year, now.month, now.day - 60), lastDate: now);

class _Thing extends StatelessWidget {
  final String emoji, label;
  final bool done;
  final int? count;
  final VoidCallback onTap;
  const _Thing(this.emoji, this.label, this.done, this.onTap, {this.count});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      button: true,
      checked: done,
      child: TapScale(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(children: [
            EmojiGlyph(emoji, size: 26),
            const SizedBox(width: 12),
            Expanded(child: Text(label, style: context.text.titleMedium)),
            if (count case final n? when n > 0) Text('$n', style: context.text.titleMedium?.copyWith(color: p.pen)),
            if (done) Text(' ✓', style: context.text.titleMedium?.copyWith(color: p.pen, fontWeight: FontWeight.w800)),
          ]),
        ),
      ),
    );
  }
}

/// The quiet way into days of rest, under the prayers; the day she's back,
/// what comes first; and the fasts she has to make up.
class RestDoor extends ConsumerWidget {
  const RestDoor({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context), p = context.palette, now = ref.watch(timeProvider);
    if (!isSameDay(ref.watch(currentDateProvider), now)) return const SizedBox.shrink();
    final rest = ref.watch(restDaysProvider), to = rest.spans.lastOrNull?.to, data = ref.watch(dailyEntryProvider);
    final backToday = to != null && isSameDay(to, now) && !rest.spans.last.onlyStart && data.prayerStatus.values.every((s) => !s.fard);
    return Column(children: [
      if (backToday)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Row(children: [
            const CoachPicture(CoachScene.hello, size: 74),
            const SizedBox(width: 10),
            Expanded(child: Text(_say(ref, _back), style: context.text.titleMedium?.copyWith(height: 1.45))),
          ]),
        ),
      const SizedBox(height: 6),
      TextButton(
        onPressed: () => startRest(context, ref),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const EmojiGlyph('🌸', size: 20),
          const SizedBox(width: 6),
          Text(l10n.get('restStart'), style: context.text.titleSmall?.copyWith(color: p.muted)),
        ]),
      ),
      const MakeUp(),
    ]);
  }
}

/// Fasts of Ramadan still to be made up, ticked off one by one.
class MakeUp extends ConsumerWidget {
  /// Also when nothing is owed, so it can be put right.
  final bool always;
  const MakeUp({super.key, this.always = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context), p = context.palette;
    final owed = ref.watch(restDaysProvider).owed(ref.watch(timeProvider), offset: ref.watch(hijriOffsetProvider));
    if (owed == 0 && !always) return const SizedBox.shrink();
    void add(int n) => ref.read(restDaysProvider.notifier).put(ref.read(restDaysProvider).makeUp(n));
    Widget by(String sign, String says, int n) => Semantics(
          button: true,
          label: says,
          excludeSemantics: true,
          child: TapScale(
            onTap: () {
              HapticFeedback.selectionClick();
              if (n < 0 || owed > 0) add(n);
            },
            child: SizedBox.square(dimension: 40, child: Center(child: Text(sign, style: context.text.titleLarge?.copyWith(color: p.pen)))),
          ),
        );
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: SketchBorder(
        color: p.border,
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Text(l10n.fmt('restMakeUpTitle', {'n': owed}), style: context.text.titleMedium)),
            by('−', '${l10n.fmt('restMakeUpTitle', {'n': owed - 1})}', 1),
            by('+', '${l10n.fmt('restMakeUpTitle', {'n': owed + 1})}', -1),
          ]),
          Text(l10n.get('restMakeUpSub'), style: context.text.labelMedium?.copyWith(color: p.muted, height: 1.35)),
          if (owed > 0) ...[
            const SizedBox(height: 8),
            Align(alignment: AlignmentDirectional.centerStart, child: PaperButton(label: l10n.get('restMakeUpDid'), onTap: () => add(1))),
          ],
        ]),
      ),
    );
  }
}
