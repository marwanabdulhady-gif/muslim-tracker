import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/cities.dart';
import '../l10n/app_localizations.dart';
import '../logic/prayer_schedule.dart';
import '../models/user_role.dart';
import '../providers/app_providers.dart';
import '../providers/preferences_provider.dart';
import '../theme/app_palette.dart';
import '../theme/app_themes.dart';
import '../theme/app_tokens.dart';
import '../widgets/habit_meta.dart';
import '../widgets/illustrations/base.dart';
import '../widgets/journal/cover.dart';
import '../widgets/journal/decor.dart';
import '../widgets/journal/paper.dart';
import '../widgets/journal/sketch.dart';
import '../widgets/ui/motion.dart';
import '../widgets/ui/city_map.dart';
import '../services/location_service.dart';
import '../widgets/journal/doodle_icons.dart';
import '../widgets/onboarding/persona_picker.dart';

/// First-run setup, written like the first pages of a new journal:
/// 1) who it's for  2) which habits to track (start small)  3) your city.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  int _step = 0;
  late Set<String> _habits = {...Habit.starter};

  bool get _isKid => ref.read(userRoleProvider) == UserRole.child;

  List<int> get _steps => _isKid ? [0, 2] : [0, 1, 2];

  void _next() {
    final steps = _steps;
    final i = steps.indexOf(_step);
    if (i < steps.length - 1) {
      final goingTo = steps[i + 1];
      setState(() {
        // A woman's journal starts with the two areas only she has: her home
        // and looking after herself (both can be turned off in one tap).
        if (goingTo == 1) {
          _habits = {
            ...Habit.starter,
            if (ref.read(userRoleProvider) == UserRole.adultFemale) ...[Habit.household, Habit.care],
          };
        }
        _step = goingTo;
      });
    } else {
      if (!_isKid) ref.read(habitsProvider.notifier).set(_habits);
      ref.read(onboardedProvider.notifier).complete();
    }
  }

  void _back() {
    final steps = _steps;
    final i = steps.indexOf(_step);
    if (i > 0) setState(() => _step = steps[i - 1]);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final steps = _steps;
    final index = steps.indexOf(_step).clamp(0, steps.length - 1);
    final last = index == steps.length - 1;

    final page = switch (_step) {
      0 => const _WelcomeStep(),
      1 => _HabitsStep(selected: _habits, onChanged: (h) => setState(() => _habits = h)),
      _ => const _CityStep(),
    };

    // UX: system back steps back through onboarding instead of leaving the
    // app mid-setup; on the first step it exits as usual.
    return PopScope(
      canPop: index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
      body: PaperBackground(
        kind: _step == 1 ? PaperKind.dots : PaperKind.ruled,
        child: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: AnimatedSwitcher(
                  duration: AppMotion.reduced(context) ? Duration.zero : AppMotion.page,
                  transitionBuilder: (c, a) => PageTurn(animation: a, child: c),
                  layoutBuilder: (cur, prev) => Stack(children: [...prev, if (cur != null) cur]),
                  child: KeyedSubtree(key: ValueKey(_step), child: page),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                child: Row(
                  children: [
                    if (index > 0)
                      TextButton(onPressed: _back, child: Text(l10n.get('back')))
                    else
                      const SizedBox(width: 64),
                    Expanded(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(steps.length, (i) {
                          final on = i == index;
                          return AnimatedContainer(
                            duration: AppMotion.perhaps(context, AppMotion.medium),
                            margin: const EdgeInsets.symmetric(horizontal: 4),
                            width: on ? 22 : 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: on ? p.pen : p.border,
                              borderRadius: BorderRadius.circular(AppRadius.xs),
                            ),
                          );
                        }),
                      ),
                    ),
                    SizedBox(
                      width: 130,
                      child: InkButton(label: last ? l10n.get('start') : l10n.get('next'), onPressed: _next),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }
}

// ------------------------------------------------------------------ step 1

class _WelcomeStep extends ConsumerWidget {
  const _WelcomeStep();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final role = ref.watch(userRoleProvider);
    return SingleChildScrollView(
      padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.gutter, 28, AppSpace.page, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: InkStamp(center: '☾', ring: l10n.get('appTitle'), color: p.accent, size: 110, angle: -0.1)
                .animate()
                .scale(begin: const Offset(2, 2), duration: 600.ms, curve: Curves.easeOutBack)
                .fadeIn(),
          ),
          const SizedBox(height: 22),
          PageHeading(title: l10n.get('welcomeTitle'), subtitle: l10n.get('welcomeSub'), centered: true, bottomGap: 4),
          // Saying the length up front is the cheapest completion win there is:
          // the questions stay exactly the same, but nobody is walking into an
          // unknown. Three steps, about half a minute, and we hold to it.
          const OnboardTimeNote(),
          const SizedBox(height: 24),
          Text(l10n.get('whoAreYou'), style: context.text.headlineSmall),
          const SizedBox(height: 12),
          Row(
            children: [
              for (final r in UserRole.values) ...[
                Expanded(
                  child: _Choice(
                    emoji: switch (r) {
                      UserRole.adultMale => '👨',
                      UserRole.adultFemale => '🧕',
                      UserRole.child => '🧒',
                    },
                    label: l10n.get(switch (r) {
                      UserRole.adultMale => 'man',
                      UserRole.adultFemale => 'woman',
                      UserRole.child => 'child',
                    }),
                    selected: role == r,
                    seed: r.index,
                    onTap: () => ref.read(userRoleProvider.notifier).setRole(r),
                  ),
                ),
                if (r != UserRole.values.last) const SizedBox(width: 10),
              ],
            ],
          ),
          const SizedBox(height: 30),
          // Who the coach is to her and how they look. Deliberately on the
          // step that already exists rather than on a new screen of its own —
          // onboarding research puts the healthy ceiling at two to four
          // screens, and every extra one before the first useful moment costs
          // real completions. It earns its place by showing her the words
          // change as she taps, and it can be waved past in one tap.
          const CoachPersonaPicker(),
          const CoachPersonaSkip(),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------ step 2

class _HabitsStep extends ConsumerWidget {
  final Set<String> selected;
  final ValueChanged<Set<String>> onChanged;
  const _HabitsStep({required this.selected, required this.onChanged});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final female = ref.watch(userRoleProvider) == UserRole.adultFemale;
    final metas = HabitMeta.forRole(female: female);
    return SingleChildScrollView(
      padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.gutter, 24, AppSpace.page, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PageHeading(title: l10n.get('myHabits'), subtitle: l10n.get('myHabitsSub'), bottomGap: 2),
          HabitGrid(
            metas: metas,
            selected: selected,
            onToggle: (id) {
              if (id == Habit.prayer) return;
              final next = {...selected};
              next.contains(id) ? next.remove(id) : next.add(id);
              onChanged(next);
            },
          ),
        ],
      ),
    );
  }
}

/// Grid of habit cards with their animated illustration and a pen tick.
class HabitGrid extends StatelessWidget {
  final List<HabitMeta> metas;
  final Set<String> selected;
  final ValueChanged<String> onToggle;
  const HabitGrid({super.key, required this.metas, required this.selected, required this.onToggle});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    return LayoutBuilder(builder: (context, c) {
      const gap = 10.0;
      final w = (c.maxWidth - gap * 2) / 3;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final m in metas)
            SizedBox(
              width: w,
              child: Semantics(
                button: true,
                selected: selected.contains(m.id),
                label: l10n.get(m.labelKey()),
                child: TapScale(
                onTap: () => onToggle(m.id),
                child: AnimatedOpacity(
                  duration: AppMotion.medium,
                  opacity: selected.contains(m.id) ? 1 : 0.55,
                  child: SketchBorder(
                    color: selected.contains(m.id) ? m.color : p.border,
                    width: selected.contains(m.id) ? 2 : 1.2,
                    seed: m.id.length,
                    fill: selected.contains(m.id) ? m.color.withValues(alpha: 0.1) : p.card,
                    padding: const EdgeInsets.fromLTRB(6, 8, 6, 8),
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Column(
                          children: [
                            Illustration(painter: m.painter, color: m.color, size: 60, done: selected.contains(m.id)),
                            const SizedBox(height: 4),
                            Text(
                              l10n.get(m.labelKey()),
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              style: context.text.titleSmall?.copyWith(height: 1.15),
                            ),
                            if (m.id == Habit.prayer)
                              Text(l10n.get('alwaysOn'), style: context.text.labelSmall?.copyWith(color: p.muted)),
                          ],
                        ),
                        PositionedDirectional(
                          top: -4,
                          end: -2,
                          child: SketchCheckbox(
                            checked: selected.contains(m.id),
                            color: m.color,
                            boxColor: p.ink.withValues(alpha: 0.5),
                            size: 24,
                            seed: m.id.length + 3,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                ),
              ),
            ),
        ],
      );
    });
  }
}

// ------------------------------------------------------------------ step 3

class _CityStep extends ConsumerWidget {
  const _CityStep();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.gutter, 24, AppSpace.page, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PageHeading(title: l10n.get('myCity'), subtitle: l10n.get('myCitySub'), bottomGap: 0),
          const CityMap(height: 220),
          const SizedBox(height: 14),
          const CityPicker(),
          const SizedBox(height: 18),
          const PrayerTimesPreview(),
        ],
      ),
    );
  }
}

