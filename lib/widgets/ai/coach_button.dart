import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../../l10n/app_localizations.dart';
import '../../logic/coach_quick_actions.dart';
import '../../providers/app_providers.dart';
import '../../providers/coach_persona_provider.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import '../journal/decor.dart';
import '../journal/doodle_icons.dart';
import '../recovery/recovery_sheet.dart';
import '../ui/motion.dart';
import 'ai_widgets.dart' show CoachAvatar, CoachScreen, coachLabelFor, moodForToday;

/// The coach, as a small paper note taped to the page: same paper, tape,
/// handwriting and pencil outline as the rest of the journal.
///
/// It is the app's floating action button, and it had five real problems that
/// are fixed here:
///  1. it bobbed up and down **forever** (WCAG 2.2.2, wasted battery, and the
///     reason `pumpAndSettle` could never settle);
///  2. the only route to the quick actions was a **long press**, hinted at by
///     a Tooltip that needs a mouse — invisible on a phone, and hard for an
///     older hand; there is now a visible 48dp ⋮ button;
///  3. the washi tape painted **outside** the touch target, so the top edge of
///     the button looked tappable and was not;
///  4. a screen reader announced it **twice** (Tooltip + Semantics) and the
///     hint was hardcoded Arabic whatever the language;
///  5. in dark mode it was a bright cream patch on a dark page.
class CoachButton extends ConsumerWidget {
  const CoachButton({super.key});

