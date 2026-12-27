import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_localizations.dart';
import '../theme/app_palette.dart';
import '../theme/app_tokens.dart';
import 'analytics_screen.dart';
import 'dashboard_screen.dart';
import 'settings_screen.dart';
import 'onboarding_screen.dart';
import '../providers/preferences_provider.dart';
import '../providers/rukhsah_provider.dart';
import '../providers/seasonal_provider.dart';
import '../providers/app_providers.dart';
import '../logic/adhan_plan.dart';
import '../providers/adhan_provider.dart';
import '../services/adhan.dart';
import '../services/notification_service.dart';
import '../services/home_widget_sync.dart';
import '../logic/hifz.dart';
import '../logic/light_day.dart';
import '../logic/next_step.dart';
import '../logic/together.dart';
import '../providers/my_habits_provider.dart';
import '../providers/next_step_provider.dart';
import '../providers/us_provider.dart';
import '../services/paper_sounds.dart';
import '../logic/companion.dart';
import '../models/user_role.dart';
import '../providers/companion_provider.dart';
import '../services/photos/photo_store.dart';
import '../widgets/companion/cheer.dart';
import '../widgets/companion/companion_card.dart';
import '../widgets/companion/photos.dart';
import '../data/adhkar.dart';
import 'adhkar_screen.dart';
import 'morning_screen.dart';
import 'section_screen.dart';
import 'news_screen.dart';
import 'room_home.dart';
import 'together_screen.dart';
import 'welcome_back_screen.dart';
import '../widgets/ai/coach_orb.dart';
import '../widgets/journal/sketch.dart';
import '../widgets/illustrations/animated_emoji.dart';
import '../widgets/sky/coach_stage.dart';
import '../widgets/sky/page_air.dart';
import '../widgets/ui/motion.dart';
import '../widgets/ui/page_curl.dart';
import '../widgets/ui/paper_button.dart';
import 'package:home_widget/home_widget.dart';
import '../data/docs/heart.dart';
import '../data/docs/synced_doc.dart';
import '../data/family/family.dart';
import '../logic/day_score.dart';
import '../logic/habit_reminders.dart';
import '../data/docs/meetings.dart';
import '../data/docs/relatives.dart';
import '../widgets/journal/doodle_icons.dart';
import '../logic/prayer_settings.dart';

/// Main app frame: three notebook sections reached through index tabs at the
/// bottom. Switching tabs turns the page.
class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> with RouteAware {
  bool _greeting = false; // the good-morning page is up
  bool _back = false; // away for days, and not welcomed yet
  int _index = 0;
  Timer? _debounce;

  StreamSubscription<Uri?>? _widgetTaps;

  double _scrolled = 0; // how far down the open tab is
  NextStep? _said; // what the coach's bubble is showing
  Timer? _hushTimer;
  bool _speakOnReturn = false;

  /// The day moved on (something was logged, or a new time of day began), so
  /// there's a new next step. The coach says it from its circle, unless its
  /// note on the Today page is in view or the user just answered one.
  void _onNextStep(String? before, String? after) {
    if (after == null) {
      _hush();
      return;
    }
    if (ModalRoute.of(context)?.isCurrent == false) {
      _speakOnReturn = true;
      return;
    }
    _speak();
  }

  void _speak() {
    _speakOnReturn = false;
    final step = ref.read(nextStepsProvider).firstOrNull;
    if (!mounted || step == null) return;
    if (_index == 0 && (_scrolled < 420 || !ref.read(dayListProvider))) return;
    final answered = ref.read(stepSnoozeProvider.notifier).lastAnswered;
    if (answered != null && DateTime.now().difference(answered) < const Duration(seconds: 5)) return;
    PaperSounds.play(PaperSound.crinkle);
    setState(() => _said = step);
    _hushTimer?.cancel();
    _hushTimer = Timer(const Duration(seconds: 9), _hush);
  }