/// Wrap of city names written in pen boxes; the chosen one is highlighted.
class CityPicker extends ConsumerWidget {
  const CityPicker({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final lang = ref.watch(localeProvider).languageCode;
    final current = ref.watch(cityProvider);
    final l10n = AppLocalizations.of(context);
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        TapScale(
          onTap: () async {
            // Permission priming: explain the value in plain words before
            // the OS prompt appears, and name the no-permission way out.
            // Already granted -> no dialog, straight to the fix.
            if (!await LocationService.hasPermission()) {
              if (!context.mounted) return;
              final ok = await showDialog<bool>(
                context: context,
                builder: (c) => AlertDialog(
                  title: Text('📍 ${l10n.get('locationAskTitle')}'),
                  content: Text(l10n.get('locationAskBody')),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(c, false), child: Text(l10n.get('locationAskManual'))),
                    FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(l10n.get('locationAskAllow'))),
                  ],
                ),
              );
              if (ok != true) return;
            }
            final r = await LocationService.currentCity();
            if (r.city != null) {
              ref.read(cityProvider.notifier).set(r.city!);
            } else if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                content: Text(l10n.get(r.error == LocationError.denied ? 'locationDenied' : 'locationFailed')),
              ));
            }
          },
          child: SketchBorder(
            color: current.isCustom ? p.pen : CategoryColors.knowledge,
            width: current.isCustom ? 2.2 : 1.6,
            seed: 3,
            fill: current.isCustom ? p.highlighter : CategoryColors.knowledge.withValues(alpha: 0.08),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
            child: Text(
              current.isCustom ? '📍 ${l10n.get('myLocation')}' : '📍 ${l10n.get('useMyLocation')}',
              style: context.text.titleSmall?.copyWith(color: current.isCustom ? p.pen : CategoryColors.knowledge),
            ),
          ),
        ),
        for (final c in cities)
          TapScale(
            onTap: () => ref.read(cityProvider.notifier).set(c),
            child: SketchBorder(
              color: c.id == current.id ? p.pen : p.border,
              width: c.id == current.id ? 2.2 : 1.2,
              seed: c.id.length,
              fill: c.id == current.id ? p.highlighter : null,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
              child: Text(
                c.name(lang),
                style: context.text.titleSmall?.copyWith(color: c.id == current.id ? p.pen : p.ink),
              ),
            ),
          ),
      ],
    );
  }
}

