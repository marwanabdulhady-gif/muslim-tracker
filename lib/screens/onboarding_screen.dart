import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../widgets/illustrations/habit_icons.dart';
import '../data/cities.dart';
import '../l10n/app_localizations.dart';
import '../logic/companion.dart';
import '../logic/prayer_schedule.dart';
import '../models/user_role.dart';
import '../providers/app_providers.dart';
import '../providers/companion_provider.dart';
import '../providers/preferences_provider.dart';
import '../theme/app_palette.dart';
import '../theme/app_themes.dart';
import '../theme/app_tokens.dart';
import '../widgets/companion/coach_moment.dart';
import '../widgets/companion/companion_card.dart';
import '../widgets/habit_meta.dart';
import '../widgets/illustrations/base.dart';
import '../widgets/illustrations/coach_scenes.dart';
import '../widgets/illustrations/figures.dart';
import '../widgets/illustrations/scenes.dart';
import '../widgets/settings/coach_dialect_picker.dart';
import '../widgets/ui/city_map.dart';
import 'coach_look_screen.dart';
import '../widgets/journal/cover.dart';
import '../widgets/journal/decor.dart';
import '../widgets/journal/paper.dart';
import '../widgets/journal/sketch.dart';
import '../widgets/ui/motion.dart';
import '../services/location_service.dart';
import '../services/paper_sounds.dart';
import '../widgets/journal/doodle_icons.dart';
import '../widgets/journal/ink_text.dart';
import '../logic/prayer_settings.dart';

/// One question on each page.
enum _Ask { who, name, cares, city, coach, talk }

