import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/docs/meetings.dart';
import '../../data/docs/moments.dart';
import '../../data/docs/synced_doc.dart' show dayKey;
import '../../factories/section_factory.dart';
import '../../l10n/app_localizations.dart';
import '../../logic/day_line.dart';
import '../../logic/prayer_schedule.dart';
import '../../logic/together.dart';
import '../../providers/app_providers.dart';
import '../../providers/companion_provider.dart';
import '../../providers/next_step_provider.dart';
import '../../providers/preferences_provider.dart';
import '../../providers/rukhsah_provider.dart';
import '../../models/user_role.dart';
import '../../data/adhkar.dart';
import '../../screens/adhkar_screen.dart';
import '../../screens/agreed_screen.dart';
import '../../screens/section_screen.dart';
import '../../screens/together_screen.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import '../ai/next_step_card.dart';
import '../companion/companion_card.dart' show momentText, scrollHere;
import '../illustrations/base.dart';
import '../journal/decor.dart';
import '../journal/doodle_icons.dart';
import '../journal/ink_text.dart';
import '../journal/sketch.dart';
import '../ui/motion.dart';
import '../ui/paper_button.dart';
import 'prayer_widgets.dart';

/// The whole day on one line, top to bottom: what has been, the one thing to
/// do now, and what's ahead. What's done folds away, so now stays near the top.
class DayLineView extends ConsumerStatefulWidget {
  const DayLineView({super.key});

  @override
  ConsumerState<DayLineView> createState() => _DayLineViewState();
}

class _DayLineViewState extends ConsumerState<DayLineView> {
  bool _unfolded = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final lang = ref.watch(localeProvider).languageCode;
    final day = ref.watch(currentDateProvider);
    final now = currentTime(ref);
    final today = isSameDay(day, now);
    final line = layDay(
      entry: ref.watch(dailyEntryProvider),
      schedule: ref.watch(scheduleProvider),
      now: now,
      habits: ref.watch(habitsProvider),
      moments: ref.watch(momentsProvider).on(dayKey(day)),
      meetings: ref.watch(meetingsProvider),
      resting: ref.watch(userRoleProvider) == UserRole.adultFemale ? ref.watch(restDaysProvider).at : null,
    );
    ref.listen(pinnedStepProvider, (_, id) {
      if (id != null) scrollHere(context);
    });

    // the last thing done stays in sight, and so does anything still open
    final done = line.before.where((s) => s.done).toList();
    final folds = today && !_unfolded && done.length > 2;
    final before = folds ? line.before.where((s) => !s.done || s == done.last).toList() : line.before;

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.page + 12, 0, AppSpace.page, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (folds)
            _Row(
              time: '',
              dot: _Dot.done,
              first: true,
              child: InkWell(
                onTap: () => setState(() => _unfolded = true),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  child: Text(l10n.fmt('lineBefore', {'n': done.length - 1}), style: context.text.titleMedium?.copyWith(color: p.pen, height: 1.3)),
                ),
              ),
            ),
          for (final (i, s) in before.indexed)
            _Row(key: ValueKey('${s.kind}${s.id}'), time: _time(s, lang), dot: s.done ? _Dot.done : _Dot.missed, first: i == 0 && !folds, child: _Stop(s)),
          if (today)
            _Row(
              time: l10n.get('lineNow'),
              dot: _Dot.now,
              first: line.before.isEmpty,
              last: line.ahead.isEmpty,
              // a message the user tapped goes before the prayer
              child: line.prayer != null && ref.watch(pinnedStepProvider) == null
                  ? _PrayNow(prayer: line.prayer!)
                  : const NextStepCard(inLine: true),
            ),
          for (final (i, s) in line.ahead.indexed)
            _Row(
              key: ValueKey('${s.kind}${s.id}'),
              time: _time(s, lang),
              dot: _Dot.ahead,
              first: !today && line.before.isEmpty && i == 0,
              last: i == line.ahead.length - 1,
              child: _Stop(s),
            ),
        ],
      ),
    );
  }

  String _time(DayStop s, String lang) => s.at == null ? '' : fmtTime(s.at!, lang);
}

