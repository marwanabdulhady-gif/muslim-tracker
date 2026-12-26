import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../logic/self_care.dart';
import '../../providers/app_providers.dart';
import '../../providers/self_care_provider.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import '../illustrations/animated_emoji.dart';
import '../journal/doodle_icons.dart';
import '../journal/paper.dart';
import '../journal/sketch.dart';
import '../ui/cards.dart';

/// Self-care + pamper + balance for women.
///
/// Design (from research, not guesswork):
///  - Islamic: «وإن لجسدك عليك حقًا» (رواه البخاري) — your body has a right
///    over you, so resting and looking after it is worship, not vanity.
///  - Working mothers: the "second shift" drains time and energy, and the
///    feeling that goes with it is guilt — so this section is built out of
///    tiny, optional steps. Nothing here can break a streak.
///  - Beauty-app rhythm: a manicure is every 2–3 weeks, a pedicure every
///    4–6 weeks — logged as "last done", never as a missed day.
///  - Private and local (settings box). Rukhsah days are fine here too.
class CareSection extends ConsumerWidget {
  final int index;
  const CareSection({super.key, this.index = 0});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return SectionCard(
      index: index,
      title: l10n.get('careTitle'),
      subtitle: l10n.get('careSubtitle'),
      emoji: '💅',
      color: CategoryColors.pamper,
      paper: PaperKind.dots,
      child: const CareCard(),
    );
  }
}

/// The three blocks themselves (also used by tests and the settings preview).
class CareCard extends ConsumerWidget {
  const CareCard({super.key});

  static const _color = CategoryColors.pamper;

  /// [CategoryColors.pamper] as *text* is only 3.2:1 on its own tint — fine for
  /// fills and borders, not for a 14px label. [CategoryColors.pamperInk] is the
  /// same plum pushed dark enough to clear WCAG AA (5.4:1 light / 7.5:1 dark),
  /// because a tile a grandmother cannot read is not really a big button.
  static Color _accentInk(BuildContext context) =>
      context.isDark ? CategoryColors.pamperInkDark : CategoryColors.pamperInk;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    // One source of truth for the language: the same one the labels came from.
    final lang = l10n.locale.languageCode;
    final careCtx = ref.watch(careContextProvider);
    final rhythm = ref.watch(careRhythmProvider);
    final roleTasks = ref.watch(roleTasksProvider);
    final notifier = ref.read(dailyEntryProvider.notifier);
    final now = DateTime.now();
    final ar = lang != 'en';

    bool tick(String key) => roleTasks[key] == true;
    void setTick(String key, bool v) {
      HapticFeedback.selectionClick();
      notifier.updateRoleTask(key, v);
    }

