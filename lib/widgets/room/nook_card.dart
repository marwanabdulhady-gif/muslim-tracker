import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/together_lines.dart';
import '../../factories/section_factory.dart';
import '../../l10n/app_localizations.dart';
import '../../logic/ambience.dart';
import '../../logic/day_score.dart' show fardPrayers;
import '../../logic/prayer_schedule.dart';
import '../../logic/together.dart';
import '../../providers/app_providers.dart';
import '../../providers/companion_provider.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import '../dashboard/prayer_widgets.dart' show fmtLeft, fmtTime, setFard;
import '../illustrations/base.dart';
import '../journal/doodle_icons.dart';
import '../journal/ink_text.dart';
import '../journal/sketch.dart';
import '../ui/motion.dart';
import '../ui/paper_button.dart';

/// The card that stands up in front of a corner: what the day holds there, the
/// quickest way to do it, and the whole of the section behind one tap.
class NookCard extends ConsumerWidget {
  final List<SectionDef> sections;
  final SectionDef open;
  final bool whole; // the section itself, rather than the short card
  final double high; // when it's whole
  final ValueChanged<String> onSection;
  final ValueChanged<Deed> onDeed;
  final VoidCallback onWhole;
  const NookCard({super.key, required this.sections, required this.open, required this.whole, required this.high, required this.onSection, required this.onDeed, required this.onWhole});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette, l10n = AppLocalizations.of(context);
    final deed = ref.watch(deedProvider(open.id)), resting = ref.watch(ambienceProvider).resting;
    final lang = ref.watch(localeProvider).languageCode, her = ref.watch(speaksToHerProvider);
    final lanterns = open.id == 'prayer' && !resting;
    return SketchBorder(
      color: p.border,
      fill: p.card,
      seed: 21,
      padding: EdgeInsets.fromLTRB(whole ? 2 : 16, 12, whole ? 2 : 16, 12), // a section has margins of its own
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (sections.length > 1) ...[
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.symmetric(horizontal: whole ? 14 : 0),
            child: Row(children: [
              for (final s in sections)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 6),
                  child: _Tab(s, open: s.id == open.id, onTap: () => onSection(s.id)),
                ),
            ]),
          ),
          const SizedBox(height: 10),
        ],
        if (whole)
          SizedBox(height: high, child: SingleChildScrollView(key: ValueKey(open.id), padding: const EdgeInsets.only(bottom: 20), child: Builder(builder: open.build)))
        else ...[
          Row(children: [
            // its open tab names it already
            if (sections.length == 1) ...[
              Expanded(child: Text(open.title, style: context.text.titleLarge?.copyWith(color: p.ink, height: 1.25))),
              const SizedBox(width: 8),
            ],
            Flexible(child: _Note(open, lanterns: lanterns)),
          ]),
          const SizedBox(height: 10),
          if (lanterns) const _Lanterns() else if (open.id == 'water') const _Glasses() else _Way(open),
          const SizedBox(height: 12),
        ],
        Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, spacing: 10, runSpacing: 6, children: [
          if (deed != null && !whole)
            PaperButton(label: deedWords[deed]!.ask.of(lang, her: her), filled: true, color: const Color(0xFF3F6350), onTap: () => onDeed(deed)),
          TextButton(
            onPressed: onWhole,
            child: Text(l10n.get(whole ? 'roomLess' : 'roomMore'), style: context.text.titleSmall?.copyWith(color: p.pen)),
          ),
        ]),
      ]),
    );
  }
}

class _Tab extends StatelessWidget {
  final SectionDef def;
  final bool open;
  final VoidCallback onTap;
  const _Tab(this.def, {required this.open, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      button: true,
      selected: open,
      child: TapScale(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: open ? def.color.withValues(alpha: 0.18) : p.cardAlt,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: open ? def.color : p.border, width: open ? 1.6 : 1),
          ),
          child: Text(def.title, style: context.text.labelLarge?.copyWith(color: open ? p.ink : p.muted, height: 1.2)),
        ),
      ),
    );
  }
}

/// How the section stands, in a few words.
class _Note extends ConsumerWidget {
  final SectionDef def;
  final bool lanterns;
  const _Note(this.def, {required this.lanterns});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    var text = def.summary;
    if (lanterns && DateUtils.isSameDay(ref.watch(currentDateProvider), ref.watch(timeProvider))) {
      final l10n = AppLocalizations.of(context), s = ref.watch(scheduleProvider), now = currentTime(ref);
      final current = s.currentFard(now), next = s.nextFard(now);
      if (current != null && ref.watch(dailyEntryProvider).prayerStatus[current]?.fard != true) {
        text = '${l10n.get(current)}: ${l10n.get('roomLeft')} ${fmtLeft(s.windowOf(current)!.$2.difference(now), l10n)}';
      } else if (next != null) {
        text = '${l10n.get(next)} ${fmtTime(s.timeOf(next)!, ref.watch(localeProvider).languageCode)}';
      }
    }
    return InkText(text, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.text.bodyMedium?.copyWith(color: context.palette.muted, height: 1.3));
  }
}