/// Today's five prayer times for the chosen city, on a sticky note.
class PrayerTimesPreview extends ConsumerWidget {
  const PrayerTimesPreview({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final lang = ref.watch(localeProvider).languageCode;
    final city = ref.watch(cityProvider);
    final s = PrayerSchedule.of(city, DateTime.now());
    final rows = [
      ('fajr', s.fajr),
      ('dhuhr', s.dhuhr),
      ('asr', s.asr),
      ('maghrib', s.maghrib),
      ('isha', s.isha),
    ];
    String hm(DateTime t) => TimeOfDay.fromDateTime(t).format(context);
    return StickyNote(
      angle: 0.012,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('🕌 ${city.name(lang)}', style: context.text.titleLarge?.copyWith(color: NoteInk.onPaper)),
          const SizedBox(height: 6),
          for (final r in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  Expanded(child: Text(l10n.get(r.$1), style: context.text.titleMedium?.copyWith(color: NoteInk.onPaper))),
                  Text(hm(r.$2), style: context.text.titleMedium?.copyWith(color: const Color(0xFF5A4D2A))),
                ],
              ),
            ),
        ],
      ),
    ).animate(key: ValueKey(city.id)).fadeIn(duration: 300.ms).slideY(begin: 0.05);
  }
}

class _Choice extends StatelessWidget {
  final String emoji;
  final String label;
  final bool selected;
  final int seed;
  final VoidCallback onTap;

  const _Choice({required this.emoji, required this.label, required this.selected, required this.seed, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: TapScale(
      onTap: onTap,
      child: SketchBorder(
        color: selected ? p.pen : p.border,
        width: selected ? 2.4 : 1.3,
        seed: seed,
        fill: selected ? p.highlighter : null,
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
        child: Column(
          children: [
            AnimatedScale(
              scale: selected ? 1.2 : 1,
              duration: AppMotion.slow,
              curve: Curves.elasticOut,
              child: EmojiGlyph(emoji, size: (30) * 1.1),
            ),
            const SizedBox(height: 4),
            Text(label,
                style: context.text.titleSmall?.copyWith(color: selected ? p.pen : p.ink, fontWeight: selected ? FontWeight.w800 : FontWeight.w500)),
          ],
        ),
      ),
      ),
    );
  }
}