  void _hush() {
    _hushTimer?.cancel();
    if (mounted && _said != null) setState(() => _said = null);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route != null) paperRoutes.subscribe(this, route);
  }

  @override
  void didPopNext() {
    if (_speakOnReturn) _speak();
  }

  late final AppLifecycleListener _life;
  DateTime? _gone;

  @override
  void initState() {
    super.initState();
    _life = AppLifecycleListener(
      onHide: () => _gone = DateTime.now(),
      onShow: () {
        // the app opens on the room; a tapped message may still ask for the list after this
        if (_gone != null && DateTime.now().difference(_gone!) > awhile && NotificationService.opened.value == null) ref.read(dayListProvider.notifier).state = false;
      },
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduleReminders();
      _back = backAfterAWhile(DateTime.now()) && ref.read(userRoleProvider) != UserRole.child;
      NotificationService.opened.addListener(_onNotification);
      if (NotificationService.opened.value != null) {
        _onNotification();
      } else {
        _greet();
      }
      lostPhoto().then((photo) {
        if (photo != null && mounted) keepDayPhoto(ref, photo);
      });
      if (HomeWidgetSync.supported) {
        HomeWidget.initiallyLaunchedFromHomeWidget().then(_onWidgetTap);
        _widgetTaps = HomeWidget.widgetClicked.listen(_onWidgetTap);
      }
    });
  }

  /// The first time the app is open after Fajr, the coach says good morning;
  /// after some days away, it welcomes the user back instead.
  void _greet() {
    if (!mounted || _greeting || !ref.read(onboardedProvider)) return;
    if (ModalRoute.of(context)?.isCurrent == false) return;
    final morning = ref.read(visitProvider) == Visit.morning;
    if (!_back && !morning) {
      if (!NewsScreen.waiting) return;
      _greeting = true;
      NewsScreen.open(context).whenComplete(() {
        _greeting = false;
        _greet(); // the morning may have come meanwhile
      });
      return;
    }
    _greeting = true;
    openToday(ref);
    if (_back) {
      _back = false;
      if (morning) ref.read(visitsProvider.notifier).close(Visit.morning, DateTime.now());
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const WelcomeBackScreen())).whenComplete(() => _greeting = false);
      return;
    }
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const MorningScreen())).whenComplete(() => _greeting = false);
  }

  /// Opens what a tapped notification was about.
  void _onNotification() {
    final about = NotificationService.opened.value;
    if (!mounted || about == null || !ref.read(onboardedProvider)) return;
    NotificationService.opened.value = null;
    final nav = Navigator.of(context)..popUntil((r) => r.isFirst);
    if (about == NotificationService.less) return _talkLess();
    // Whatever it was about, the day starts with good morning.
    if (about != 'morning' && !about.startsWith('azkar_') && !about.startsWith('adhan:') && !about.startsWith('together_') && ref.read(visitProvider) == Visit.morning) return _greet();
    switch (about) {
      case 'azkar_morning' || 'azkar_evening' || 'azkar_sleep':
        openToday(ref);
        nav.push(MaterialPageRoute<void>(builder: (_) => AdhkarScreen(AdhkarTime.values.byName(about.substring(6)))));
      // together_prayer, together_quran, ...: straight to doing it
      case _ when about.startsWith('together_') && Deed.values.asNameMap().containsKey(about.substring(9)):
        openToday(ref);
        final deed = Deed.values.byName(about.substring(9));
        if (ref.read(restingProvider) && (deed == Deed.prayer || deed == Deed.quran)) return;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) TogetherScreen.open(context, ref, deed);
        });
      case _ when about == 'meeting' || about.startsWith('adhan:'):
        openToday(ref);
        ref.read(dayListProvider.notifier).state = true;
        setState(() => _index = 0);
      case 'morning' when ref.read(userRoleProvider) != UserRole.child:
        if (_greeting) return;
        openToday(ref);
        nav.push(MaterialPageRoute<void>(builder: (_) => const MorningScreen()));
      case 'hifz':
        openToday(ref);
        if (!ref.read(restingProvider)) nav.push(MaterialPageRoute<void>(builder: (_) => const SectionScreen(initialId: 'hifz')));
      case 'us':
        openToday(ref);
        if (ref.read(usProvider).on) nav.push(MaterialPageRoute<void>(builder: (_) => const SectionScreen(initialId: 'us')));
      default:
        openToday(ref);
        if (about.startsWith('step:')) {
          ref.read(dayListProvider.notifier).state = false; // the coach says it in the room
          ref.read(pinnedStepProvider.notifier).state = about.substring(5);
        } else {
          ref.read(talkNowProvider.notifier).state = true;
          ref.read(dayListProvider.notifier).state = true;
          // the note is there to be shown once the list is
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) ref.read(showNoteProvider.notifier).state++;
          });
        }
        setState(() {
          _index = 0;
          _scrolled = 0;
        });
    }
  }

  /// "Talk to me less", tapped on one of the coach's messages: one level down,
  /// and quiet after the lowest.
  void _talkLess() {
    final l10n = AppLocalizations.of(context);
    final reminders = ref.read(remindersProvider.notifier), before = ref.read(remindersProvider);
    final quiet = before.talk == TalkLevel.little;
    final after = quiet ? before.copyWith(companion: false) : before.copyWith(talk: TalkLevel.values[before.talk.index - 1]);
    reminders.set(after);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(quiet
          ? l10n.get('companionOffDone', her: ref.read(speaksToHerProvider))
          : l10n.fmt('companionLessDone', {'n': after.talk.perDay})),
      persist: false,
      action: SnackBarAction(label: l10n.get('undo'), onPressed: () => reminders.set(before)),
    ));
  }

  /// The widget's 💧 button opens today and adds a glass of water.
  void _onWidgetTap(Uri? uri) {
    if (!mounted || !HomeWidgetSync.isAddWater(uri)) return;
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
    _life.dispose();
    paperRoutes.unsubscribe(this);
    NotificationService.opened.removeListener(_onNotification);
    _hushTimer?.cancel();
    _debounce?.cancel();
    _widgetTaps?.cancel();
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
      final adhan = ref.read(adhanPrefsProvider), resting = ref.read(restingProvider);
      Adhan.plan(
        prefs: adhan,
        calls: adhanCalls(city: ref.read(cityProvider), now: today, prefs: adhan, loggedToday: logged, resting: resting),
        lang: ref.read(localeProvider).languageCode,
      );
      if (resting) Adhan.stop();
      NotificationService.reschedule(
        adhanFor: Adhan.works.value && adhan.ready ? adhan.prayers : const {},
        city: ref.read(cityProvider),
        prefs: prefs,
        loggedToday: logged,
        lang: ref.read(localeProvider).languageCode,
        today: TodaySoFar(
          waterCups: isToday ? data.waterIntake : 0,
          fitnessMinutes: isToday ? data.fitnessDuration : 0,
          silatDone: isToday && data.silatRahim,
          silatName: ref.read(relativesProvider).whoToNudge(dayKey(today))?.name,
        ),
        name: ref.read(companionPrefsProvider).name,
        role: ref.read(userRoleProvider),
        habits: ref.read(habitsProvider),
        page: isToday ? data : null,
        history: HistoryRepo.forRole(ref.read(userRoleProvider)),
        gentle: ref.read(gentleProvider),
        resting: ref.read(restingProvider),
        hijriOffset: ref.read(hijriOffsetProvider),
        lightDays: ref.read(lightDaysProvider),
        meetings: [for (final m in ref.read(meetingsProvider)) if (m.remind) m.at],
        mine: ref.read(habitPrefsProvider).remind && ref.read(userRoleProvider) != UserRole.child
            ? [for (final h in ref.read(myHabitsProvider)) (id: h.id, call: h.private ? null : h.call, from: h.from)]
            : const [],
        hifzAt: ref.read(userRoleProvider) == UserRole.child || ref.read(restingProvider)
            ? const {}
            : hifzReminders(ref.read(hifzProvider), today, ref.read(lightDaysProvider)),
        beforeHome: ref.read(speaksToHerProvider) ? ref.read(usProvider).remindsAt : null,
        metToday: {
          for (final v in Visit.values)
            if (ref.read(visitsProvider.notifier).met(v, today)) v,
        },
        azkarToday: {
          for (final e in data.azkar.entries)
            if (isToday && e.value) e.key,
        },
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

  /// Back in the room, standing as it was left.
  void _toRoom() {
    PaperSounds.play(PaperSound.page);
    ref.read(dayListProvider.notifier).state = false;
  }

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(onboardedProvider)) return const OnboardingScreen();
    ref.listen(remindersProvider, (_, __) => _scheduleReminders());
    ref.listen(adhanPrefsProvider, (_, __) => _scheduleReminders());
    ref.listen(relativesProvider, (_, __) => _scheduleReminders());
    ref.listen(meetingsProvider, (_, __) => _scheduleReminders());
    ref.listen(myHabitsProvider, (_, __) => _scheduleReminders());
    ref.listen(habitPrefsProvider.select((h) => h.remind), (_, __) => _scheduleReminders());
    ref.listen(usProvider.select((u) => u.remindsAt), (_, __) => _scheduleReminders());
    ref.listen(cityProvider, (_, __) => _scheduleReminders());
    ref.listen(hifzProvider, (_, __) => _scheduleReminders());
    // an undo belongs to the page it was offered on
    ref.listen(currentDateProvider, (a, b) {
      if (a != null && !DateUtils.isSameDay(a, b)) ScaffoldMessenger.of(context).hideCurrentSnackBar();
    });
    ref.listen(prayerRulesProvider, (_, __) => _scheduleReminders());
    ref.listen(visitsProvider, (_, __) => _scheduleReminders());
    ref.listen(restingProvider, (_, __) => _scheduleReminders());
    ref.listen(lightDaysProvider, (_, __) => _scheduleReminders());
    ref.listen(companionPrefsProvider, (_, __) => _scheduleReminders());
    ref.listen(visitProvider, (_, next) {
      if (next == Visit.morning) _greet();
    });
    ref.listen(dailyEntryProvider, (_, __) => _scheduleReminders());
    ref.listen(localeProvider, (_, __) => _scheduleReminders());
    ref.listen(dailyEntryProvider, (_, __) => _shareWithFamily());
    ref.listen(dailyEntryProvider, (before, after) {
      if (before == null || ref.read(userRoleProvider) == UserRole.child) return; // children have their own
      if (!DateUtils.isSameDay(ref.read(currentDateProvider), DateTime.now())) return;
      final finished = finishedNow(before, after);
      if (finished == null) return;
      cheerFor(context, finished,
          lang: ref.read(localeProvider).languageCode, her: ref.read(speaksToHerProvider), name: ref.read(companionPrefsProvider).name);
    });
    ref.listen(heartProvider, (_, __) => _shareWithFamily());
    ref.listen(familyProvider.select((f) => f.family?.id), (_, __) => _shareWithFamily());
    final l10n = AppLocalizations.of(context);
    ref.listen<String?>(nextStepsProvider.select((s) => s.firstOrNull?.id), _onNextStep);
    final tabs = [
      _TabSpec('📔', l10n.get('today')),
      _TabSpec('📊', l10n.get('insights')),
      _TabSpec('⚙️', l10n.get('settings')),
    ];
    final said = _said;
    final grown = ref.watch(userRoleProvider) != UserRole.child, list = !grown || ref.watch(dayListProvider);
    final room = _index == 0 && !list, shut = room && !ref.watch(bookOpenProvider);
    final below = _BottomBar.height + MediaQuery.viewPaddingOf(context).bottom;

    return PopScope(
      canPop: _index != 0 || room || !grown,
      onPopInvokedWithResult: (popped, _) => popped || room ? null : _toRoom(),
      child: Scaffold(
      extendBody: true,
      body: CoachStage(
        circle: true,
        away: room,
        page: 'today',
        child: Stack(
        children: [
          Positioned.fill(
            child: NotificationListener<ScrollNotification>(
              onNotification: (n) {
                if (n.depth == 0 && n.metrics.axis == Axis.vertical) _scrolled = n.metrics.pixels;
                return false;
              },
              child: NotebookPages(index: _index, pages: [
                AnimatedSwitcher(duration: AppMotion.medium, child: list ? const DashboardScreen() : RoomHome(below: below)),
                const AnalyticsScreen(),
                const SettingsScreen(),
              ]),
            ),
          ),
          const Positioned.fill(child: PageAir()),
          if (_index == 0 && list && grown)
            PositionedDirectional(
              start: AppSpace.page,
              bottom: below + 2,
              child: DecoratedBox(
                decoration: BoxDecoration(color: context.palette.card, borderRadius: BorderRadius.circular(10), boxShadow: [BoxShadow(color: context.palette.shadow, blurRadius: 8, offset: const Offset(0, 3))]),
                child: PaperButton(label: l10n.get('roomBack', her: ref.watch(speaksToHerProvider)), onTap: _toRoom),
              ),
            ),
          if (said != null)
            PositionedDirectional(
              start: 56,
              end: AppSpace.page,
              bottom: _BottomBar.height + MediaQuery.viewPaddingOf(context).bottom - 2,
              child: CoachBubble(key: ValueKey(said.id), step: said, onClose: _hush),
            ),
        ],
      )),
      bottomNavigationBar: AnimatedSlide(
        offset: Offset(0, shut ? 1.2 : 0),
        duration: AppMotion.slow,
        curve: AppMotion.emphasized,
        child: _BottomBar(
        tabs: tabs,
        index: _index,
        onTap: (i) {
          if (i == _index) {
            if (i == 0 && list && grown) _toRoom();
            return;
          }
          PaperSounds.play(PaperSound.page);
          _hushTimer?.cancel();
          setState(() {
            _index = i;
            _scrolled = 0;
            _said = null;
          });
        },
      )),
    ));
  }
}