/// The day's five prayers as lanterns; a tap lights one, or puts it out again.
class _Lanterns extends ConsumerWidget {
  const _Lanterns();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette, l10n = AppLocalizations.of(context);
    final status = ref.watch(dailyEntryProvider).prayerStatus, s = ref.watch(scheduleProvider), now = currentTime(ref);
    final current = s.currentFard(now);
    return Row(children: [
      for (final k in fardPrayers)
        Expanded(
          child: Builder(builder: (context) {
            final lit = status[k]?.fard == true, come = !now.isBefore(s.timeOf(k)!);
            return Semantics(
              button: come,
              checked: lit,
              label: l10n.get(k),
              excludeSemantics: true,
              child: TapScale(
                onTap: come
                    ? () {
                        HapticFeedback.lightImpact();
                        setFard(context, ref, k, !lit);
                      }
                    : null,
                child: Column(children: [
                  CustomPaint(size: const Size(36, 48), painter: _LanternPainter(lit: lit, now: k == current)),
                  const SizedBox(height: 3),
                  FittedBox(fit: BoxFit.scaleDown, child: Text(l10n.get(k), style: context.text.labelLarge?.copyWith(color: k == current || lit ? p.ink : p.muted))),
                ]),
              ),
            );
          }),
        ),
    ]);
  }
}

class _LanternPainter extends CustomPainter {
  final bool lit, now;
  const _LanternPainter({required this.lit, required this.now});

  @override
  void paint(Canvas c, Size s) {
    final m = s.width / 2, heart = Offset(m, 28);
    if (lit) c.drawCircle(heart, 24, Paint()..shader = const RadialGradient(colors: [Color(0x99FFC24A), Color(0x00FFC24A)]).createShader(Rect.fromCircle(center: heart, radius: 24)));
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeJoin = StrokeJoin.round
      ..color = lit || now ? const Color(0xFF8A5A20) : const Color(0x997A6B54);
    final body = Path()
      ..moveTo(m - 7, 16)
      ..lineTo(m + 7, 16)
      ..lineTo(m + 11, 26)
      ..lineTo(m + 6, 40)
      ..lineTo(m - 6, 40)
      ..lineTo(m - 11, 26)
      ..close();
    c
      ..drawPath(body, Paint()..color = lit ? const Color(0xFFFFD36B) : const Color(0x22B07A2A))
      ..drawPath(body, pen)
      ..drawPath(
          Path()
            ..moveTo(m - 7, 16)
            ..quadraticBezierTo(m, 4, m + 7, 16),
          pen)
      ..drawCircle(Offset(m, 6), 3, pen)
      ..drawLine(Offset(m - 7, 44), Offset(m + 7, 44), pen);
  }

  @override
  bool shouldRepaint(_LanternPainter old) => old.lit != lit || old.now != now;
}

/// Eight glasses; the next empty one is filled by a tap, the last full one
/// emptied.
class _Glasses extends ConsumerWidget {
  const _Glasses();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cups = ref.watch(dailyEntryProvider).waterIntake;
    return Row(children: [
      for (var i = 0; i < 8; i++)
        Expanded(
          child: TapScale(
            onTap: () {
              HapticFeedback.lightImpact();
              ref.read(dailyEntryProvider.notifier).updateWaterIntake(i < cups ? i : i + 1);
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 2),
              child: TweenAnimationBuilder(
                tween: Tween(end: i < cups ? 1.0 : 0.0),
                duration: AppMotion.slow,
                builder: (context, v, _) => CustomPaint(size: const Size(30, 44), painter: _GlassPainter(v)),
              ),
            ),
          ),
        ),
    ]);
  }
}

class _GlassPainter extends CustomPainter {
  final double full;
  const _GlassPainter(this.full);

  @override
  void paint(Canvas c, Size s) {
    Path glass(double top) => Path()..addPolygon([Offset(2 + top * 4, s.height * top), Offset(s.width - 2 - top * 4, s.height * top), Offset(s.width - 6, s.height - 2), Offset(6, s.height - 2)], true);
    if (full > 0) c.drawPath(glass(1 - 0.8 * full), Paint()..color = const Color(0xFF7DBBE0));
    c.drawPath(
        glass(0.04),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeJoin = StrokeJoin.round
          ..color = const Color(0xFF4F87AB));
  }

  @override
  bool shouldRepaint(_GlassPainter old) => old.full != full;
}

/// Any other section: its picture, and how far along it is.
class _Way extends StatelessWidget {
  final SectionDef def;
  const _Way(this.def);

  @override
  Widget build(BuildContext context) {
    final p = context.palette, done = def.progress ?? 0;
    return Row(children: [
      if (def.painter case final painter?) Illustration(painter: painter, color: def.color, size: 62, done: done >= 1) else EmojiGlyph(def.emoji ?? '📝', size: 44),
      const SizedBox(width: 14),
      Expanded(
        child: def.progress == null
            ? const SizedBox(height: 10)
            : ClipRRect(borderRadius: BorderRadius.circular(6), child: LinearProgressIndicator(value: done.clamp(0.0, 1.0), minHeight: 9, color: def.color, backgroundColor: p.border.withValues(alpha: 0.45))),
      ),
    ]);
  }
}
