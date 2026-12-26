import 'package:flutter/material.dart';
import '../journal/doodle_icons.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../logic/cycle_care.dart';
import '../../models/user_role.dart';
import '../../providers/app_providers.dart';
import '../../providers/cycle_provider.dart';
import '../../providers/rukhsah_provider.dart';
import '../../providers/self_care_provider.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import '../illustrations/animated_emoji.dart';
import '../journal/paper.dart';
import '../journal/sketch.dart';
import '../ui/cards.dart';

/// Her days — a gentle layer that talks to her kindly, helps her look after
/// herself, and keeps her from being hard on herself or on her husband.
///
/// The design comes from four things, not from taste:
///
///  * **No "normal", no "late", no red.** Cycle apps that assume a textbook
///    cycle and mark the rest *late* are exactly where women with an
///    irregular cycle (PCOS is common) stop being helped and start being
///    judged. So this card shows what *she* logged and never issues a verdict.
///  * **The kind line is the feature.** Self-compassion was found to mediate
///    negative menstrual attitudes and PMS severity; a softer self-attitude
///    measurably lowers the distress. So there is a line every day, on the
///    day page, without her having to open anything.
///  * **The partner.** Supportive partner → self-care; unsupportive partner →
///    self-blame. So for a married *or engaged* woman there is one sentence
///    she can say and one small thing he can do. Never a lecture at him.
///  * **Islam, gently.** Her body is pure — said as an affirmation, never as
///    a denial, because the word for the thing being denied is itself an
///    insult in Arabic custom and has no business on her screen at all. Prayer
///    is lifted in these days with no making it up, dhikr and dua stay open by
///    agreement, and stepping back in obedience carries reward. That is the
///    opposite of guilt, so it is said plainly.
///
/// Everything is local and private: a single Hive key that the cloud backup
/// deliberately does not include.
class CycleSection extends ConsumerWidget {
  final int index;
  const CycleSection({super.key, this.index = 0});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return SectionCard(
      index: index,
      title: l10n.get('cycleTitle'),
      subtitle: l10n.get('cycleSubtitle'),
      emoji: '🌙',
      color: CategoryColors.pamper,
      paper: PaperKind.dots,
      child: const CycleCard(),
    );
  }
}

/// The plum used for this section. As *text* the raw accent is only 3.2:1 on
/// its own tint, so labels use the readable ink instead (see [CategoryColors]).
Color _ink(BuildContext context) =>
    context.isDark ? CategoryColors.pamperInkDark : CategoryColors.pamperInk;

/// Marks or unmarks [day] as one of her days, and keeps the app's existing
/// rukhsah flag in step when that day is today — so the streak grace and the
/// reframed worship the app already has start working, without a second
/// switch for her to find.
Future<void> setPeriodDay(WidgetRef ref, DateTime day, bool on) async {
  HapticFeedback.selectionClick();
  await ref.read(cycleProvider.notifier).setDay(day, on);
  if (DateUtils.isSameDay(day, DateTime.now())) {
    ref.read(rukhsahProvider.notifier).set(on);
  }
}

