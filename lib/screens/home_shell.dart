import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_localizations.dart';
import '../theme/app_palette.dart';
import '../theme/app_tokens.dart';
import 'analytics_screen.dart';
import 'dashboard_screen.dart';
import 'settings_screen.dart';
import 'onboarding_screen.dart';
import '../providers/preferences_provider.dart';
import '../providers/app_providers.dart';
import '../services/notification_service.dart';
import '../services/home_widget_sync.dart';
import '../widgets/ai/ai_widgets.dart';
import '../widgets/money/money_widgets.dart' show showExpenseSheet;
import 'package:home_widget/home_widget.dart';
import '../data/docs/heart.dart';
import '../data/docs/synced_doc.dart';
import '../data/family/family.dart';
import '../logic/day_score.dart';
import '../logic/habit_reminders.dart';
import '../data/docs/relatives.dart';
import '../widgets/journal/doodle_icons.dart';
import '../providers/ui_chrome_provider.dart';
import '../widgets/ui/bottom_chrome.dart';

/// Main app frame: three notebook sections reached through index tabs at the
/// bottom. Switching tabs turns the page.
class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  Timer? _debounce;

  /// One scroll controller per tab, handed to each page through
  /// PrimaryScrollController so re-tapping the open tab can return it to
  /// the top — the gesture every three-tab app trains people to expect.
  /// Without it, a long Today page meant a long thumb-drag back up.
  final _tabScroll = [ScrollController(), ScrollController(), ScrollController()];

  StreamSubscription<Uri?>? _widgetTaps;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduleReminders();
      if (HomeWidgetSync.supported) {
        HomeWidget.initiallyLaunchedFromHomeWidget().then(_onWidgetTap);
        _widgetTaps = HomeWidget.widgetClicked.listen(_onWidgetTap);
      }
    });
  }

  /// The widget's 💧 button opens today and adds a glass of water.
  void _onWidgetTap(Uri? uri) {
    if (!mounted) return;
    if (HomeWidgetSync.isAddExpense(uri)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) showExpenseSheet(context, ref);
      });
      return;
    }
    if (HomeWidgetSync.isOpenTask(uri)) {
      ref.read(currentDateProvider.notifier).state = DateTime.now();
      return;
    }
    if (!HomeWidgetSync.isAddWater(uri)) return;
    final now = DateTime.now();
    ref.read(currentDateProvider.notifier).state = now;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final data = ref.read(dailyEntryProvider);
      ref.read(dailyEntryProvider.notifier).updateWaterIntake(data.waterIntake + 1);
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _widgetTaps?.cancel();
    for (final c in _tabScroll) {
      c.dispose();
    }
    super.dispose();
  }

  /// Rebuilds the local reminders (debounced) whenever something relevant changes.
  void _scheduleReminders() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(seconds: 2), () {
      if (!mounted) return;
      final prefs = ref.read(remindersProvider);
      final today = DateTime.now();
      final open = ref.read(currentDateProvider);
      final data = ref.read(dailyEntryProvider);
      final logged = open.year == today.year && open.month == today.month && open.day == today.day
          ? data.prayerStatus.entries.where((e) => e.value.fard).map((e) => e.key).toSet()
          : <String>{};
      final isToday = open.year == today.year && open.month == today.month && open.day == today.day;
      if (isToday) {
        HomeWidgetSync.push(WidgetSnapshot.of(
          data: data,
          role: ref.read(userRoleProvider),
          city: ref.read(cityProvider),
          lang: ref.read(localeProvider).languageCode,
          habits: ref.read(habitsProvider),
        ));
      }
      NotificationService.reschedule(
        city: ref.read(cityProvider),
        prefs: prefs,
        loggedToday: logged,
        lang: ref.read(localeProvider).languageCode,
        today: TodaySoFar(
          waterCups: isToday ? data.waterIntake : 0,
          fitnessMinutes: isToday ? data.fitnessDuration : 0,
          silatDone: isToday && data.silatRahim,
          morningAzkarDone: isToday && (data.azkar['morning'] ?? false),
          eveningAzkarDone: isToday && (data.azkar['evening'] ?? false),
          silatName: ref.read(relativesProvider).whoToNudge(dayKey(today))?.name,
        ),
      );
    });
  }

  /// Shares today's numbers (not details) with the family, if there is one.
  void _shareWithFamily() {
    final open = ref.read(currentDateProvider);
    if (!DateUtils.isSameDay(open, DateTime.now())) return;
    if (ref.read(familyProvider).family == null) return;
    final data = ref.read(dailyEntryProvider);
    final score = DayScore.of(data, ref.read(userRoleProvider), habits: ref.read(habitsProvider));
    ref.read(familyProvider.notifier).publishToday(MemberDay(
          percent: score.percent,
          fard: score.fardDone,
          quranPages: data.quranPages,
          mood: ref.read(heartProvider).lastMood(dayKey(open)),
        ));
  }

  static const _pages = [DashboardScreen(), AnalyticsScreen(), SettingsScreen()];

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(onboardedProvider)) return const OnboardingScreen();
    ref.listen(remindersProvider, (_, __) => _scheduleReminders());
    ref.listen(relativesProvider, (_, __) => _scheduleReminders());
    ref.listen(cityProvider, (_, __) => _scheduleReminders());
    ref.listen(dailyEntryProvider, (_, __) => _scheduleReminders());
    ref.listen(localeProvider, (_, __) => _scheduleReminders());
    ref.listen(dailyEntryProvider, (_, __) => _shareWithFamily());
    ref.listen(heartProvider, (_, __) => _shareWithFamily());
    ref.listen(familyProvider.select((f) => f.family?.id), (_, __) => _shareWithFamily());
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final tabs = [
      _TabSpec('📔', l10n.get('today'), p.tapes[0]),
      _TabSpec('📊', l10n.get('insights'), p.tapes[1]),
      _TabSpec('⚙️', l10n.get('settings'), p.tapes[2]),
    ];

    // The coach note is placed by hand instead of through
    // `Scaffold.floatingActionButton`. The Scaffold's own position and the
    // hand-written `bottom: 64` padding were fighting each other, and neither
    // knew about the gesture bar — so the note landed on top of the tabs on
    // some phones. Here the offset is derived from the tabs' own height, which
    // this file already knows exactly.
    final index = ref.watch(homeTabProvider);
    // Also step aside for the keyboard: the note is pinned above the tabs,
    // so with the keyboard open it floated over the field being typed in.
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final showCoach = index == 0 && !keyboardOpen && ref.watch(coachFabVisibleProvider);
    final reduceMotion = AppMotion.reduced(context);

    // UX: system back from Insights/Settings returns to Today instead of
    // leaving the app. Back meant "up one level" everywhere else in her
    // phone; here it used to close the notebook from two of three tabs.
    return PopScope(
      canPop: index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) ref.read(homeTabProvider.notifier).state = 0;
      },
      child: Scaffold(
      extendBody: true,
      body: Stack(
        children: [
          // UX: IndexedStack keeps every tab's scroll position and state
          // alive. The page-turn AnimatedSwitcher destroyed them on every
          // switch, so checking Insights and coming back dumped her at the
          // top of Today (and Settings search/scroll reset too) — the single
          // most repeated friction in a three-tab app. Offstage tabs are
          // excluded from semantics by IndexedStack itself.
          IndexedStack(
            index: index,
            children: [
              for (var i = 0; i < _pages.length; i++)
                PrimaryScrollController(controller: _tabScroll[i], child: _pages[i]),
            ],
          ),
          if (index == 0)
            PositionedDirectional(
              end: AppSpace.page,
              bottom: bottomChromeHeight(context) + 12,
              // Hide it from screen readers as well as from the finger.
              // IgnorePointer alone stops touches but leaves the button in the
              // semantics tree — so scrolling down with TalkBack or VoiceOver
              // still announced "open the coach" for something invisible, and a
              // screen-reader activate gesture bypasses IgnorePointer entirely.
              // An invisible control you can still trigger is worse than one
              // that is merely ugly.
              child: ExcludeSemantics(
                excluding: !showCoach,
                child: IgnorePointer(
                  ignoring: !showCoach,
                  child: AnimatedSlide(
                    duration: reduceMotion ? Duration.zero : AppMotion.medium,
                    curve: AppMotion.emphasized,
                    offset: showCoach ? Offset.zero : const Offset(0, 1.4),
                    child: AnimatedOpacity(
                      duration: reduceMotion ? Duration.zero : AppMotion.fast,
                      opacity: showCoach ? 1 : 0,
                      child: const CoachButton(),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      bottomNavigationBar: _IndexTabs(
        tabs: tabs,
        index: index,
        onTap: (i) {
          HapticFeedback.selectionClick();
          if (i == index) {
            final c = _tabScroll[i];
            if (c.hasClients && c.offset > 0) {
              if (reduceMotion) {
                c.jumpTo(0);
              } else {
                c.animateTo(0, duration: AppMotion.medium, curve: AppMotion.emphasized);
              }
            }
            return;
          }
          ref.read(homeTabProvider.notifier).state = i;
        },
      ),
      ),
    );
  }
}

class _TabSpec {
  final String emoji;
  final String label;
  final Color color;
  const _TabSpec(this.emoji, this.label, this.color);
}

/// Colored paper index tabs sticking up from the bottom edge.
class _IndexTabs extends StatelessWidget {
  final List<_TabSpec> tabs;
  final int index;
  final ValueChanged<int> onTap;

  const _IndexTabs({required this.tabs, required this.index, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return SizedBox(
      height: kIndexTabsHeight + bottom,
      child: Stack(
        alignment: Alignment.bottomCenter,
        children: [
          // the book's bottom edge
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 18 + bottom,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: p.heroGradient),
                boxShadow: [BoxShadow(color: p.shadow, blurRadius: 8, offset: const Offset(0, -2))],
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.only(bottom: 10 + bottom, left: AppSpace.page, right: AppSpace.page),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: List.generate(tabs.length, (i) {
                final sel = i == index;
                final t = tabs[i];
                // The tab's own paper, and an ink chosen *from it*. This used
                // to be a fixed near-black, which in dark mode put the three
                // words you navigate the whole app with at 1.7:1 — see AppInk.
                final surface = Color.alphaBlend(t.color, p.card);
                final tabInk = AppInk.on(surface);
                return Expanded(
                  child: Semantics(
                    selected: sel,
                    button: true,
                    label: t.label,
                    onTap: () => onTap(i),
                    child: GestureDetector(
                      onTap: () => onTap(i),
                      child: AnimatedContainer(
                        duration: AppMotion.perhaps(context, AppMotion.medium),
                        curve: AppMotion.emphasized,
                        // Grandmother test: every tab ≥48dp tall, selected taller.
                        constraints: BoxConstraints(minHeight: sel ? 60 : 48),
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        decoration: BoxDecoration(
                          color: surface,
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.sm)),
                          boxShadow: [
                            BoxShadow(
                              color: p.shadow,
                              blurRadius: sel ? 8 : 3,
                              offset: const Offset(0, -2),
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            AnimatedScale(
                              scale: sel ? 1.15 : 1,
                              duration: AppMotion.medium,
                              child: EmojiGlyph(t.emoji, size: (18) * 1.1, color: tabInk),
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              // No ellipsis on the three words that navigate
                              // the whole app: the tab grows, the label wraps.
                              child: Text(
                                t.label,
                                textAlign: TextAlign.center,
                                style: context.text.titleSmall?.copyWith(
                                  color: tabInk,
                                  fontWeight: sel ? FontWeight.w800 : FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
        ],
      ),
    );
  }
}