  /// Long-press opens quick actions (Roamies-style nudge surface):
  /// chat, log mode, +1 water, open salawat — one thumb, no menu dive.
  /// Surf the urge (Bowen & Marlatt): 90s countdown, no lecture.
  void _showUrgeTimer(BuildContext context) {
    final p = context.palette;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: p.card,
      // Scroll-controlled + scrollable, because a bottom sheet is otherwise
      // capped at 9/16 of the screen and a Column inside it overflows. This
      // app lets text scale to 2.0 for older eyes, so "it fits on my phone"
      // is not good enough. See _quickActions below — same reason.
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
      ),
      builder: (sheet) => SafeArea(
        child: SingleChildScrollView(child: _UrgeTimerSheet(palette: p)),
      ),
    );
  }

  Future<void> _quickActions(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    HapticFeedback.mediumImpact();
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: p.card,
      // Without this the sheet is capped at 9/16 of the screen, and the four
      // quick actions plus the title overflowed it on a small phone — a
      // RenderFlex overflow, caught by test/coach_fab_test.dart. With text
      // scaled to 2.0, which this app explicitly supports for older eyes, it
      // overflowed on an ordinary phone too. Scrollable now, so it cannot
      // happen at any size or any text scale.
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
      ),
      builder: (sheetCtx) => SafeArea(
        child: SingleChildScrollView(
          child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: p.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Text(
                l10n.get('coachTitle'),
                style: context.text.titleMedium?.copyWith(color: p.ink, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              for (final action in coachActionsForHour(DateTime.now().hour))
                switch (action) {
                  CoachQuickAction.chat => _QuickAction(
                      emoji: '💬',
                      label: l10n.get('coachTitle'),
                      onTap: () {
                        Navigator.of(sheetCtx).pop();
                        Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CoachScreen()));
                      },
                    ),
                  CoachQuickAction.log => _QuickAction(
                      emoji: '✍️',
                      label: l10n.get('logMode'),
                      onTap: () {
                        Navigator.of(sheetCtx).pop();
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const CoachScreen(initialLogMode: true),
                        ));
                      },
                    ),
                  CoachQuickAction.recovery => _QuickAction(
                      emoji: '🤲',
                      label: l10n.get('recoveryOpen'),
                      onTap: () {
                        Navigator.of(sheetCtx).pop();
                        showRecoverySheet(context);
                      },
                    ),
                  CoachQuickAction.water => _QuickAction(
                      emoji: '💧',
                      label: '+1 ${l10n.get('water')}',
                      onTap: () {
                        Navigator.of(sheetCtx).pop();
                        final e = ref.read(dailyEntryProvider);
                        ref.read(dailyEntryProvider.notifier).updateWaterIntake(e.waterIntake + 1 > 30 ? 30 : e.waterIntake + 1);
                        HapticFeedback.selectionClick();
                      },
                    ),
                  CoachQuickAction.urge => _QuickAction(
                      emoji: '🌊',
                      label: l10n.get('urgeTitle'),
                      onTap: () {
                        Navigator.of(sheetCtx).pop();
                        _showUrgeTimer(context);
                      },
                    ),
                },
            ],
          ),
          ),
        ),
      ),
    );
  }

  /// Paper colours for the note. In the dark theme the old cream (#F4EBDD) was a
  /// bright patch glaring on a dark page — and this note sits at the bottom of
  /// the screen where it is looked at most at night. The dark pair is 11.9:1,
  /// the light one 10.5:1, both far above WCAG AA.
  static const _noteLight = Color(0xFFF4EBDD);
  static const _inkLight = NoteInk.onPaper;
  static const _noteDark = Color(0xFF2A2622);
  static const _inkDark = Color(0xFFEFE3D2);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final dark = context.isDark;
    final paper = dark ? _noteDark : _noteLight;
    final ink = dark ? _inkDark : _inkLight;
    // WCAG 2.2.2: nothing may move by itself for more than five seconds with
    // no way to stop it. The note used to bob up and down forever — which
    // cost a repaint every frame, never let `pumpAndSettle` settle in the
    // tests, and is genuinely unpleasant for anyone with a vestibular
    // disorder. Now it arrives once and then keeps still, and even the
    // arrival is skipped when the system asks for reduced motion.
    final reduceMotion = AppMotion.reduced(context);

    final note = ConstrainedBox(
      // Grandmother test: the coach note is a ≥48dp tap target with a word on
      // it — but capped, so a long persona word at 2.0 text scale on a narrow
      // phone ellipsises instead of covering the whole bottom of the page.
      constraints: BoxConstraints(
        minHeight: 48,
        minWidth: 48,
        maxWidth: (MediaQuery.sizeOf(context).width - 32).clamp(120, 300),
      ),
      child: Transform.rotate(
        angle: -0.05,
        child: Stack(
          // The tape used to be at `top: -2`, i.e. painted *outside* this
          // box: visible, but not part of the touch target, so the top edge of
          // the button looked tappable and was not. It is inside the box now.
          clipBehavior: Clip.none,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: StickyNote(
                color: paper,
                angle: 0,
                curl: true,
                padding: const EdgeInsetsDirectional.fromSTEB(10, 10, 8, 10),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  // Avatar + word are decoration for a screen reader: the
                  // note's own label already says what tapping does. Only
                  // these are excluded — excluding the whole note (as before)
                  // also excluded the ⋮ button, so quick actions were
                  // unreachable with TalkBack/VoiceOver.
                  Flexible(
                    child: ExcludeSemantics(
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        CoachAvatar(size: 38, mood: moodForToday(ref)),
                        const SizedBox(width: 6),
                  // The word on the note is the relationship she picked —
                  // «صاحبتك», «أختك الكبيرة», «جدّتك» — not the product's own
                  // word "Coach". Seeing her answer on the button is what makes
                  // the question worth having asked.
                  Flexible(
                    child: Text(coachLabelFor(l10n, ref.watch(coachPersonaProvider),
                          coachIsFemale: ref.watch(coachIsFemaleProvider)),
                        overflow: TextOverflow.ellipsis,
                        style: context.text.titleLarge?.copyWith(color: ink, fontWeight: FontWeight.w700, height: 1.1)),
                  ),
                      ]),
                    ),
                  ),
                  const SizedBox(width: 2),
                  // The quick actions used to be reachable *only* by a long
                  // press, hinted at by a Tooltip — which needs a mouse and so
                  // does not exist on a phone. For an older user a long press
                  // is both undiscoverable and physically hard, so the sheet
                  // now has a real, visible, 48dp button of its own. The long
                  // press still works, as a shortcut for whoever knows it.
                  Semantics(
                    button: true,
                    label: l10n.get('coachQuickActions'),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      onTap: () => _quickActions(context, ref),
                      child: SizedBox(
                        key: const Key('coachQuickActionsButton'),
                        width: 48,
                        height: 48,
                        child: Doodle(Icons.more_vert_rounded, size: 22, color: ink),
                      ),
                    ),
                  ),
                ]),
              ),
            ),
            const PositionedDirectional(
              top: 0,
              start: 22,
              child: WashiTape(color: Color(0xFF9FB096), width: 46, height: 14, angle: 0.06, pattern: 0),
            ),
          ],
        ),
      ),
    );

    // One semantics node for the whole note. There used to be both a Tooltip
    // and a Semantics label with the same words, so a screen reader announced
    // the coach twice — and the hint was hardcoded Arabic in every language.
    void openChat() =>
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CoachScreen()));
    // The semantics node carries the actions itself: before, it was a label
    // wrapped around ExcludeSemantics, so a screen reader announced a button
    // whose double-tap activate did nothing at all. explicitChildNodes keeps
    // the ⋮ quick-actions button as its own reachable node beside it.
    final tappable = Semantics(
      key: const Key('coachSemantics'),
      button: true,
      explicitChildNodes: true,
      label: '${l10n.get('coachOpenChat')} — ${l10n.get('coachLongPressHint')}',
      onTap: openChat,
      onLongPress: () => _quickActions(context, ref),
      child: TapScale(
        onTap: openChat,
        onLongPress: () => _quickActions(context, ref),
        child: note,
      ),
    );

    // First-time discovery: the ⋮ quick actions are invisible until known.
    // One small dismissible hint, shown once, never again after a tap or ✕.
    final withHint = ValueListenableBuilder<Box>(
      valueListenable: Hive.box('settings').listenable(keys: const ['coachHintSeen']),
      builder: (context, box, _) {
        if (box.get('coachHintSeen') == true) return tappable;
        void seen() => box.put('coachHintSeen', true);
        return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
          Semantics(
            button: true,
            label: l10n.get('coachLongPressHint'),
            child: InkWell(
              key: const Key('coachHintChip'),
              borderRadius: BorderRadius.circular(AppRadius.pill),
              onTap: () {
                seen();
                _quickActions(context, ref);
              },
              child: Container(
                constraints: BoxConstraints(
                    minHeight: 48, maxWidth: (MediaQuery.sizeOf(context).width - 32).clamp(120, 320)),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(color: paper, borderRadius: BorderRadius.circular(AppRadius.pill)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Flexible(
                    child: Text('⋮ ${l10n.get('coachLongPressHint')}',
                        overflow: TextOverflow.ellipsis,
                        style: context.text.bodySmall?.copyWith(color: ink, fontWeight: FontWeight.w700)),
                  ),
                  const SizedBox(width: 6),
                  InkWell(
                    key: const Key('coachHintDismiss'),
                    onTap: seen,
                    child: SizedBox(
                        width: 48,
                        height: 48,
                        child: Center(child: Text('✕', style: TextStyle(color: ink, fontSize: 16))),
                      ),
                  ),
                ]),
              ),
            ),
          ),
          const SizedBox(height: 6),
          tappable,
        ]);
      },
    );
    if (reduceMotion) return withHint;
    // Arrives once, then stays put for good. TweenAnimationBuilder is used
    // rather than a looping effect precisely because it animates from begin to
    // end a single time and is then completely inert — the flutter_animate
    // chain it replaced was still shifting the note seconds later, which is
    // exactly the "moving forever" problem this button was reported for.
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
      child: withHint,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(offset: Offset(0, (1 - t) * 14), child: child),
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  final String emoji;
  final String label;
  final VoidCallback onTap;
  const _QuickAction({required this.emoji, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    // A plain InkWell rather than a ListTile: the sheet paints its own opaque
    // background, and a ListTile drawn over one throws "background color or
    // ink splashes may be invisible". This also makes the row an explicit
    // ≥48dp target, which is what the grandmother test asks for.
    return Semantics(
      button: true,
      label: label,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.sm),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 52),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
          child: Row(
            children: [
              Text(emoji, style: const TextStyle(fontSize: 22)),
              const SizedBox(width: 12),
              Expanded(
                child: Text(label, style: context.text.titleSmall?.copyWith(color: p.ink)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 90-second urge timer — breathing cue, then done. No guilt (Bowen & Marlatt).
class _UrgeTimerSheet extends StatefulWidget {
  final AppPalette palette;
  const _UrgeTimerSheet({required this.palette});

  @override
  State<_UrgeTimerSheet> createState() => _UrgeTimerSheetState();
}

class _UrgeTimerSheetState extends State<_UrgeTimerSheet> {
  int _left = 90;

  @override
  void initState() {
    super.initState();
    _tick();
  }

  Future<void> _tick() async {
    while (_left > 0 && mounted) {
      await Future<void>.delayed(const Duration(seconds: 1));
      if (!mounted) return;
      setState(() => _left--);
      if (_left == 0) HapticFeedback.mediumImpact();
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final ar = Localizations.localeOf(context).languageCode != 'en';
    final m = _left ~/ 60;
    final s = (_left % 60).toString().padLeft(2, '0');
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(ar ? 'مهلة الرغبة' : 'Ride the urge',
                style: context.text.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Text(
              ar ? 'تنفّس ببطء — الموجة بتعدّي بعد كم ثانية' : 'Breathe slowly — the wave passes in a minute',
              textAlign: TextAlign.center,
              style: context.text.bodyMedium?.copyWith(color: p.muted, height: 1.4),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: 140,
              height: 140,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  CircularProgressIndicator(
                    value: _left / 90,
                    strokeWidth: 8,
                    color: p.pen,
                    backgroundColor: p.border,
                  ),
                  Text(
                    '$m:$s',
                    style: context.text.displaySmall?.copyWith(fontWeight: FontWeight.w800),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                style: FilledButton.styleFrom(backgroundColor: p.pen, foregroundColor: p.card),
                child: Text(ar ? 'تمام، عدّيت' : 'I’m okay now'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