/// A short kind line for today, for the top of the day page.
///
/// This is the "gentle message" she asked for: it appears by itself, needs no
/// tap, and is only shown on the days it is actually meant for.
class CycleGentleNote extends ConsumerWidget {
  const CycleGentleNote({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final role = ref.watch(userRoleProvider);
    if (role != UserRole.adultFemale) return const SizedBox.shrink();
    final log = ref.watch(cycleProvider);
    final today = DateTime.now();
    final phase = cyclePhaseOn(log, today);
    // Only speak up when there is something to be gentle about: her days, the
    // days just after, or the soft heads-up she asked for. Silence otherwise —
    // a card that appears every single day stops being kind and starts being
    // nagging.
    final headsUp = maybeNearStart(log, today);
    if (phase != CyclePhase.period && phase != CyclePhase.after && !headsUp) {
      return const SizedBox.shrink();
    }

    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    const color = CategoryColors.pamper;
    final ink = _ink(context);
    final line = l10n.get(cycleLineKeyFor(phase, today));

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.gutter, 6, AppSpace.gutterEnd, 0),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: color.withValues(alpha: context.isDark ? 0.16 : 0.10),
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: color.withValues(alpha: 0.45), width: 1.2),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Text('🌙', style: TextStyle(fontSize: 18)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.get('cycleGentleNoteTitle'),
                    style: context.text.labelLarge?.copyWith(color: ink, fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              line,
              style: context.text.bodyMedium?.copyWith(color: p.ink, fontWeight: FontWeight.w600, height: 1.45),
            ),
            if (headsUp) ...[
              const SizedBox(height: 6),
              Text(
                l10n.get('cycleHeadsUp'),
                style: context.text.bodySmall?.copyWith(color: p.muted, height: 1.35),
              ),
            ],
            const SizedBox(height: 4),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                onPressed: () {
                  HapticFeedback.selectionClick();
                  ref.read(cycleOpenRequestProvider.notifier).state = true;
                },
                style: TextButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                child: Text(
                  l10n.get('cycleOpen'),
                  style: context.text.labelLarge?.copyWith(color: ink, fontWeight: FontWeight.w800),
                ),
              ),
            ),
            // Revealed text is never replaced, only ever accompanied: the
            // Arabic is always shown, and its meaning sits underneath. This
            // used to be Arabic-only, so an English reader — a revert, say —
            // got this section with all of its Islam quietly removed.
            Text(
              l10n.get('cycleBodyRightAr'),
              textAlign: TextAlign.center,
              textDirection: TextDirection.rtl,
              style: context.text.labelSmall?.copyWith(color: p.muted, height: 1.6),
            ),
            Text(
              l10n.get('cycleBodyRightTr'),
              textAlign: TextAlign.center,
              style: context.text.labelSmall?.copyWith(color: p.muted, height: 1.4),
            ),
          ],
        ),
      ),
    );
  }
}

/// Set to true when she taps "open your days" on the gentle note, so the care
/// section can scroll to / highlight the cycle block. Kept trivial on purpose.
final cycleOpenRequestProvider = StateProvider<bool>((ref) => false);

/// The three blocks themselves.
class CycleCard extends ConsumerWidget {
  const CycleCard({super.key});