class _TabSpec {
  final String emoji;
  final String label;
  const _TabSpec(this.emoji, this.label);
}

/// The bottom of the notebook: a slip of paper with the three tabs, and the
/// coach in its own circle beside it.
class _BottomBar extends StatelessWidget {
  static const height = 88.0;

  final List<_TabSpec> tabs;
  final int index;
  final ValueChanged<int> onTap;

  const _BottomBar({required this.tabs, required this.index, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return DecoratedBox(
      // The page fades out behind the bar, so nothing reads through it.
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [p.paper.withValues(alpha: 0), p.paper.withValues(alpha: 0.94), p.paper],
          stops: const [0, 0.45, 1],
        ),
      ),
      child: SizedBox(
        height: height + bottom,
        child: Padding(
          padding: EdgeInsets.fromLTRB(AppSpace.page, 10, AppSpace.page, 12 + bottom),
          child: Row(
            children: [
              Expanded(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(9),
                    boxShadow: [BoxShadow(color: p.shadow, blurRadius: 12, offset: const Offset(0, 4))],
                  ),
                  child: SketchBorder(
                    color: p.border,
                    width: 1.3,
                    seed: 31,
                    fill: p.card,
                    child: Stack(
                      children: [
                        // the marker stroke under the open tab slides across
                        AnimatedAlign(
                          duration: const Duration(milliseconds: 380),
                          curve: AppMotion.emphasized,
                          alignment: AlignmentDirectional(tabs.length == 1 ? 0 : -1 + 2 * index / (tabs.length - 1), 0),
                          child: FractionallySizedBox(
                            widthFactor: 1 / tabs.length,
                            heightFactor: 1,
                            child: Padding(
                              padding: const EdgeInsets.all(6),
                              child: SketchBorder(
                                color: Colors.transparent,
                                fill: p.highlighter,
                                seed: 40,
                                child: const SizedBox.expand(),
                              ),
                            ),
                          ),
                        ),
                        Row(
                          children: [
                            for (var i = 0; i < tabs.length; i++)
                              Expanded(child: _Tab(spec: tabs[i], selected: i == index, onTap: () => onTap(i))),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              const CoachOrb(),
            ],
          ),
        ),
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  final _TabSpec spec;
  final bool selected;
  final VoidCallback onTap;
  const _Tab({required this.spec, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      selected: selected,
      button: true,
      child: TapScale(
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedSlide(
              offset: Offset(0, selected ? -0.06 : 0),
              duration: AppMotion.medium,
              curve: Curves.easeOutBack,
              child: AnimatedScale(
                scale: selected ? 1.12 : 1,
                duration: AppMotion.medium,
                curve: Curves.easeOutBack,
                child: selected
                    ? AnimatedEmoji(spec.emoji, motion: EmojiMotion.still, size: 24, active: true, color: p.pen)
                    : EmojiGlyph(spec.emoji, size: 26, color: p.muted, colour: 0),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              spec.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.text.labelMedium?.copyWith(
                color: selected ? p.pen : p.muted,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                height: 1.2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
