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
import '../logic/sport_day.dart';
import '../logic/adhan_plan.dart';
import '../providers/adhan_provider.dart';
import '../services/adhan.dart';
import '../services/floating_coach.dart';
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
import '../services/shared_text.dart';
import '../logic/companion.dart';
import '../models/user_role.dart';
import '../providers/companion_provider.dart';
import '../providers/wellbeing_provider.dart';
import '../services/photos/photo_store.dart';
import '../logic/period_summary.dart' show Period;
import 'garden_screen.dart';
import '../widgets/periods/period_views.dart' show openDay, periodProvider;
import '../widgets/companion/cheer.dart';
import '../widgets/companion/companion_card.dart';
import '../widgets/companion/floating_pictures.dart';
import '../widgets/companion/floating_questions.dart';
import '../widgets/companion/photos.dart';
import '../data/docs/moments.dart';
import '../data/adhkar.dart';
import 'adhkar_screen.dart';
import 'calm_screen.dart' show CalmScreen;
import 'doodle_screen.dart';
import 'kid_home.dart';
import 'morning_screen.dart';
import 'reset_screen.dart' show ResetDoor, ResetScreen;
import 'section_screen.dart';
import 'news_screen.dart';
import 'door_screen.dart';
import 'hara_screen.dart';
import 'mosque_screen.dart';
import '../providers/door_provider.dart';
import '../providers/library_room_provider.dart' show hallOpenProvider;
import '../providers/mosque_provider.dart';
import '../services/knock_watch.dart';
import '../widgets/family/door_parts.dart' show showSlip;
import '../widgets/family/door_slips.dart';
import 'room_home.dart';
import 'simple_home.dart';
import 'together_screen.dart';
import '../logic/kid_age.dart';
import '../widgets/family/grown_door.dart' show askGrown;
import 'welcome_back_screen.dart';
import '../widgets/ai/ai_widgets.dart' show CoachScreen;
import '../widgets/ai/coach_orb.dart';
import '../widgets/illustrations/animated_emoji.dart';
import '../widgets/money/shared_message.dart';
import '../widgets/room/notebook.dart' show TabPaper;
import '../widgets/sky/coach_stage.dart';
import '../widgets/sky/page_air.dart';
import '../widgets/ui/motion.dart';
import '../widgets/ui/page_curl.dart';
import '../widgets/ui/paper_button.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:home_widget/home_widget.dart';
import '../data/docs/synced_doc.dart';
import '../data/family/family.dart';
import '../logic/day_score.dart';
import '../logic/habit_reminders.dart';
import '../data/docs/meetings.dart';
import '../data/docs/relatives.dart';
import '../widgets/journal/doodle_icons.dart';
import '../logic/prayer_settings.dart';

