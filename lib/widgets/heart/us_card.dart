import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/docs/synced_doc.dart' show dayKey;
import '../../data/gentle_words.dart';
import '../../data/us_words.dart';
import '../../l10n/app_localizations.dart';
import '../../logic/companion.dart';
import '../../logic/prayer_schedule.dart' show isSameDay, timeProvider;
import '../../providers/app_providers.dart';
import '../../providers/companion_provider.dart';
import '../../providers/us_provider.dart';
import '../../services/notification_service.dart';
import '../../services/paper_sounds.dart';
import '../../theme/app_palette.dart';
import '../companion/coach_moment.dart' show bigTitle;
import '../family/bayti_card.dart' show BaqarahBox;
import '../habits/my_habits_card.dart' show clockOf;
import '../illustrations/base.dart';
import '../illustrations/habit_icons.dart';
import '../journal/sketch.dart';
import '../ui/cards.dart';
import '../ui/motion.dart';
import '../ui/paper_button.dart';
import '../ui/quote_card.dart';

const usColor = Color(0xFFD9467A);

/// Offers a married woman her corner, once, under hijab. After "not now" one
/// quiet line stays there.
class UsInvitation extends ConsumerWidget {
  const UsInvitation({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final us = ref.watch(usProvider);
    if (us.on) return const SizedBox.shrink();
    void open() {
      ref.read(usProvider.notifier).open();
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.get('usOpened')), duration: const Duration(seconds: 3)));
    }

    if (us.asked) {
      return Padding(
        padding: const EdgeInsets.only(top: 10),
        child: TextButton(onPressed: open, child: Text(l10n.get('usOpenLater'), style: context.text.labelLarge?.copyWith(color: p.muted))),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: SketchBorder(
        color: usColor,
        seed: 12,
        fill: usColor.withValues(alpha: 0.07),
        padding: const EdgeInsets.all(14),
        child: Column(children: [
          const Illustration(painter: togetherPainter, color: usColor, size: 84),
          const SizedBox(height: 6),
          Text(l10n.get('usAsk'), textAlign: TextAlign.center, style: bigTitle(context, size: 22)),
          Text(l10n.get('usAskLine'), textAlign: TextAlign.center, style: context.text.bodyMedium?.copyWith(color: p.muted, height: 1.5)),
          const SizedBox(height: 10),
          Wrap(spacing: 10, runSpacing: 8, alignment: WrapAlignment.center, children: [
            PaperButton(label: l10n.get('usYes'), color: usColor, filled: true, onTap: open),
            PaperButton(label: l10n.get('usNo'), color: p.muted, onTap: ref.read(usProvider.notifier).notNow),
          ]),
        ]),
      ),
    );
  }
}

/// How long until he's back, as the page says it.
String untilHome(int minutes, String lang) {
  final h = minutes ~/ 60, m = minutes % 60;
  if (lang != 'ar') return '${[if (h > 0) '$h h', if (m > 0) '$m min'].join(' ')} until he is back';
  final hours = switch (h) { 0 => '', 1 => 'ساعة', 2 => 'ساعتين', <= 10 => '$h ساعات', _ => '$h ساعة' };
  final rest = switch (m) { 0 => '', 1 => 'دقيقة', 2 => 'دقيقتين', <= 10 => '$m دقايق', _ => '$m دقيقة' };
  return 'فاضل ${[hours, rest].where((x) => x.isNotEmpty).join(' و')} على رجوعه';
}

/// Her corner: when he's back, what she cooked, a way to spoil him, words on
/// marriage, and the intention behind it all.
class UsCard extends ConsumerStatefulWidget {
  final int index;
  const UsCard({super.key, this.index = 0});

  @override
  ConsumerState<UsCard> createState() => _UsCardState();
}

class _UsCardState extends ConsumerState<UsCard> {
  int _idea = 0, _quote = 0;
  late String _day = dayKey(ref.read(currentDateProvider));
  late final _food = TextEditingController(text: ref.read(usProvider).day(_day).food);

  @override
  void dispose() {
    _food.dispose();
    super.dispose();
  }

  void _write(UsDay Function(UsDay d) change) => ref.read(usProvider.notifier).write(_day, change);

  void _cooked(String food) {
    _food.text = food;
    _write((d) => d.copyWith(food: food.trim()));
  }