  static const _color = CategoryColors.pamper;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final log = ref.watch(cycleProvider);
    final careCtx = ref.watch(careContextProvider);
    final today = DateTime.now();
    final phase = cyclePhaseOn(log, today);
    final isPeriodToday = log.isPeriodDay(today);
    final since = daysSinceLastPeriod(log, today);
    final dayNo = dayOfPeriod(log, today);
    final headsUp = maybeNearStart(log, today);
    final ink = _ink(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ---------- 1) Today: one big tap ----------
        _Note(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Title(l10n.get('cycleTodayTitle')),
              const SizedBox(height: 10),
              Semantics(
                button: true,
                selected: isPeriodToday,
                label: l10n.get('cycleMarkOn'),
                child: InkWell(
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  onTap: () async {
                    final next = !isPeriodToday;
                    await setPeriodDay(ref, today, next);
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        duration: const Duration(seconds: 4),
                        content: Text(l10n.get(next ? 'cycleMarkedDone' : 'cycleUnmarkedDone')),
                      ),
                    );
                  },
                  child: AnimatedContainer(
                    duration: AppMotion.perhaps(context, const Duration(milliseconds: 240)),
                    constraints: const BoxConstraints(minHeight: 56),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: isPeriodToday ? _color.withValues(alpha: 0.18) : p.paper,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      border: Border.all(color: isPeriodToday ? _color : p.border, width: isPeriodToday ? 2 : 1.2),
                    ),
                    child: Row(
                      children: [
                        AnimatedEmoji(
                          '🌙',
                          motion: isPeriodToday ? EmojiMotion.pulse : EmojiMotion.wiggle,
                          size: 26,
                          active: isPeriodToday,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            l10n.get('cycleMarkOn'),
                            style: context.text.titleMedium?.copyWith(
                              color: isPeriodToday ? ink : p.ink,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        Icon(
                          isPeriodToday ? Icons.check_circle_rounded : Icons.circle_outlined,
                          size: 24,
                          color: isPeriodToday ? ink : p.muted,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              // Where she stands — stated plainly, never as a verdict.
              Text(
                dayNo != null
                    ? l10n.get('cycleDayN').replaceAll('{n}', '$dayNo')
                    : since == null
                        ? l10n.get('cycleNeverLogged')
                        : since == 0
                            ? l10n.get('cycleLastLoggedToday')
                            : l10n.get('cycleLastLogged').replaceAll('{n}', '$since'),
                style: context.text.bodyMedium?.copyWith(color: p.muted, height: 1.4),
              ),
              if (headsUp) ...[
                const SizedBox(height: 6),
                Text(
                  l10n.get('cycleHeadsUp'),
                  style: context.text.bodyMedium?.copyWith(color: ink, fontWeight: FontWeight.w700, height: 1.4),
                ),
              ],
              const SizedBox(height: 10),
              // The kind line, always — this is the heart of the card.
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                decoration: BoxDecoration(
                  color: _color.withValues(alpha: context.isDark ? 0.16 : 0.10),
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: Text(
                  l10n.get(cycleLineKeyFor(phase, today)),
                  style: context.text.bodyMedium?.copyWith(color: p.ink, fontWeight: FontWeight.w700, height: 1.5),
                ),
              ),
              const SizedBox(height: 8),
              // Opt-in, and easy to turn off — some women told researchers
              // plainly that they do not want notifications.
              //
              // A plain Row + Switch rather than a SwitchListTile: the note it
              // sits in paints its own opaque paper, and a ListTile drawn over
              // one throws "background color or ink splashes may be invisible".
              // It also lets us make the whole row a ≥48dp tap target, so the
              // label is tappable too, not only the small switch.
              Semantics(
                toggled: log.gentleHeadsUp,
                label: l10n.get('cycleHeadsUpToggle'),
                child: InkWell(
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  onTap: () {
                    HapticFeedback.selectionClick();
                    ref.read(cycleProvider.notifier).setGentleHeadsUp(!log.gentleHeadsUp);
                  },
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 48),
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            l10n.get('cycleHeadsUpToggle'),
                            style: context.text.bodyMedium?.copyWith(color: p.ink, height: 1.35),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Switch(
                          value: log.gentleHeadsUp,
                          activeThumbColor: _color,
                          onChanged: (v) {
                            HapticFeedback.selectionClick();
                            ref.read(cycleProvider.notifier).setGentleHeadsUp(v);
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Text(
                l10n.get('cyclePrivate'),
                style: context.text.bodySmall?.copyWith(color: p.muted, height: 1.35),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // ---------- 2) Her body & her worship ----------
        _Note(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Title(l10n.get('cycleCareTitle')),
              const SizedBox(height: 10),
              _TileGrid(
                children: [
                  for (final s in cycleCareSteps)
                    _SmallTile(emoji: s.emoji, label: l10n.get(s.key)),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                l10n.get('cycleNotMedical'),
                style: context.text.bodySmall?.copyWith(color: p.muted, height: 1.35),
              ),
              const SizedBox(height: 16),
              _Title(l10n.get('cycleWorshipTitle')),
              const SizedBox(height: 8),
              // Said plainly, because women arrive carrying this fear.
              _Assurance(l10n.get('cycleBodyPure'), ink: ink, color: _color),
              const SizedBox(height: 6),
              _Assurance(l10n.get('cycleNoQada'), ink: ink, color: _color),
              const SizedBox(height: 6),
              _Assurance(l10n.get('cycleReward'), ink: ink, color: _color),
              const SizedBox(height: 12),
              _TileGrid(
                children: [
                  for (final w in cycleWorshipTiles)
                    _SmallTile(emoji: w.emoji, label: l10n.get(w.key)),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                l10n.get('cycleDhikrAr'),
                textAlign: TextAlign.center,
                textDirection: TextDirection.rtl,
                style: context.text.titleSmall?.copyWith(color: p.muted, height: 1.7),
              ),
              Text(
                l10n.get('cycleDhikrTr'),
                textAlign: TextAlign.center,
                style: context.text.labelSmall?.copyWith(color: p.muted, height: 1.4),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // ---------- 3) Home, husband, work — and being kind about it ----------
        _Note(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Title(l10n.get('cycleLoadTitle')),
              const SizedBox(height: 8),
              Text(
                l10n.get(cycleLoadKeyFor(hasKids: careCtx.hasKids, hasWork: careCtx.hasWork)),
                style: context.text.bodyMedium?.copyWith(color: p.ink, height: 1.5, fontWeight: FontWeight.w600),
              ),
              if (showPartnerBlock(married: careCtx.married, engaged: careCtx.engaged)) ...[
                const SizedBox(height: 16),
                _Title(l10n.get('cyclePartnerTitle')),
                const SizedBox(height: 4),
                Text(
                  l10n.get('cyclePartnerSub'),
                  style: context.text.bodyMedium?.copyWith(color: p.muted, height: 1.45),
                ),
                const SizedBox(height: 12),
                Text(
                  l10n.get('cycleSayTitle'),
                  style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 6),
                for (final k in cycleSayLines) _Quote(l10n.get(k), ink: ink, color: _color),
                const SizedBox(height: 12),
                Text(
                  l10n.get('cycleHeTitle'),
                  style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 6),
                for (final k in cycleHeLines) _DoLine(l10n.get(k), ink: ink),
              ],
              const SizedBox(height: 12),
              Text(
                l10n.get('cycleVerseAr'),
                textAlign: TextAlign.center,
                textDirection: TextDirection.rtl,
                style: context.text.titleSmall?.copyWith(color: p.muted, height: 1.7),
              ),
              Text(
                l10n.get('cycleVerseTr'),
                textAlign: TextAlign.center,
                style: context.text.labelSmall?.copyWith(color: p.muted, height: 1.4),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ------------------------------------------------------------------ pieces

class _Title extends StatelessWidget {
  final String text;
  const _Title(this.text);

  @override
  Widget build(BuildContext context) => Text(
        text,
        style: context.text.titleMedium?.copyWith(fontWeight: FontWeight.w800),
      );
}

class _Note extends StatelessWidget {
  final Widget child;
  const _Note({required this.child});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SketchBorder(
      color: p.border,
      width: 1.3,
      seed: 23,
      fill: p.card,
      child: Padding(padding: const EdgeInsets.all(14), child: child),
    );
  }
}

class _TileGrid extends StatelessWidget {
  final List<Widget> children;
  const _TileGrid({required this.children});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      const gap = 10.0;
      final n = children.length;
      final cols = n <= 2 ? 2 : 3;
      final w = (c.maxWidth - gap * (cols - 1)) / cols;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [for (final child in children) SizedBox(width: w, child: child)],
      );
    });
  }
}

/// A quiet tile — these are suggestions, not checkboxes, so they carry no
/// tick and no state. Nothing here can be "not done".
class _SmallTile extends StatelessWidget {
  final String emoji;
  final String label;
  const _SmallTile({required this.emoji, required this.label});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      constraints: const BoxConstraints(minHeight: 60),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
      decoration: BoxDecoration(
        color: p.paper,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: Border.all(color: p.border, width: 1.1),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(emoji, style: const TextStyle(fontSize: 22)),
          const SizedBox(height: 4),
          Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: context.text.labelLarge?.copyWith(color: p.ink, fontWeight: FontWeight.w600, height: 1.25),
          ),
        ],
      ),
    );
  }
}

/// One calm statement of reassurance — with a soft mark, not a warning icon.
class _Assurance extends StatelessWidget {
  final String text;
  final Color ink;
  final Color color;
  const _Assurance(this.text, {required this.ink, required this.color});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: context.isDark ? 0.14 : 0.09),
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Doodle(Icons.favorite_rounded, size: 16, color: ink),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: context.text.bodyMedium?.copyWith(color: p.ink, height: 1.45, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

/// A sentence she can borrow. Set apart like a quote on the page.
class _Quote extends StatelessWidget {
  final String text;
  final Color ink;
  final Color color;
  const _Quote(this.text, {required this.ink, required this.color});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 12, 10),
        decoration: BoxDecoration(
          color: color.withValues(alpha: context.isDark ? 0.14 : 0.08),
          borderRadius: BorderRadius.circular(AppRadius.sm),
          border: BorderDirectional(start: BorderSide(color: ink, width: 3)),
        ),
        child: Text(
          text,
          style: context.text.bodyMedium?.copyWith(color: p.ink, height: 1.5, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}

/// A small concrete thing he can do.
class _DoLine extends StatelessWidget {
  final String text;
  final Color ink;
  const _DoLine(this.text, {required this.ink});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Doodle(Icons.circle, size: 8, color: ink),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: context.text.bodyMedium?.copyWith(color: p.ink, height: 1.45),
            ),
          ),
        ],
      ),
    );
  }
}