    final balVisible = balanceAreasFor(careCtx);
    final tickedToday = [
      for (final e in roleTasks.entries)
        if (e.value) e.key,
    ];
    final balDone = balanceDone(tickedToday, careCtx);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ---------- 1) Daily gentle care (always optional) ----------
        _Note(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _BlockTitle(l10n.get('careDailyTitle')),
              const SizedBox(height: 4),
              Text(
                l10n.get('careBodyRight'),
                style: context.text.bodyMedium?.copyWith(color: p.muted, height: 1.45),
              ),
              const SizedBox(height: 12),
              _TileGrid(
                children: [
                  _CareTile(
                    emoji: '🧴',
                    label: l10n.get('careSkinAm'),
                    active: tick(CareDaily.skinAm),
                    color: _color,
                    inkColor: _accentInk(context),
                    onTap: () => setTick(CareDaily.skinAm, !tick(CareDaily.skinAm)),
                  ),
                  _CareTile(
                    emoji: '🌙',
                    label: l10n.get('careSkinPm'),
                    active: tick(CareDaily.skinPm),
                    color: _color,
                    inkColor: _accentInk(context),
                    onTap: () => setTick(CareDaily.skinPm, !tick(CareDaily.skinPm)),
                  ),
                  _CareTile(
                    emoji: '💅',
                    label: l10n.get('carePamper'),
                    active: tick(CareDaily.pamper),
                    color: _color,
                    inkColor: _accentInk(context),
                    onTap: () => setTick(CareDaily.pamper, !tick(CareDaily.pamper)),
                  ),
                  _CareTile(
                    emoji: '😴',
                    label: l10n.get('careRest'),
                    active: tick(CareDaily.rest),
                    color: _color,
                    inkColor: _accentInk(context),
                    onTap: () => setTick(CareDaily.rest, !tick(CareDaily.rest)),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                l10n.get('careSkipOk'),
                style: context.text.bodySmall?.copyWith(color: p.muted, height: 1.35),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // ---------- 2) Pamper rhythm (not a streak) ----------
        _Note(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _BlockTitle(l10n.get('careRhythmTitle')),
              const SizedBox(height: 4),
              Text(
                l10n.get('careRhythmSub'),
                style: context.text.bodyMedium?.copyWith(color: p.muted, height: 1.45),
              ),
              const SizedBox(height: 12),
              for (final k in TreatmentKind.values) ...[
                _RhythmRow(
                  kind: k,
                  title: l10n.get(k.l10nKey),
                  status: treatmentStatusLine(k, rhythm, now, lang),
                  due: rhythm.isDue(k, now),
                  dueSoon: rhythm.isDueSoon(k, now),
                  color: _color,
                  inkColor: _accentInk(context),
                  doneLabel: l10n.get('careDidIt'),
                  onDone: () async {
                    HapticFeedback.selectionClick();
                    await ref.read(careRhythmProvider.notifier).markDone(k);
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(SnackBar(
                        duration: const Duration(seconds: 6),
                        content: Text('${l10n.get(k.l10nKey)} — ${l10n.get('careLoggedToday')}'),
                        action: SnackBarAction(
                          label: l10n.get('undo'),
                          onPressed: () => ref.read(careRhythmProvider.notifier).clearLast(k),
                        ),
                      ));
                  },
                ),
                const SizedBox(height: 8),
              ],
              const SizedBox(height: 2),
              Text(
                l10n.get('careNotMedical'),
                style: context.text.bodySmall?.copyWith(color: p.muted, height: 1.35),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // ---------- 3) Balance (optional, never a ranking) ----------
        _Note(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _BlockTitle(l10n.get('balTitle')),
              const SizedBox(height: 4),
              Text(
                l10n.get('balSub'),
                style: context.text.bodyMedium?.copyWith(color: p.muted, height: 1.45),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _ToggleChip(
                    label: l10n.get('balMarried'),
                    on: careCtx.married,
                    color: _color,
                    inkColor: _accentInk(context),
                    onTap: () => ref.read(careContextProvider.notifier).toggle(married: !careCtx.married),
                  ),
                  _ToggleChip(
                    label: l10n.get('balEngaged'),
                    on: careCtx.engaged,
                    color: _color,
                    inkColor: _accentInk(context),
                    onTap: () => ref.read(careContextProvider.notifier).toggle(engaged: !careCtx.engaged),
                  ),
                  _ToggleChip(
                    label: l10n.get('balHasKids'),
                    on: careCtx.hasKids,
                    color: _color,
                    inkColor: _accentInk(context),
                    onTap: () => ref.read(careContextProvider.notifier).toggle(hasKids: !careCtx.hasKids),
                  ),
                  _ToggleChip(
                    label: l10n.get('balHasWork'),
                    on: careCtx.hasWork,
                    color: _color,
                    inkColor: _accentInk(context),
                    onTap: () => ref.read(careContextProvider.notifier).toggle(hasWork: !careCtx.hasWork),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                l10n.get('balWhoToday'),
                style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              _TileGrid(
                children: [
                  for (final a in balVisible)
                    _CareTile(
                      emoji: switch (a) {
                        BalanceArea.me => '💗',
                        BalanceArea.home => '🏠',
                        BalanceArea.husband => '🤍',
                        BalanceArea.kids => '🧸',
                        BalanceArea.work => '💼',
                      },
                      label: l10n.get(a.l10nKey),
                      active: tick(a.id),
                      color: _color,
                      inkColor: _accentInk(context),
                      onTap: () => setTick(a.id, !tick(a.id)),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: _color.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: Text(
                  balanceSummary(balDone, balVisible.length, lang),
                  style: context.text.bodyMedium?.copyWith(
                    color: p.ink, // 11.9:1 on the tint — the kind line must be easy
                    fontWeight: FontWeight.w700,
                    height: 1.45,
                  ),
                ),
              ),
              if (ar) ...[
                const SizedBox(height: 10),
                Text(
                  '﴿ وَلَهُنَّ مِثْلُ الَّذِي عَلَيْهِنَّ بِالْمَعْرُوفِ ﴾',
                  textAlign: TextAlign.center,
                  textDirection: TextDirection.rtl,
                  style: context.text.titleSmall?.copyWith(color: p.muted, height: 1.7),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

// ------------------------------------------------------------------ pieces

class _BlockTitle extends StatelessWidget {
  final String text;
  const _BlockTitle(this.text);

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
      seed: 19,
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

class _CareTile extends StatelessWidget {
  final String emoji;
  final String label;
  final bool active;
  final Color color; // fills & borders
  final Color inkColor; // the same accent, but dark enough to read as text
  final VoidCallback onTap;
  const _CareTile({
    required this.emoji,
    required this.label,
    required this.active,
    required this.color,
    required this.inkColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      button: true,
      selected: active,
      label: label,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.sm),
        onTap: onTap,
        child: AnimatedContainer(
          duration: AppMotion.perhaps(context, const Duration(milliseconds: 220)),
          constraints: const BoxConstraints(minHeight: 64),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
          decoration: BoxDecoration(
            color: active ? color.withValues(alpha: 0.16) : p.paper,
            borderRadius: BorderRadius.circular(AppRadius.sm),
            border: Border.all(color: active ? color : p.border, width: active ? 1.8 : 1.1),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedEmoji(
                emoji,
                motion: active ? EmojiMotion.pulse : EmojiMotion.wiggle,
                size: 24,
                active: active,
              ),
              const SizedBox(height: 4),
              Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: context.text.labelLarge?.copyWith(
                  color: active ? inkColor : p.ink,
                  fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                  height: 1.25,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ToggleChip extends StatelessWidget {
  final String label;
  final bool on;
  final Color color; // fills & borders
  final Color inkColor; // the same accent, but dark enough to read as text
  final VoidCallback onTap;
  const _ToggleChip({
    required this.label,
    required this.on,
    required this.color,
    required this.inkColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      button: true,
      selected: on,
      label: label,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.pill),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: on ? color.withValues(alpha: 0.16) : p.paper,
            borderRadius: BorderRadius.circular(AppRadius.pill),
            border: Border.all(color: on ? color : p.border, width: on ? 1.8 : 1.1),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(
              on ? Icons.check_circle_rounded : Icons.circle_outlined,
              size: 20,
              color: on ? inkColor : p.muted,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: context.text.labelLarge?.copyWith(
                color: on ? inkColor : p.ink,
                fontWeight: FontWeight.w700,
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class _RhythmRow extends StatelessWidget {
  final TreatmentKind kind;
  final String title;
  final String status;
  final String doneLabel;
  final bool due;
  final bool dueSoon;
  final Color color; // fills & borders
  final Color inkColor; // the same accent, but dark enough to read as text
  final VoidCallback onDone;
  const _RhythmRow({
    required this.kind,
    required this.title,
    required this.status,
    required this.doneLabel,
    required this.due,
    required this.dueSoon,
    required this.color,
    required this.inkColor,
    required this.onDone,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final emoji = switch (kind) {
      TreatmentKind.manicure => '💅',
      TreatmentKind.pedicure => '🦶',
      TreatmentKind.hairMask => '💆‍♀️',
      TreatmentKind.faceMask => '🧖‍♀️',
    };
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(10, 10, 8, 10),
      decoration: BoxDecoration(
        color: due ? color.withValues(alpha: 0.10) : p.paper,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: Border.all(color: due ? color.withValues(alpha: 0.55) : p.border),
      ),
      child: Row(
        children: [
          EmojiGlyph(emoji, size: 24),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: context.text.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: 2),
                Text(
                  status,
                  style: context.text.bodySmall?.copyWith(
                    color: due || dueSoon ? inkColor : p.muted,
                    fontWeight: due ? FontWeight.w700 : FontWeight.w500,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size(72, 48),
              backgroundColor: due ? color : p.pen,
              foregroundColor: p.card,
              padding: const EdgeInsets.symmetric(horizontal: 12),
            ),
            onPressed: onDone,
            child: Text(doneLabel, style: const TextStyle(fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
  }
}