/// A small door to every section, under the day's line.
class SectionDoors extends StatelessWidget {
  final List<SectionDef> sections;
  const SectionDoors({super.key, required this.sections});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.page + 24, 26, AppSpace.page, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.get('linePages'), style: context.text.titleMedium?.copyWith(color: p.muted)),
          const SizedBox(height: 8),
          LayoutBuilder(
            builder: (context, c) => Wrap(
              runSpacing: 12,
              children: [
                for (final def in sections)
                  SizedBox(
                    width: c.maxWidth / 4,
                    child: Semantics(
                      button: true,
                      label: '${def.title}: ${def.summary}',
                      excludeSemantics: true,
                      child: TapScale(
                        onTap: () => _open(context, def.id),
                        child: Column(children: [
                          SizedBox.square(
                            dimension: 46,
                            child: Center(
                              child: def.painter != null
                                  ? Illustration(painter: def.painter!, color: def.color, size: 44, done: (def.progress ?? 0) >= 1, period: const Duration(seconds: 5))
                                  : EmojiGlyph(def.emoji ?? '📝', size: 30),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(def.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: context.text.labelMedium?.copyWith(color: p.ink)),
                        ]),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

void _open(BuildContext context, String section) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => SectionScreen(initialId: section)));

/// The prayer whose time it is.
class _PrayNow extends ConsumerWidget {
  final String prayer;
  const _PrayNow({required this.prayer});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final left = ref.watch(scheduleProvider).windowOf(prayer)!.$2.difference(currentTime(ref));
    return StickyNote(
      angle: 0,
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            EmojiGlyph(prayerDoodle(prayer), size: 30, color: const Color(0xFF2E2614)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(l10n.fmt('linePray', {'p': l10n.get(prayer)}), style: context.text.titleLarge?.copyWith(color: const Color(0xFF2E2614), height: 1.2)),
                Text('${l10n.get('timeLeft')} ${fmtLeft(left, l10n)}', style: context.text.labelMedium?.copyWith(color: const Color(0xFF7A6A3A))),
              ]),
            ),
          ]),
          const SizedBox(height: 10),
          Wrap(spacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
            PaperButton(label: '✓ ${l10n.get('prayedIt')}', color: const Color(0xFF3F6350), filled: true, onTap: () => setFard(context, ref, prayer, true)),
            if (ref.watch(deedProvider('water')) == Deed.iftar)
              TextButton(
                style: TextButton.styleFrom(foregroundColor: const Color(0xFF3F6350)),
                onPressed: () => TogetherScreen.open(context, ref, Deed.iftar),
                child: Text(l10n.get('tgIftar')),
              ),
            if (ref.watch(deedProvider('prayer')) == Deed.prayer)
              TextButton(
                style: TextButton.styleFrom(foregroundColor: const Color(0xFF3F6350)),
                onPressed: () => TogetherScreen.open(context, ref, Deed.prayer),
                child: Text(l10n.get('tgPrayer')),
              ),
          ]),
        ],
      ),
    );
  }
}

/// A stop's drawing and words. Tapping one logs a prayer that wasn't, and
/// opens anything else.
class _Stop extends ConsumerWidget {
  final DayStop stop;
  const _Stop(this.stop);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final lang = ref.watch(localeProvider).languageCode;
    final her = ref.watch(speaksToHerProvider);
    final now = currentTime(ref);
    final moment = stop.moment;
    final (emoji, text) = switch (stop.kind) {
      StopKind.prayer => (prayerDoodle(stop.id), l10n.get(stop.id)),
      StopKind.azkar => ('🤲', l10n.get('${stop.id}Azkar')),
      StopKind.quran => ('📖', l10n.get('lineQuran')),
      StopKind.meeting => ('🤝', meetingLine(stop.meeting!, l10n)),
      StopKind.task => ('🎯', ref.watch(dailyEntryProvider).mainTask.trim()),
      StopKind.moment => moment!.photo.isNotEmpty && moment.text.isEmpty
          ? ('📷', l10n.get('momentsPhoto'))
          : (moment.emoji.isEmpty ? '✍️' : moment.emoji, momentText(moment, lang, l10n, her: her)),
    };
    final missed = stop.kind == StopKind.prayer && !stop.done && !stop.at!.isAfter(now);