  Future<void> _close() async {
    final l10n = AppLocalizations.of(context);
    final sure = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.get('usClose')),
        content: Text(l10n.get('usCloseLine')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l10n.get('cancel'))),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(l10n.get('usCloseYes'))),
        ],
      ),
    );
    if (sure == true) ref.read(usProvider.notifier).close();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final lang = ref.watch(localeProvider).languageCode;
    final us = ref.watch(usProvider);
    final day = ref.watch(currentDateProvider);
    ref.listen(currentDateProvider, (_, next) {
      setState(() => _day = dayKey(next));
      _food.text = ref.read(usProvider).day(_day).food;
    });
    if (!us.on) return const SizedBox.shrink(); // just closed, the page is about to change
    final today = us.day(_day);
    final now = ref.watch(timeProvider);
    final left = us.home == null || !isSameDay(day, now) ? null : us.home! - now.hour * 60 - now.minute;
    final at = usIdeas.indexOf(pickDaily(usIdeas, day, _idea));
    final before = us.lastFood(day);

    Widget heading(String key) => Padding(
          padding: const EdgeInsets.only(top: 22, bottom: 8),
          child: Text(l10n.get(key), style: context.text.titleLarge?.copyWith(color: usColor, fontWeight: FontWeight.w700)),
        );

    return SectionCard(
      index: widget.index,
      title: l10n.get('usTitle'),
      illustration: Illustration(painter: togetherPainter, color: usColor, size: 92, done: today.renewed && today.spoiled.isNotEmpty),
      color: usColor,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (ref.watch(gentleProvider)) ...[
          Text(usHardDay.of(lang), textAlign: TextAlign.center, style: bigTitle(context, color: usColor, size: 22)),
          const SizedBox(height: 12),
        ],
        QuoteCard(pickDaily(marriageWords, day, _quote), color: usColor, lang: lang),
        Center(
          child: TextButton(
            onPressed: () => setState(() => _quote++),
            child: Text(l10n.get('gentleMore'), style: context.text.labelLarge?.copyWith(color: p.muted)),
          ),
        ),
        heading('usHome'),
        Wrap(spacing: 12, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
          PaperButton(
            label: us.home == null ? '⏰ ${l10n.get('usSetHome')}' : '⏰ ${clockOf(context, us.home!)}',
            color: usColor,
            filled: us.home == null,
            onTap: () async {
              final h = us.home ?? 17 * 60;
              final t = await showTimePicker(context: context, initialTime: TimeOfDay(hour: h ~/ 60, minute: h % 60));
              if (t != null) ref.read(usProvider.notifier).home(t.hour * 60 + t.minute);
            },
          ),
          if (left != null) Text(left > 0 ? untilHome(left, lang) : l10n.get('usIsHome'), style: context.text.titleMedium?.copyWith(color: p.ink)),
        ]),
        if (us.home != null)
          CheckRow(
            label: l10n.get('usRemind'),
            subtitle: l10n.get('usRemindSub'),
            color: usColor,
            checked: us.remind,
            onTap: () async {
              if (!us.remind && !await NotificationService.requestPermission()) {
                if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.get('notifDenied'))));
                return;
              }
              ref.read(usProvider.notifier).remind(!us.remind);
            },
          ),
        heading('usFood'),
        TextField(
          controller: _food,
          decoration: InputDecoration(hintText: l10n.get('usFoodHint'), helperText: before.isEmpty ? null : l10n.fmt('usFoodBefore', {'f': before})),
          onChanged: (v) => _write((d) => d.copyWith(food: v.trim())),
        ),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final (i, d) in usDishes.indexed)
            TapScale(
              onTap: () => _cooked(d.of(lang)),
              child: SketchBorder(
                color: today.food == d.of(lang) ? usColor : p.border,
                seed: i + 2,
                fill: today.food == d.of(lang) ? usColor.withValues(alpha: 0.14) : null,
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                child: Text(d.of(lang), style: context.text.titleSmall?.copyWith(color: p.ink)),
              ),
            ),
        ]),
        if (today.food.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(l10n.get('usFoodDone'), style: context.text.titleSmall?.copyWith(color: usColor)),
          ),
        heading('usSpoil'),
        SketchBorder(
          color: usColor,
          seed: 7,
          fill: usColor.withValues(alpha: today.spoiled.contains(at) ? 0.2 : 0.08),
          padding: const EdgeInsets.fromLTRB(14, 18, 14, 14),
          child: Column(children: [
            Text(usIdeas[at].of(lang), textAlign: TextAlign.center, style: bigTitle(context, size: 23)),
            const SizedBox(height: 14),
            Wrap(spacing: 10, runSpacing: 8, alignment: WrapAlignment.center, children: [
              PaperButton(
                label: today.spoiled.contains(at) ? '💞 ${l10n.get('usDidIt')}' : l10n.get('usDoIt'),
                color: usColor,
                filled: !today.spoiled.contains(at),
                onTap: () {
                  if (!today.spoiled.contains(at)) PaperSounds.play(PaperSound.check);
                  _write((d) => d.copyWith(spoiled: d.spoiled.contains(at) ? [for (final s in d.spoiled) if (s != at) s] : [...d.spoiled, at]));
                },
              ),
              PaperButton(label: l10n.get('usAnother'), color: p.muted, onTap: () => setState(() => _idea++)),
            ]),
          ]),
        ),
        // the home reads Al-Baqarah together, from where it stopped
        const SizedBox(height: 22),
        const BaqarahBox(),
        heading('usIntention'),
        QuoteCard(intentionWords.first, color: usColor, lang: lang),
        const SizedBox(height: 10),
        Text(pickDaily(usIntentions, day).of(lang), textAlign: TextAlign.center, style: context.text.titleMedium?.copyWith(color: p.ink, height: 1.5)),
        const SizedBox(height: 10),
        Center(
          child: PaperButton(
            label: today.renewed ? '✓ ${l10n.get('usRenewed')}' : l10n.get('usRenew'),
            color: usColor,
            filled: !today.renewed,
            onTap: () {
              if (!today.renewed) PaperSounds.play(PaperSound.check);
              _write((d) => d.copyWith(renewed: !d.renewed));
            },
          ),
        ),
        const SizedBox(height: 20),
        Text('🔒 ${l10n.get('usPrivate')}', textAlign: TextAlign.center, style: context.text.labelMedium?.copyWith(color: p.muted)),
        Center(child: TextButton(onPressed: _close, child: Text(l10n.get('usCloseYes'), style: context.text.labelLarge?.copyWith(color: p.muted)))),
      ]),
    );
  }
}