/// The parent is looking at a small child's day as cards.
final littleCardsProvider = StateProvider<bool>((ref) => false);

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
      SharedText.listen(_onSharedText);
      _floatLife; // from now on, on every return
      FloatingCoach.listen(() {
        ref.read(prayerRestProvider.notifier).look();
        writeFloatingAnswers(ref);
      });
      _onFloating();
      _back = backAfterAWhile(DateTime.now()) && ref.read(userRoleProvider) != UserRole.child;
      NotificationService.opened.addListener(_onNotification);
      if (NotificationService.opened.value != null) {
        _onNotification();
      } else {
        _greet();
      }
      lostPhoto().then((photo) {
        if (photo == null || !mounted) return;
        ref.read(userRoleProvider) == UserRole.child ? DoodleScreen.open(context, kid: true, late: photo) : keepDayPhoto(ref, photo);
      });
      if (HomeWidgetSync.supported) {
        HomeWidget.initiallyLaunchedFromHomeWidget().then(_onWidgetTap);
        _widgetTaps = HomeWidget.widgetClicked.listen(_onWidgetTap);
      }
    });
  }

  /// A message shared into the app: offer it as an expense.
  void _onSharedText(String text) {
    if (!mounted || !ref.read(onboardedProvider)) return;
    // money is a grown-up's, also when the phone is in a child's hands
    askGrown(context, ref).then((yes) {
      if (yes && mounted) showSharedMessage(context, ref, text);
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
    if (about != 'morning' && !about.startsWith('azkar_') && !about.startsWith('adhan:') && !about.startsWith('corner:') && !about.startsWith('ease:') && about != 'garden' && about != 'yesterday' && !about.startsWith('together_') && ref.read(visitProvider) == Visit.morning) return _greet();
    switch (about) {
      case 'azkar_morning' || 'azkar_evening' || 'azkar_sleep':
        openToday(ref);
        nav.push(MaterialPageRoute<void>(builder: (_) => AdhkarScreen(AdhkarTime.values.byName(about.substring(6)))));
      case 'coach' when ref.read(kidAgeProvider) != null: // the coach is right there, in their room
        openToday(ref);
        _toRoom();
      case 'coach':
        openToday(ref);
        nav.push(MaterialPageRoute<void>(builder: (_) => const CoachScreen()));
      // from the coach over other apps: its plant, and what is left of yesterday
      case 'garden':
        openToday(ref);
        GardenScreen.open(context);
      case 'yesterday':
        final now = DateTime.now();
        openDay(ref, DateTime(now.year, now.month, now.day - 1));
        ref.read(dayListProvider.notifier).state = true;
        setState(() => _index = 0);
      // ease:whispers, ...: a door of «خفّف عنك», from the coach's string of lanterns
      case _ when about.startsWith('ease:') && ResetDoor.values.asNameMap().containsKey(about.substring(5)):
        openToday(ref);
        final door = ResetDoor.values.byName(about.substring(5));
        door == ResetDoor.anger ? CalmScreen.open(context) : ResetScreen.open(context, door);
      // together_prayer, together_quran, ...: straight to doing it
      case _ when about.startsWith('together_') && Deed.values.asNameMap().containsKey(about.substring(9)):
        openToday(ref);
        final deed = Deed.values.byName(about.substring(9));
        if (ref.read(restingProvider) && (deed == Deed.prayer || deed == Deed.quran)) return;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) TogetherScreen.open(context, ref, deed);
        });
      // adhan:asr, ...: the prayer page, at the lanterns
      case _ when about.startsWith('adhan:'):
        openToday(ref);
        ref.read(dayListProvider.notifier).state = false;
        if (!ref.read(restingProvider)) ref.read(roomPageProvider.notifier).state = 'prayer';
        setState(() => _index = 0);
      // corner:water, ...: that corner of the room, from the coach over other apps
      case _ when about.startsWith('corner:'):
        openToday(ref);
        final corner = about.substring(7), room = ref.read(userRoleProvider) != UserRole.child;
        ref.read(dayListProvider.notifier).state = !room;
        if (room && !(ref.read(restingProvider) && const {'prayer', 'quran'}.contains(corner))) ref.read(roomPageProvider.notifier).state = corner;
        setState(() => _index = 0);
      case 'meeting':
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
        if (ref.read(usProvider).on && !grownOnly(ref.read(userRoleProvider))) nav.push(MaterialPageRoute<void>(builder: (_) => const SectionScreen(initialId: 'us')));
      default:
        openToday(ref);
        if (about.startsWith('step:')) {
          ref.read(dayListProvider.notifier).state = ref.read(userRoleProvider) == UserRole.child; // the coach says it in the room; children have it on their cards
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

  /// What was answered on the coach's button goes into the day, and a tap on
  /// "say them now" opens the adhkar.
  Future<void> _onFloating() async {
    ref.read(wellbeingProvider.notifier).refresh();
    ref.read(prayerRestProvider.notifier).look();
    await writeFloatingAnswers(ref);
    final opens = await FloatingCoach.opens();
    if (opens != null && mounted) NotificationService.opened.value = opens;
  }

  late final _floatLife = AppLifecycleListener(onResume: () {
    _onFloating();
    if (mounted) lookAtTheDoors(ref); // whoever knocked meanwhile
  });

  @override
  void dispose() {
    _life.dispose();
    _hushKnock();
    _floatLife.dispose();
    FloatingCoach.listen(null);
    paperRoutes.unsubscribe(this);
    SharedText.stop();
    NotificationService.opened.removeListener(_onNotification);
    _hushTimer?.cancel();
    _debounce?.cancel();
    _widgetTaps?.cancel();
    super.dispose();
  }

  /// Rebuilds the local reminders (debounced) whenever something relevant changes.
  void _scheduleReminders() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(seconds: 2), () async {
      if (!mounted) return;
      final asking = await updateFloatingAsks(ref);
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
      updateFloatingCoach(ref);
      planWellbeing(ref);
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
        resting: ref.read(openRestProvider),
        hijriOffset: ref.read(hijriOffsetProvider),
        lightDays: ref.read(lightDaysProvider),
        meetings: [for (final m in ref.read(meetingsProvider)) if (m.remind) m.at],
        mine: ref.read(habitPrefsProvider).remind && ref.read(userRoleProvider) != UserRole.child
            ? [for (final h in ref.read(myHabitsProvider)) if (!ref.read(wellbeingProvider).covers(h.id)) (id: h.id, call: h.private ? null : h.call, from: h.from)]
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
        floatingAsks: asking,
        rest: ref.read(prayerRestProvider),
      );
    });
  }

  /// Shares today's numbers (not details) with the family, if there is one.
  void _shareWithFamily() {
    final open = ref.read(currentDateProvider);
    if (!DateUtils.isSameDay(open, DateTime.now())) return;
    final circles = [for (final c in [familyProvider, friendsProvider]) if (ref.read(c).family != null) c];
    if (circles.isEmpty) return;
    final data = ref.read(dailyEntryProvider);
    final score = DayScore.of(data, ref.read(userRoleProvider), habits: ref.read(habitsProvider));
    final day = MemberDay(
      percent: score.percent,
      fard: score.fardDone,
    );
    for (final c in circles) {
      ref.read(c.notifier).publishToday(day);
    }
  }

  // --------------------------------------------------------------- the doors

  final _told = {...(Hive.box('settings').get('knocksTold', defaultValue: const []) as List).cast<String>()};
  OverlayEntry? _note;
  Timer? _noteTimer;
  String? _watching; // what the phone was last told to look for

  void _doors() {
    ref.listen(waitingInviteProvider, (_, __) => _atTheDoor());
    ref.listen(knockOpensProvider, (_, __) => _fromKnock());
    ref.listen(knocksProvider, (_, all) => _knocked(all));
    ref.listen(hallOpenProvider, (_, on) => on == 'hara' || on == 'majlis' ? _hushKnock() : null);
    final circles = [ref.watch(familyProvider.select((f) => (f.family?.id, f.waiting))).toString(), ref.watch(friendsProvider.select((f) => f.family?.id)), '${ref.watch(haraProvider.select((h) => h.circles.length))}'].join();
    final some = ref.read(familyProvider).family != null || ref.read(familyProvider).waiting || ref.read(friendsProvider).family != null || ref.read(haraProvider).circles.isNotEmpty;
    final lang = ref.watch(localeProvider).languageCode, her = ref.watch(speaksToHerProvider), uid = ref.watch(authUserIdProvider).valueOrNull;
    final now = '$uid$lang$her$circles';
    if (some && uid != null && now != _watching && ref.read(userRoleProvider) != UserRole.child) {
      _watching = now;
      unawaited(KnockWatch.start(ref.read(doorsBackendProvider), uid, lang: lang, her: her));
    }
    if (_looked) return;
    _looked = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _atTheDoor();
      _fromKnock();
      if (mounted) _knocked(ref.read(knocksProvider));
    });
  }

  bool _looked = false;

  /// An invite was touched, now or before signing in: its door opens.
  void _atTheDoor() {
    final code = ref.read(waitingInviteProvider);
    if (!mounted || code == null || !ref.read(onboardedProvider)) return;
    Navigator.of(context).popUntil((r) => r.isFirst);
    DoorScreen.open(context, code);
  }

  /// A knock told outside the app was touched.
  void _fromKnock() {
    final opens = ref.read(knockOpensProvider);
    if (!mounted || opens == null || !ref.read(onboardedProvider)) return;
    ref.read(knockOpensProvider.notifier).state = null;
    lookAtTheDoors(ref);
    if (grownOnly(ref.read(userRoleProvider))) return; // a child lets nobody in
    Navigator.of(context).popUntil((r) => r.isFirst);
    _toDoorOf(opens.$1, knock: opens.$2);
  }

  void _toDoorOf(String kind, {String? circle, bool knock = true}) {
    if (kind == 'club') {
      HaraScreen.open(context, at: circle, knock: knock);
      return;
    }
    if (kind == 'mosque') {
      MosqueScreen.open(context, ref, MosqueCircle.mine);
      return;
    }
    openToday(ref);
    ref.read(dayListProvider.notifier).state = false;
    ref.read(roomPageProvider.notifier).state = kind == 'friends' ? 'family' : (knock ? 'knock' : 'majlis');
    setState(() => _index = 0);
  }

  /// Someone new at a door of mine, while the app is open.
  void _knocked(List<Knock> all) {
    if (grownOnly(ref.read(userRoleProvider))) return; // told once a grown-up is back
    final fresh = [for (final k in all) if (!_told.contains(k.id)) k];
    _told.removeWhere((id) => !all.any((k) => k.id == id)); // who left may knock again
    if (fresh.isEmpty || !mounted || !ref.read(onboardedProvider)) return;
    _told.addAll([for (final k in fresh) k.id]);
    Hive.box('settings').put('knocksTold', _told.toList());
    final k = fresh.first;
    // where it can be seen already, nothing more is said
    final here = ref.read(hallOpenProvider);
    if (k.circle.kind == 'family' && here == 'majlis' || k.circle.kind == 'club' && here == 'hara') return;
    _hushKnock();
    PaperSounds.play(PaperSound.crinkle);
    _note = OverlayEntry(
      builder: (c) => Positioned(
        left: 14,
        right: 14,
        top: MediaQuery.viewPaddingOf(c).top + 8,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Material(
              type: MaterialType.transparency,
              child: TweenAnimationBuilder(
                tween: Tween(begin: -1.0, end: 0.0),
                duration: MediaQuery.maybeDisableAnimationsOf(c) ?? false ? Duration.zero : const Duration(milliseconds: 380),
                curve: Curves.easeOutCubic,
                builder: (_, t, child) => Transform.translate(offset: Offset(0, 160 * t), child: child),
                child: KnockNote(
                  knock: k,
                  onShut: _hushKnock,
                  onSee: () {
                    _hushKnock();
                    Navigator.of(context).popUntil((r) => r.isFirst);
                    _toDoorOf(k.circle.kind, circle: k.circle.id);
                    if (k.circle.kind == 'friends') showSlip<void>(context, (s) => KnockSlip(knock: k, onShut: () => Navigator.maybePop(s)));
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
    Overlay.of(context, rootOverlay: true).insert(_note!);
    _noteTimer = Timer(const Duration(seconds: 12), _hushKnock);
  }

  void _hushKnock() {
    _noteTimer?.cancel();
    _note?.remove();
    _note = null;
  }

  void _turnTo(int page) {
    PaperSounds.play(PaperSound.page);
    _hushTimer?.cancel();
    setState(() {
      _index = page;
      _scrolled = 0;
      _said = null;
    });
  }

  /// Back in the room, as it was left.
  void _toRoom() {
    PaperSounds.play(PaperSound.page);
    ref.read(dayListProvider.notifier).state = false;
    ref.read(littleCardsProvider.notifier).state = false;
  }

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(onboardedProvider)) return const OnboardingScreen();
    _doors();
    ref.listen(remindersProvider, (_, __) => _scheduleReminders());
    ref.listen(coachLookProvider, (_, __) => _scheduleReminders());
    ref.listen(floatingTurnedProvider, (_, __) => _scheduleReminders());
    ref.listen(adhanPrefsProvider, (_, __) => _scheduleReminders());
    ref.listen(relativesProvider, (_, __) => _scheduleReminders());
    ref.listen(meetingsProvider, (_, __) => _scheduleReminders());
    ref.listen(myHabitsProvider, (_, __) => _scheduleReminders());
    ref.listen(habitPrefsProvider.select((h) => h.remind), (_, __) => _scheduleReminders());
    ref.listen(usProvider.select((u) => u.remindsAt), (_, __) => _scheduleReminders());
    ref.listen(cityProvider, (_, __) => _scheduleReminders());
    ref.listen(wellbeingProvider, (_, __) => _scheduleReminders());
    ref.listen(floatingMoveProvider, (_, __) => _scheduleReminders());
    ref.listen(hifzProvider, (_, __) => _scheduleReminders());
    // an undo belongs to the page it was offered on
    ref.listen(currentDateProvider, (a, b) {
      if (a != null && !DateUtils.isSameDay(a, b)) ScaffoldMessenger.of(context).hideCurrentSnackBar();
    });
    ref.listen(prayerRulesProvider, (_, __) => _scheduleReminders());
    ref.listen(visitsProvider, (_, __) => _scheduleReminders());
    ref.listen(openRestProvider, (_, __) => _scheduleReminders());
    ref.listen(lightDaysProvider, (_, __) => _scheduleReminders());
    ref.listen(companionPrefsProvider, (_, __) => _scheduleReminders());
    ref.listen(visitProvider, (_, next) {
      if (next == Visit.morning) _greet();
    });
    ref.listen(dailyEntryProvider, (_, __) => _scheduleReminders());
    ref.listen(localeProvider, (_, __) => _scheduleReminders());
    ref.listen(momentsProvider, (_, __) => _scheduleReminders());
    ref.listen(prayerRestProvider, (_, __) => _scheduleReminders());
    ref.listen(userRoleProvider, (_, __) => _scheduleReminders());
    ref.listen(dailyEntryProvider, (_, __) => _shareWithFamily());
    ref.listen(dailyEntryProvider, (before, after) {
      if (before == null || ref.read(userRoleProvider) == UserRole.child) return; // children have their own
      if (!DateUtils.isSameDay(ref.read(currentDateProvider), DateTime.now())) return;
      final finished = finishedNow(before, after);
      if (finished == null) return;
      cheerFor(context, finished,
          lang: ref.read(localeProvider).languageCode, her: ref.read(speaksToHerProvider), name: ref.read(companionPrefsProvider).name);
    });
    ref.listen(familyProvider.select((f) => f.family?.id), (_, __) => _shareWithFamily());
    ref.listen(friendsProvider.select((f) => f.family?.id), (_, __) => _shareWithFamily());
    final l10n = AppLocalizations.of(context);
    ref.listen<String?>(nextStepsProvider.select((s) => s.firstOrNull?.id), _onNextStep);
    final tabs = [
      _TabSpec('📔', l10n.get('today')),
      _TabSpec('📊', l10n.get('insights')),
      _TabSpec('⚙️', l10n.get('settings')),
    ];
    final said = _said;
    final grown = ref.watch(userRoleProvider) != UserRole.child, age = ref.watch(kidAgeProvider);
    // for a child who doesn't read, only a parent opens the cards
    final list = ref.watch(dayListProvider) && (age != KidAge.little || ref.watch(littleCardsProvider));
    final simple = grown && ref.watch(simpleLookProvider);
    final room = _index == 0 && !list;
    final below = _BottomBar.height + MediaQuery.viewPaddingOf(context).bottom;

    return PopScope(
      canPop: _index != 0 || room,
      onPopInvokedWithResult: (popped, _) => popped || room ? null : _toRoom(),
      child: Scaffold(
      extendBody: true,
      body: CoachStage(
        circle: true,
        away: room || age != null,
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
                AnimatedSwitcher(duration: AppMotion.medium, child: list ? const DashboardScreen() : !grown ? const KidHome() : simple ? SimpleHome(onSettings: () => _turnTo(2)) : RoomHome(onInsights: () => _turnTo(1), onSettings: () => _turnTo(2))),
                const AnalyticsScreen(),
                const SettingsScreen(),
              ]),
            ),
          ),
          const Positioned.fill(child: PageAir()),
          // the day's page has its own way back, in the row of its looks
          if (_index == 0 && list && ref.watch(periodProvider) != Period.day)
            PositionedDirectional(
              start: AppSpace.page,
              bottom: below + 2,
              child: PaperButton(filled: true, label: l10n.get('roomBack', her: ref.watch(speaksToHerProvider)), onTap: _toRoom),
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
      // in the room the notebook has tabs of its own
      bottomNavigationBar: room ? null : _BottomBar(
        orb: age == null, // what is written to the coach is the grown-ups'
        tabs: tabs,
        index: _index,
        onTap: (i) {
          if (i == _index) {
            if (i == 0 && list) _toRoom();
            return;
          }
          _turnTo(i);
        },
      ),
    ));
  }
}

class _TabSpec {
  final String emoji;
  final String label;
  const _TabSpec(this.emoji, this.label);
}

/// The bottom of the notebook: the paper tabs of its pages standing up out of
/// the edge, and the coach in its own circle beside them.
class _BottomBar extends StatelessWidget {
  static const height = 76.0;
  static const _colors = [Color(0xFFF3C766), Color(0xFFA8CBE0), Color(0xFFCDB6DA)];

  final List<_TabSpec> tabs;
  final int index;
  final ValueChanged<int> onTap;

  final bool orb;
  const _BottomBar({this.orb = true, required this.tabs, required this.index, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = context.palette, bottom = MediaQuery.paddingOf(context).bottom;
    return DecoratedBox(
      // The page fades out behind the tabs, so nothing reads through them.
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [p.paper.withValues(alpha: 0), p.paper.withValues(alpha: 0.94), p.paper], stops: const [0, 0.45, 1]),
      ),
      child: SizedBox(
        height: height + bottom,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.page),
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final (i, t) in tabs.indexed) Expanded(child: _Tab(spec: t, color: _colors[i % 3], selected: i == index, below: bottom, onTap: () => onTap(i))),
            if (orb) ...[
              const SizedBox(width: 10),
              Padding(padding: EdgeInsets.only(bottom: 8 + bottom), child: const Center(child: CoachOrb())),
            ],
          ]),
        ),
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  final _TabSpec spec;
  final Color color;
  final bool selected;
  final double below;
  final VoidCallback onTap;
  const _Tab({required this.spec, required this.color, required this.selected, required this.below, required this.onTap});

  @override
  Widget build(BuildContext context) {
    const ink = Color(0xFF2A3350);
    return Semantics(
      selected: selected,
      button: true,
      child: TapScale(
        onTap: onTap,
        scale: 0.97,
        child: AnimatedPadding(
          duration: AppMotion.medium,
          curve: Curves.easeOutBack,
          padding: EdgeInsets.only(top: selected ? 6 : 16, left: 3, right: 3),
          child: ClipRect(
            clipper: const _AboveEdge(),
            child: CustomPaint(
              painter: TabPaper(color, selected),
              child: Padding(
                padding: EdgeInsets.fromLTRB(4, 6, 4, below),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  selected ? AnimatedEmoji(spec.emoji, motion: EmojiMotion.still, size: 23, active: true, color: ink) : EmojiGlyph(spec.emoji, size: 22, color: ink, colour: 0),
                  MediaQuery.withClampedTextScaling(
                    maxScaleFactor: 1.2,
                    child: Text(spec.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.labelMedium?.copyWith(color: ink, fontWeight: selected ? FontWeight.w800 : FontWeight.w500, height: 1.25)),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AboveEdge extends CustomClipper<Rect> {
  const _AboveEdge();

  @override
  Rect getClip(Size size) => Rect.fromLTRB(-8, -20, size.width + 8, size.height);

  @override
  bool shouldReclip(_AboveEdge old) => false;
}