/// The first pages of a new journal: the coach gets to know its owner, one
/// question a page. Everything can be changed later in the settings.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  _Ask _at = _Ask.who;
  final _name = TextEditingController();
  final _cares = {Care.faith};
  TalkLevel? _talk = TalkLevel.normal; // null: not for now
  bool _finishing = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  List<_Ask> get _pages => ref.read(userRoleProvider) == UserRole.child ? const [_Ask.who, _Ask.city] : _Ask.values;

  Future<void> _next() async {
    FocusScope.of(context).unfocus();
    if (_at == _Ask.name) {
      final name = _name.text.trim().replaceAll(RegExp(r'\s+'), ' ');
      ref.read(companionPrefsProvider.notifier).set(ref.read(companionPrefsProvider).copyWith(name: name, met: true));
    }
    final i = _pages.indexOf(_at);
    if (i < _pages.length - 1) {
      PaperSounds.play(PaperSound.check);
      setState(() => _at = _pages[i + 1]);
      return;
    }
    if (_finishing) return;
    setState(() => _finishing = true);
    if (_at == _Ask.talk) {
      ref.read(habitsProvider.notifier).set(habitsFor(_cares, her: ref.read(speaksToHerProvider)));
      final talk = _talk;
      if (talk != null) {
        ref.read(remindersProvider.notifier).set(ref.read(remindersProvider).copyWith(talk: talk));
        await letItTalk(context, ref);
      }
    }
    if (mounted) ref.read(onboardedProvider.notifier).complete();
  }

  void _back() {
    final i = _pages.indexOf(_at);
    if (i > 0) setState(() => _at = _pages[i - 1]);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    ref.watch(userRoleProvider);
    final pages = _pages;
    final index = pages.indexOf(_at);
    final last = index == pages.length - 1;

    return PopScope(
      canPop: index == 0,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _back();
      },
      child: Scaffold(
        body: PaperBackground(
          child: SafeArea(
            child: Column(
              children: [
                SizedBox(
                  height: 48,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      if (index > 0)
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: TextButton(onPressed: _back, child: Text(l10n.get('back'))),
                        ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (var i = 0; i < pages.length; i++)
                            AnimatedContainer(
                              duration: AppMotion.medium,
                              margin: const EdgeInsets.symmetric(horizontal: 4),
                              width: i == index ? 22 : 8,
                              height: 8,
                              decoration: BoxDecoration(color: i <= index ? p.pen : p.border, borderRadius: BorderRadius.circular(8)),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 520),
                    transitionBuilder: (c, a) => PageTurn(animation: a, child: c),
                    layoutBuilder: (cur, prev) => Stack(children: [...prev, if (cur != null) cur]),
                    child: KeyedSubtree(key: ValueKey(_at), child: _page(context)),
                  ),
                ),
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(48, 8, 28, 20),
                  child: ValueListenableBuilder(
                    valueListenable: _name,
                    builder: (context, name, _) => InkButton(
                      label: l10n.get(last ? 'startOpen' : (_at == _Ask.name && name.text.trim().isEmpty ? 'companionNameSkip' : 'next')),
                      loading: _finishing,
                      onPressed: _next,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _page(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final role = ref.watch(userRoleProvider);
    final her = ref.watch(speaksToHerProvider);

    switch (_at) {
      case _Ask.who:
        return _Question(
          scene: CoachScene.hello,
          title: l10n.get('askWho', her: her),
          line: l10n.get('askWhoSub'),
          child: Row(
            children: [
              for (final (r, emoji, label) in const [
                (UserRole.adultMale, '👨', 'man'),
                (UserRole.adultFemale, '🧕', 'woman'),
                (UserRole.child, '🧒', 'child'),
              ]) ...[
                Expanded(
                  child: _Choice(
                    emoji: emoji,
                    label: l10n.get(label),
                    selected: role == r,
                    seed: r.index,
                    onTap: () => ref.read(userRoleProvider.notifier).setRole(r),
                  ),
                ),
                if (r != UserRole.child) const SizedBox(width: 10),
              ],
            ],
          ),
        );
      case _Ask.name:
        return _Question(
          scene: CoachScene.hello,
          title: l10n.get('askName', her: her),
          child: SketchBorder(
            color: p.pen,
            width: 2,
            seed: 4,
            fill: p.card,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: TextField(
              controller: _name,
              textAlign: TextAlign.center,
              textInputAction: TextInputAction.done,
              textCapitalization: TextCapitalization.words,
              inputFormatters: [LengthLimitingTextInputFormatter(24)],
              onSubmitted: (_) => _next(),
              style: context.text.headlineMedium?.copyWith(color: p.pen),
              decoration: InputDecoration(
                hintText: l10n.get('companionNameHint'),
                hintStyle: context.text.titleMedium?.copyWith(color: p.muted),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
              ),
            ),
          ),
        );
      case _Ask.cares:
        final name = ref.watch(companionPrefsProvider).name;
        final style = her ? FigureStyle.woman : FigureStyle.man;
        return _Question(
          title: '${name.isEmpty ? '' : '${l10n.fmt('niceToMeet', {'n': name})}\n'}${l10n.get('askCares', her: her)}',
          line: l10n.get('askCaresSub', her: her),
          child: Column(
            children: [
              for (final c in Care.values)
                _Answer(
                  picture: Illustration(
                    painter: switch (c) {
                      Care.faith => prayerPainter(style),
                      Care.money => walletPainter,
                      Care.body => fitnessPainter(style),
                      Care.family => parentsPainter,
                      Care.work => targetPainter,
                    },
                    color: switch (c) {
                      Care.faith => CategoryColors.prayer,
                      Care.money => CategoryColors.money,
                      Care.body => CategoryColors.fitness,
                      Care.family => CategoryColors.family,
                      Care.work => CategoryColors.tasks,
                    },
                    size: 40,
                  ),
                  label: l10n.get('care_${c.name}', her: her),
                  selected: _cares.contains(c),
                  onTap: () => setState(() => _cares.contains(c) ? _cares.remove(c) : _cares.add(c)),
                ),
            ],
          ),
        );
      case _Ask.city:
        return _Question(
          title: l10n.get('askCity', her: her),
          line: l10n.get('myCitySub'),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [CityMap(height: 180), SizedBox(height: 14), CityPicker(), SizedBox(height: 18), PrayerTimesPreview()],
          ),
        );
      case _Ask.coach:
        return _Question(
          title: l10n.get('askCoach', her: her),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (ref.watch(localeProvider).languageCode == 'ar')
                const CoachDialectPicker(big: true)
              else
                const Center(child: CoachPicture(CoachScene.hello, size: 180)),
              const SizedBox(height: 18),
              Text(l10n.get('askCoachWear', her: her), style: context.text.titleLarge?.copyWith(color: p.ink)),
              const SizedBox(height: 8),
              const CoachPeoplePicker(),
              TextButton(onPressed: () => CoachLookScreen.open(context), child: Text(l10n.get('askCoachMore'))),
            ],
          ),
        );
      case _Ask.talk:
        return _Question(
          scene: CoachScene.rest,
          title: l10n.get('askTalk', her: her),
          line: l10n.get('askTalkSub', her: her),
          child: Column(
            children: [
              for (final (level, emoji, label) in const [
                (TalkLevel.little, '🌱', 'talk_little'),
                (TalkLevel.normal, '🌿', 'talk_normal'),
                (TalkLevel.lots, '🌳', 'talk_lots'),
                (null, '🌙', 'nsLater'),
              ])
                _Answer(
                  picture: EmojiGlyph(emoji, size: 28),
                  label: l10n.get(label),
                  selected: _talk == level,
                  onTap: () => setState(() => _talk = level),
                ),
            ],
          ),
        );
    }
  }
}

/// One page: the coach, its question, and the answers.
class _Question extends StatelessWidget {
  final CoachScene? scene;
  final String title;
  final String? line;
  final Widget child;
  const _Question({this.scene, required this.title, this.line, required this.child});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SingleChildScrollView(
      padding: const EdgeInsetsDirectional.fromSTEB(48, 16, 28, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (scene case final scene?) ...[Center(child: CoachPicture(scene, size: 180)), const SizedBox(height: 12)],
          Text(title, textAlign: TextAlign.center, style: context.text.displaySmall?.copyWith(color: p.ink, fontSize: 32, height: 1.25)),
          if (line != null) ...[
            const SizedBox(height: 6),
            Text(line!, textAlign: TextAlign.center, style: context.text.titleMedium?.copyWith(color: p.muted, height: 1.5)),
          ],
          const SizedBox(height: 22),
          child,
        ],
      ),
    );
  }
}

/// A line to tick, with its little drawing.
class _Answer extends StatelessWidget {
  final Widget picture;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _Answer({required this.picture, required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TapScale(
        onTap: onTap,
        scale: 0.98,
        child: Semantics(
          button: true,
          selected: selected,
          child: SketchBorder(
            color: selected ? p.pen : p.border,
            width: selected ? 2.2 : 1.3,
            seed: label.length,
            fill: selected ? p.highlighter : p.card,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(
              children: [
                SizedBox.square(dimension: 40, child: Center(child: picture)),
                const SizedBox(width: 10),
                Expanded(child: Text(label, style: context.text.titleMedium?.copyWith(color: p.ink))),
                SketchCheckbox(checked: selected, color: p.pen, boxColor: p.muted, size: 24, seed: label.length),
              ],
            ),
          ),
        ),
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
        ],
      );
    });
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
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            child: InkText(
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
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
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
    final s = PrayerSchedule.of(city, DateTime.now(), rules: ref.watch(prayerRulesProvider));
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
          InkText('🕌 ${city.name(lang)}', style: context.text.titleLarge?.copyWith(color: const Color(0xFF2E2614))),
          const SizedBox(height: 6),
          for (final r in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  Expanded(child: Text(l10n.get(r.$1), style: context.text.titleMedium?.copyWith(color: const Color(0xFF2E2614)))),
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
    return TapScale(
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
    );
  }
}