    void tap() {
      if (missed) {
        setFard(context, ref, stop.id, true);
      } else if (stop.kind == StopKind.azkar && !stop.done) {
        AdhkarScreen.open(context, AdhkarTime.values.byName(stop.id));
      } else if (stop.meeting case final m?) {
        AgreedScreen.open(context, m);
      } else {
        _open(
          context,
          switch (stop.kind) {
            StopKind.prayer => 'prayer',
            StopKind.azkar || StopKind.quran => 'quran',
            StopKind.task => 'tasks',
            StopKind.moment => 'moments',
            StopKind.meeting => 'parents',
          },
        );
      }
    }

    return Semantics(
      button: true,
      child: InkWell(
        onTap: tap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 9),
          child: Row(children: [
            EmojiGlyph(emoji, size: 24, color: stop.done ? p.muted : p.ink),
            const SizedBox(width: 10),
            Expanded(
              child: InkText(text,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.titleMedium?.copyWith(color: stop.done ? p.muted : p.ink, height: 1.3)),
            ),
            if (missed) ...[
              const SizedBox(width: 8),
              Text(l10n.get('lineLog'), style: context.text.titleSmall?.copyWith(color: p.pen, fontWeight: FontWeight.w800)),
            ],
          ]),
        ),
      ),
    );
  }
}

enum _Dot { done, missed, now, ahead }

/// The time, the line with its dot, and what happened.
class _Row extends StatelessWidget {
  final String time;
  final _Dot dot;
  final bool first, last;
  final Widget child;
  const _Row({super.key, required this.time, required this.dot, required this.child, this.first = false, this.last = false});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final now = dot == _Dot.now;
    return Stack(
      children: [
        PositionedDirectional(
          top: 0,
          bottom: 0,
          start: 58,
          width: 28,
          child: CustomPaint(painter: _Thread(dot, p.pen, p.muted, p.paper, first: first, last: last)),
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 58,
              child: Padding(
                padding: EdgeInsets.only(top: now ? 14 : 12),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.topStart,
                  child: Text(time,
                      style: now
                          ? context.text.titleSmall?.copyWith(color: p.pen, fontWeight: FontWeight.w800)
                          : context.text.labelMedium?.copyWith(color: p.muted)),
                ),
              ),
            ),
            const SizedBox(width: 36),
            Expanded(child: Padding(padding: EdgeInsets.symmetric(vertical: now ? 6 : 0), child: child)),
          ],
        ),
      ],
    );
  }
}

/// The line itself: inked down to now, and dashed after it.
class _Thread extends CustomPainter {
  final _Dot dot;
  final Color pen, soft, paper;
  final bool first, last;
  const _Thread(this.dot, this.pen, this.soft, this.paper, {required this.first, required this.last});

  @override
  void paint(Canvas canvas, Size size) {
    final x = size.width / 2;
    final now = dot == _Dot.now;
    final y = now ? 24.0 : 21.0;
    final inked = Sketch.pen(pen, width: 2.4), dashed = Sketch.pen(soft, width: 1.6);
    void dashes(double from, double to) {
      for (var d = from; d < to; d += 8) {
        canvas.drawLine(Offset(x, d), Offset(x, (d + 4).clamp(from, to)), dashed);
      }
    }

    if (!first) dot == _Dot.ahead ? dashes(0, y) : canvas.drawLine(Offset(x, 0), Offset(x, y), inked);
    if (!last) now || dot == _Dot.ahead ? dashes(y, size.height) : canvas.drawLine(Offset(x, y), Offset(x, size.height), inked);

    final c = Offset(x, y);
    final r = now ? 9.0 : 6.5;
    final full = now || dot == _Dot.done;
    canvas.drawCircle(c, r, Paint()..color = full ? pen : paper);
    canvas.drawPath(Sketch.circle(c, r, dot.index + 3), Sketch.pen(dot == _Dot.ahead ? soft : pen, width: 1.8));
    if (dot == _Dot.done) {
      canvas.drawPath(
          Path()
            ..moveTo(x - 3, y)
            ..lineTo(x - 0.8, y + 2.6)
            ..lineTo(x + 3.4, y - 2.8),
          Sketch.pen(paper, width: 1.7));
    }
  }

  @override
  bool shouldRepaint(_Thread old) =>
      old.dot != dot || old.pen != pen || old.soft != soft || old.paper != paper || old.first != first || old.last != last;
}
