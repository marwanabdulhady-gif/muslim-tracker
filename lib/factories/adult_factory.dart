import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/bayti_provider.dart';
import '../widgets/family/bayti_card.dart';
import '../providers/my_habits_provider.dart';
import '../providers/us_provider.dart';
import '../widgets/habits/my_habits_card.dart';
import '../widgets/heart/gentle_words_view.dart';
import '../widgets/heart/care_card.dart';
import '../widgets/ui/undo.dart';
import '../widgets/heart/us_card.dart';
import '../widgets/illustrations/habit_icons.dart';
import '../widgets/illustrations/pack_icons.dart';
import '../data/docs/journal.dart';
import '../data/docs/moments.dart';
import '../data/docs/plans.dart' show plansProvider;
import '../widgets/garden/plan_plants.dart' show potPainter;
import '../widgets/plans/plan_pages.dart' show PlansPage;
import '../widgets/room/journal_page.dart';
import '../data/quran_data.dart';
import '../data/suggested_tasks.dart';
import '../providers/voice_provider.dart';
import '../services/voice/voice_device.dart';
import '../widgets/companion/companion_card.dart';
import '../data/adhkar.dart';
import '../screens/adhkar_screen.dart';
import '../widgets/voice/voice_notes_card.dart';
import '../l10n/app_localizations.dart';
import '../l10n/tile_words.dart';
import '../widgets/room/page_parts.dart';
import '../widgets/room/day_page.dart' show DayLanterns;
import '../screens/focus_screen.dart';
import '../widgets/quran/together_buttons.dart';
import '../logic/day_score.dart';
import '../logic/dialect_profile.dart';
import '../models/daily_entry.dart';
import '../providers/app_providers.dart';
import '../providers/preferences_provider.dart';
import '../screens/plan_screens.dart';
import '../theme/app_palette.dart';
import '../theme/app_tokens.dart';
import '../widgets/dashboard/prayer_widgets.dart';
import '../widgets/rest/rest_corner.dart';
import '../logic/prayer_schedule.dart';
import '../providers/rukhsah_provider.dart';
import '../widgets/journal/decor.dart';
import '../widgets/journal/paper.dart';
import '../widgets/journal/sketch.dart';
import '../widgets/stateful_text_field.dart';
import '../widgets/ui/cards.dart';
import '../widgets/ui/inputs.dart';
import '../widgets/ui/motion.dart';
import '../widgets/ui/paper_button.dart';
import '../widgets/ui/water_glass.dart';
import '../widgets/illustrations/animated_emoji.dart';
import '../widgets/illustrations/base.dart';
import '../widgets/illustrations/room.dart' show gamiyaPainter;
import '../widgets/illustrations/scenes.dart';
import '../logic/hifz.dart';
import '../widgets/dashboard/hifz_card.dart';
import '../widgets/dashboard/ease_card.dart';
import '../widgets/illustrations/light_icons.dart' show blanketPainter;
import '../screens/make_up_screen.dart' show MakeUpDoor;
import '../widgets/dashboard/worship_extras.dart';
import '../widgets/knowledge/library_widgets.dart';
import '../widgets/fitness/sport_panel.dart';
import '../data/docs/library.dart';
import '../data/docs/fitness.dart';
import '../data/docs/expenses.dart';
import '../widgets/money/money_widgets.dart';
import '../widgets/money/tile_page.dart';
import '../data/docs/synced_doc.dart';
import '../data/docs/heart.dart';
import '../data/family/family.dart';
import '../widgets/heart/heart_widgets.dart';
import '../widgets/family/family_widgets.dart';
import '../widgets/family/gamiya_page.dart';
import '../widgets/family/house_jar.dart';
import '../widgets/family/relatives_widgets.dart';
import '../data/docs/relatives.dart';
import 'section_factory.dart';
import '../widgets/journal/doodle_icons.dart';
import '../providers/companion_provider.dart';
import '../widgets/journal/ink_text.dart';


/// Journal page sections for adults. One implementation for men and women;
/// [female] switches the few parts that differ (household notes, hijab check,
/// how suggestions are added, ink colors).
class AdultFactory implements SectionFactory {
  final bool female;
  const AdultFactory({required this.female});

  @override
  List<SectionDef> sections(BuildContext context, WidgetRef ref, DailyEntry data) {
    final l10n = AppLocalizations.of(context);
    final habits = ref.watch(habitsProvider);
    bool on(String h) => habits.contains(h);
    final pen = context.palette.pen;
    final day = dayKey(ref.watch(currentDateProvider));

    // Small numbers shown on each overview tile.
    final azkarDone = [data.azkar['morning'] == true, data.azkar['evening'] == true].where((e) => e).length;
    final quranDone = (data.quranRead ? 1 : 0) + azkarDone;
    final fard = fardPrayers.where((k) => data.prayerStatus[k]?.fard == true).length;
    final rests = female && _rests(ref);
    final todos = data.roleSpecificTasks.entries.where((e) => isCustomTodoKey(e.key)).toList();
    final taskDone = (data.mainTaskCompleted ? 1 : 0) + todos.where((e) => e.value).length;
    final houseDone = householdKeys.where((k) => data.roleSpecificTasks[k] == true).length;
    const parentKeys = ['callParents', 'visitParents', 'duaaParents', 'helpParents', 'remindParents'];
    final parentsDone = parentKeys.where((k) => data.roleSpecificTasks[k] == true).length + (data.silatRahim ? 1 : 0);
    final lib = ref.watch(libraryProvider);
    final libToday = lib.fold<int>(0, (a, e) => a + e.unitsOn(day));
    final video = data.roleSpecificTasks['usefulVideo'] ?? false;
    final knowDone = (data.knowledgeCompleted ? 1 : 0) + (video ? 1 : 0);
    final fit = ref.watch(fitnessProvider);
    final fitMin = fit.minutesOn(day);
    final stars = (data.selfCareProgress / 20).round();
    final heart = ref.watch(heartProvider);
    final moods = heart.moodsOn(day);
    final renewed = heart.renewedOn(day).length;
    final fam = ref.watch(familyProvider);
    final friends = ref.watch(friendsProvider);
    final spend = ref.watch(expensesProvider);
    final moments = ref.watch(momentsProvider).on(day);
    final recordings = ref.watch(voiceNotesProvider(day)).valueOrNull ?? const [];

    final small = ref.watch(myHabitsProvider);
    final smallDone = small.where((h) => data.roleSpecificTasks[h.id] == true).length;
    final hifzDue = ref.watch(hifzDueProvider);
    final us = ref.watch(usProvider), usDay = us.day(day);

    return [
      if (on(Habit.quran))
        SectionDef(
          id: 'quran',
          title: l10n.get('quranZone'),
          color: CategoryColors.quran,
          painter: mushafPainter,
          progress: quranDone / 3,
          summary: '${data.quranRead ? '✓ ' : ''}${l10n.get('quranWord')} · ${data.quranPages} ${l10n.get('pages')} · ${l10n.get('azkarShort')} $azkarDone/2',
          // the day's portion and the adhkar, and the hifz beside them
          build: (c) => PageParts(page: 'quran', color: CategoryColors.quran, parts: [
            PagePart('quran', l10n.get('partQuran'), (c) => _quran(c, ref, data, 0)),
            PagePart('hifz', l10n.get(hifzDue ? 'partHifzDue' : 'partHifz'), (c) => const HifzCard(index: 1)),
          ]),
        ),
      SectionDef(
        id: 'prayer',
        title: l10n.get('prayerZone'),
        color: pen,
        painter: prayingPainter(her: female),
        progress: rests ? null : fard / 5,
        summary: rests ? l10n.get('rukhsahTitle') : '$fard / 5 ${l10n.get('fard')}',
        build: (c) => _prayers(c, ref, data, 1),
      ),
      if (on(Habit.tasks))
        SectionDef(
          id: 'tasks',
          title: l10n.get('taskZone'),
          color: CategoryColors.tasks,
          painter: targetPainter,
          progress: taskDone / (1 + todos.length),
          summary: data.mainTask.trim().isEmpty
              ? l10n.get('noTask')
              : '${data.mainTaskCompleted ? '✓ ' : '★ '}${data.mainTask}',
          build: (c) => _tasks(c, ref, data, 2),
        ),
      if (female && on(Habit.household))
        SectionDef(
          id: 'household',
          title: l10n.get('household'),
          color: CategoryColors.household,
          painter: homePainter,
          progress: houseDone / householdKeys.length,
          summary: '$houseDone / ${householdKeys.length}',
          build: (c) => _household(c, ref, data, 3),
        ),
      if (on(Habit.parents))
        SectionDef(
          id: 'parents',
          title: l10n.get('parentsCorner'),
          color: CategoryColors.family,
          painter: parentsPainter,
          progress: parentsDone / 6,
          summary: '$parentsDone / 6${data.familyTiesName.isNotEmpty ? ' · ${data.familyTiesName}' : ''}',
          build: (c) => _parents(c, ref, data, 4),
        ),
      if (on(Habit.knowledge))
        SectionDef(
          id: 'knowledge',
          title: l10n.get('knowledgeZone'),
          color: CategoryColors.knowledge,
          painter: growingBookPainter,
          progress: knowDone / 2,
          summary: lib.isEmpty
              ? l10n.get('myLibrary')
              : '📚 ${lib.where((e) => !e.finished).length} · ${l10n.get('today')} +$libToday',
          build: (c) => _knowledge(c, ref, data, 0),
        ),
      if (on(Habit.fitness))
        SectionDef(
          id: 'fitness',
          title: l10n.get('fitnessZone'),
          color: female ? CategoryColors.tasks : CategoryColors.fitness,
          painter: sportPainter(her: female),
          progress: fitMin > 0 ? 1 : null, // never a share of some target
          summary: '⏱ $fitMin ${l10n.get('minShort')}',
          build: (c) => _fitness(c, ref, data, 1),
        ),
      if (on(Habit.selfCare))
        SectionDef(
          id: 'selfCare',
          title: female ? l10n.get('hijabProgress') : l10n.get('gazeLowering'),
          color: female ? CategoryColors.hijab : CategoryColors.selfCare,
          painter: female ? hijabBloomPainter : loweredGazePainter,
          progress: data.selfCareProgress / 100,
          summary: '${'★' * stars}${'☆' * (5 - stars)}',
          build: (c) => _selfCare(c, ref, data, 2),
        ),
      if (female && on(Habit.care))
        SectionDef(
          id: 'care',
          title: l10n.get('careTitle'),
          color: careColor,
          painter: creamPainter,
          summary: l10n.get('careShort'),
          build: (c) => const CareCard(index: 2),
        ),
      if (on(Habit.water))
        SectionDef(
          id: 'water',
          title: l10n.get('waterTracker'),
          color: CategoryColors.water,
          painter: glassPainter,
          progress: (data.waterIntake / 8).clamp(0.0, 1.0),
          summary: '💧 ${data.waterIntake} / 8 ${l10n.get('glasses')}',
          build: (c) => _water(c, ref, data, 3),
        ),
      if (on(Habit.money))
        SectionDef(
          id: 'money',
          title: l10n.get('moneyZone'),
          color: CategoryColors.money,
          painter: walletPainter,
          progress: spend.on(day).isEmpty ? 0 : 1,
          summary: '💸 ${money(spend.totalOn(day))} ${l10n.get('cur_${spend.currency}')}',
          // the day's spending, and what is put by «تحت البلاطة»
          build: (c) => PageParts(page: 'money', color: CategoryColors.money, parts: [
            PagePart('money', TileWords(l10n)('spend'), (c) => _money(c, ref, 0)),
            PagePart('tile', TileWords(l10n)('part'), (c) => const TilePage()),
          ]),
        ),
      SectionDef(
        id: 'plans',
        title: l10n.get('plTitle'),
        color: const Color(0xFF6BAA8A),
        painter: potPainter,
        summary: [for (final p in ref.watch(plansProvider)) if (p.inHand) p.title].take(2).join(' · '),
        build: (c) => const PlansPage(),
      ),
      SectionDef(
        id: 'habits',
        title: l10n.get('myPack'),
        color: habitsColor,
        painter: small.isEmpty ? plantPainter : (small.where((h) => data.roleSpecificTasks[h.id] != true).firstOrNull ?? small.last).painter,
        progress: small.isEmpty ? null : smallDone / small.length,
        summary: small.isEmpty ? l10n.get('packShort', her: female) : '$smallDone / ${small.length}',
        build: (c) => const MyHabitsCard(index: 1),
      ),
      // each small habit also has a page of its own, in the corner it belongs to
      for (final h in small)
        SectionDef(
          id: h.id,
          title: h.name.of(ref.watch(localeProvider).languageCode, her: female),
          color: h.color,
          painter: h.painter,
          progress: data.roleSpecificTasks[h.id] == true ? 1 : 0,
          summary: h.call.of(ref.watch(localeProvider).languageCode, her: female),
          build: (c) => MyHabitsCard(index: 1, only: h.id),
        ),
      if (female && us.on)
        SectionDef(
          id: 'us',
          title: l10n.get('usTitle'),
          color: usColor,
          painter: togetherPainter,
          progress: (usDay.food.isEmpty ? 0 : 1 / 3) + (usDay.spoiled.isEmpty ? 0 : 1 / 3) + (usDay.renewed ? 1 / 3 : 0),
          summary: l10n.get('usShort'),
          build: (c) => const UsCard(index: 2),
        ),
      // his own quiet corner of the home, once he opens it
      if (!female && ref.watch(baytiProvider).on)
        SectionDef(
          id: 'bayti',
          title: l10n.get('btTitle'),
          color: baytiColor,
          painter: homePainter,
          summary: l10n.get('btShort'),
          build: (c) => const BaytiCard(index: 2),
        ),
      SectionDef(
        id: 'mood',
        title: l10n.get('moodTracker'),
        color: moodColor,
        emoji: heart.lastMood(day) ?? '🙂',
        progress: moods.length / moodSlots.length,
        summary: moods.isEmpty
            ? DialectProfile.of(ref.watch(coachDialectProvider))
                .moodAsk(ref.watch(localeProvider).languageCode, short: true, her: ref.watch(speaksToHerProvider))
            : [for (final s in moodSlots) moods[s.id] ?? '·'].join(' '),
        build: (c) => const MoodCard(index: 0),
      ),
      SectionDef(
        id: 'ease',
        title: l10n.get('easeTitle', her: ref.watch(speaksToHerProvider)),
        color: easeColor,
        painter: blanketPainter,
        summary: l10n.get('easeShort'),
        build: (c) => const EaseCard(index: 1),
      ),
      SectionDef(
        id: 'niyyah',
        title: l10n.get('niyyahTitle'),
        color: niyyahColor,
        emoji: '🤍',
        progress: renewed / heart.items.length,
        summary: l10n.fmt('niyyahCount', {'n': renewed, 'm': heart.items.length}),
        build: (c) => const NiyyahCard(index: 1),
      ),
      SectionDef(
        id: 'family',
        title: l10n.get('peopleTitle'),
        color: familyColor,
        emoji: fam.unseen + friends.unseen > 0 ? '💌' : '👨‍👩‍👧‍👦',
        summary: fam.family == null && friends.family == null
            ? l10n.get('peopleAddShort')
            : [
                if (fam.family != null) '${fam.family!.name} · ${fam.members.length} 👤',
                if (friends.family != null) '${friends.family!.name} · ${friends.members.length} 👤',
                if (fam.unseen + friends.unseen > 0) '💌 ${fam.unseen + friends.unseen}',
              ].join(' · '),
        // the family and the friends: the same quiet circle, one at a time
        build: (c) => PageParts(page: 'family', color: familyColor, parts: [
          PagePart('family', l10n.get('familyTitle') + (fam.unseen > 0 ? ' 💌' : ''),
              (c) => female ? const FamilyCard(index: 2) : const Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [BaytiInvitation(), FamilyCard(index: 2), BaytiLater()])),
          PagePart('friends', l10n.get('friendsTitle') + (friends.unseen > 0 ? ' 💌' : ''), (c) => const FamilyCard(index: 2, kind: 'friends')),
          PagePart('jar', l10n.get('jarTab'), (c) => const HouseJarPage()),
        ]),
      ),
      SectionDef(
        id: 'gamiya',
        title: l10n.get('gmTitle'),
        color: gamiyaColor,
        painter: gamiyaPainter,
        summary: l10n.get('gmShort'),
        build: (c) => const GamiyaPage(),
      ),
      SectionDef(
        id: 'journal',
        title: l10n.get('journalTitle'),
        color: CategoryColors.streak,
        emoji: '📔',
        progress: data.reflection.trim().isEmpty ? null : 1,
        // what is written there isn't shown outside it
        summary: l10n.get((ref.watch(journalProvider)[dayKey(ref.watch(currentDateProvider))]?.pieces ?? const []).isEmpty ? 'journalSum' : 'journalSumDone'),
        // one place to keep the day: in words, a moment, a voice, and its review
        build: (c) => PageParts(page: 'journal', color: CategoryColors.streak, parts: [
          PagePart('journal', l10n.get('partJournal'),
              (c) => SectionCard(index: 2, title: l10n.get('journalTitle'), emoji: '📔', color: CategoryColors.streak, child: const SizedBox(height: 540, child: JournalPage()))),
          PagePart('moments', moments.isEmpty ? l10n.get('partMoments') : '${l10n.get('partMoments')} ${moments.length}', (c) => const MomentsCard(index: 3)),
          if (VoiceDevice.supported)
            PagePart('voice', recordings.isEmpty ? l10n.get('partVoice') : '${l10n.get('partVoice')} ${recordings.length}', (c) => const VoiceNotesCard(index: 3)),
          PagePart('reflection', l10n.get('partReflection') + (data.reflection.trim().isEmpty ? '' : ' ✓'), (c) => const ReflectionCard(index: 2)),
        ]),
      ),
    ];
  }

  // ---------------------------------------------------------------- Quran

  Widget _quran(BuildContext context, WidgetRef ref, DailyEntry data, int i) {
    final l10n = AppLocalizations.of(context);
    final notifier = ref.read(dailyEntryProvider.notifier);
    final lang = ref.watch(localeProvider).languageCode;
    final done = [data.quranRead, data.azkar['morning'] == true, data.azkar['evening'] == true].where((e) => e).length;
    final surahs = QuranData.getSurahsForJuz(data.quranJuz, lang);
    const c = CategoryColors.quran;

    return SectionCard(
      index: i,
      title: l10n.get('quranZone'),
      illustration: Illustration(painter: mushafPainter, color: c, done: done == 3, period: const Duration(seconds: 5)),
      color: c,
      progress: done / 3,
      paper: PaperKind.ruled,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                flex: 2,
                child: PickerField(
                  label: l10n.get('juz'),
                  value: data.quranJuz == 0 ? null : '${data.quranJuz}',
                  icon: Icons.bookmark_border_rounded,
                  onTap: () async {
                    final juz = await showPickerSheet<int>(
                      context: context,
                      title: l10n.get('selectJuz'),
                      items: List.generate(30, (i) => i + 1),
                      labelOf: (j) => '$j',
                      selected: data.quranJuz == 0 ? null : data.quranJuz,
                    );
                    if (juz != null) {
                      notifier.updateQuranJuz(juz);
                      notifier.updateQuranSurah('');
                    }
                  },
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                flex: 3,
                child: PickerField(
                  label: l10n.get('surahName'),
                  value: data.quranSurah.isEmpty ? null : data.quranSurah,
                  icon: Icons.menu_book_rounded,
                  onTap: () async {
                    if (surahs.isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.get('chooseJuzFirst'))));
                      return;
                    }
                    final s = await showPickerSheet<String>(
                      context: context,
                      title: l10n.get('selectSurah'),
                      items: surahs,
                      labelOf: (s) => s,
                      selected: data.quranSurah,
                      columns: 2,
                    );
                    if (s != null) notifier.updateQuranSurah(s);
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          CheckRow(
            label: l10n.get('quranWord'),
            color: c,
            checked: data.quranRead,
            onTap: () => notifier.updateQuranRead(!data.quranRead),
          ),
          KhatmaBlock(color: c),
          const SizedBox(height: 10),
          QuranTogether(color: c),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: CheckTile(
                  art: Illustration(
                    painter: sunrisePainter,
                    color: CategoryColors.morning,
                    size: 62,
                    done: data.azkar['morning'] ?? false,
                    period: const Duration(seconds: 6),
                  ),
                  label: l10n.get('morningAzkar'),
                  color: CategoryColors.morning,
                  checked: data.azkar['morning'] ?? false,
                  seed: 1,
                  onTap: () => notifier.updateAzkar('morning', !(data.azkar['morning'] ?? false)),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: CheckTile(
                  art: Illustration(
                    painter: moonPainter,
                    color: CategoryColors.evening,
                    size: 62,
                    done: data.azkar['evening'] ?? false,
                  ),
                  label: l10n.get('eveningAzkar'),
                  color: CategoryColors.evening,
                  checked: data.azkar['evening'] ?? false,
                  seed: 2,
                  onTap: () => notifier.updateAzkar('evening', !(data.azkar['evening'] ?? false)),
                ),
              ),
            ],
          ),
          Row(children: [
            Expanded(child: ReadAdhkarButton(AdhkarTime.morning, color: CategoryColors.morning)),
            const SizedBox(width: 12),
            Expanded(child: ReadAdhkarButton(AdhkarTime.evening, color: CategoryColors.evening)),
          ]),
          Row(children: [
            Expanded(
              child: CheckRow(
                label: l10n.get('sleepAzkar'),
                color: CategoryColors.evening,
                checked: data.azkar['sleep'] ?? false,
                onTap: () => notifier.updateAzkar('sleep', !(data.azkar['sleep'] ?? false)),
              ),
            ),
            // on a narrow page the button gives way, not the check
            Flexible(child: FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerEnd, child: ReadAdhkarButton(AdhkarTime.sleep, color: CategoryColors.evening))),
          ]),
          const SizedBox(height: 16),
          SalawatCounter(color: c),
        ],
      ),
    );
  }

  // -------------------------------------------------------------- Prayers

  /// Whether the page that's open is of a day of rest from prayer.
  static bool _rests(WidgetRef ref) {
    final day = ref.watch(currentDateProvider), now = ref.watch(timeProvider);
    return ref.watch(restDaysProvider).at(isSameDay(day, now) ? now : DateTime(day.year, day.month, day.day, 23, 59)) || (ref.watch(restingProvider) && isSameDay(day, now));
  }

  Widget _prayers(BuildContext context, WidgetRef ref, DailyEntry data, int i) {
    final l10n = AppLocalizations.of(context);
    final c = context.palette.pen;
    if (female && _rests(ref)) return RestCorner(index: i);
    return SectionCard(
      index: i,
      title: l10n.get('prayerZone'),
      // no praying figure here: the guide is already in the room above
      icon: Icons.mosque_rounded,
      color: c,
      progress: fardProgress(data),
      subtitle: '${fardPrayers.where((k) => data.prayerStatus[k]?.fard == true).length} / 5 ${l10n.get('fard')}',
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // the five as the same lanterns as the day's page; the rest folded under them
        const DayLanterns(big: true),
        const SizedBox(height: 10),
        PrayerDetailsFold(color: c),
        if (female) const RestDoor(),
        const SizedBox(height: 18),
        const MakeUpDoor(),
      ]),
    );
  }

  // ---------------------------------------------------------------- Tasks

  Widget _tasks(BuildContext context, WidgetRef ref, DailyEntry data, int i) {
    final l10n = AppLocalizations.of(context);
    final notifier = ref.read(dailyEntryProvider.notifier);
    const c = CategoryColors.tasks;

    final custom = data.roleSpecificTasks.entries.where((e) => isCustomTodoKey(e.key)).toList();
    // What rolled over from yesterday (unfinished there, same text here).
    final role = ref.watch(userRoleProvider);
    final yesterday =
        HistoryRepo.onDay(HistoryRepo.forRole(role), ref.watch(currentDateProvider).subtract(const Duration(days: 1)));
    final mainCarried = yesterday != null &&
        !yesterday.mainTaskCompleted &&
        yesterday.mainTask.trim().isNotEmpty &&
        yesterday.mainTask.trim() == data.mainTask.trim();
    bool todoCarried(String k) => yesterday?.roleSpecificTasks[k] == false;
    void moved(VoidCallback back) {
      if (context.mounted) offerUndo(ScaffoldMessenger.of(context), l10n, '↪ ${l10n.get('movedToTomorrow')}', back);
    }

    final done = (data.mainTaskCompleted ? 1 : 0) + custom.where((e) => e.value).length;
    final total = 1 + custom.length;

    return SectionCard(
      index: i,
      title: l10n.get('taskZone'),
      illustration: Illustration(
          painter: targetPainter, color: c, done: data.mainTaskCompleted, period: const Duration(milliseconds: 2600)),
      color: c,
      progress: done / total,
      paper: PaperKind.dots,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Focus of the day on a sticky note.
          StickyNote(
            angle: 0.012,
            color: const Color(0xFFFFF0A6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (mainCarried)
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 4),
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
                      decoration: BoxDecoration(
                        color: const Color(0x22E5484D),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: InkText('↪ ${l10n.get('fromYesterday')}',
                          style: context.text.labelMedium?.copyWith(color: const Color(0xFFB4383C))),
                    ),
                  ),
                Row(
                  children: [
                    TapScale(
                      onTap: () => notifier.updateMainTaskCompleted(!data.mainTaskCompleted),
                      child: SketchCheckbox(
                        checked: data.mainTaskCompleted,
                        color: c,
                        boxColor: const Color(0xFF5A4D2A),
                        size: 32,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: StatefulTextField(
                        key: ValueKey('mainTask_${data.id}'),
                        initialValue: data.mainTask,
                        style: context.text.titleMedium?.copyWith(color: const Color(0xFF2E2614)),
                        decoration: InputDecoration(
                          label: InkText('★ ${l10n.get('focusOfDay')}'),
                          labelStyle: context.text.titleMedium?.copyWith(color: const Color(0xFF7A6A3A)),
                          enabledBorder: const UnderlineInputBorder(borderSide: BorderSide(color: Color(0x553B3320))),
                        ),
                        onChanged: notifier.updateMainTask,
                      ),
                    ),
                    IconButton(
                      tooltip: l10n.get('suggestedIdeas'),
                      icon: const InkText('💡', style: TextStyle(fontSize: 22)),
                      onPressed: () => _suggestions(context, ref),
                    ),
                  ],
                ),
                if (data.mainTask.trim().isNotEmpty && !data.mainTaskCompleted)
                  Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    // fifty minutes on it, then ten away from the screen
                    TextButton.icon(
                      onPressed: () => FocusScreen.open(context, data.mainTask),
                      icon: const InkText('⏳'),
                      label: Text(l10n.get('focusOpen'), style: context.text.titleSmall?.copyWith(color: const Color(0xFF7A6A3A), fontWeight: FontWeight.w700)),
                    ),
                    TextButton.icon(
                      onPressed: () async => moved(await notifier.moveMainTaskToTomorrow()),
                      icon: const InkText('↪'),
                      label: Text(l10n.get('moveToTomorrow'),
                          style: context.text.titleSmall?.copyWith(color: const Color(0xFF7A6A3A))),
                    ),
                  ]),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Text('${l10n.get('toDoList')}:', style: context.text.titleLarge),
          const SizedBox(height: 4),
          if (custom.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child:
                  Text(l10n.get('noTasksYet'), style: context.text.bodyMedium?.copyWith(color: context.palette.muted)),
            )
          else
            ...custom.map((e) => TodoTile(
                  label: e.key,
                  done: e.value,
                  color: c,
                  carried: todoCarried(e.key),
                  onToggle: () => notifier.updateRoleTask(e.key, !e.value),
                  onDelete: () => _removed(context, l10n, notifier.removeRoleTask(e.key)),
                  onMove: e.value
                      ? null
                      : () async => moved(await notifier.moveTodoToTomorrow(e.key)),
                )),
          const SizedBox(height: 6),
          AddItemField(
            hint: l10n.get('addNew'),
            color: c,
            onSubmitted: (t) => notifier.updateRoleTask(t, false),
          ),
          const SizedBox(height: 12),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: PaperButton(label: '🗺️ ${l10n.get('plTitle')}', color: c, onTap: () => openPlans(context)),
          ),
        ],
      ),
    );
  }

  void _removed(BuildContext context, AppLocalizations l10n, VoidCallback back) =>
      offerUndo(ScaffoldMessenger.of(context), l10n, l10n.get('removedOne'), back);

  void _suggestions(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final notifier = ref.read(dailyEntryProvider.notifier);
    final list = female ? SuggestedTasks.femaleTasks : SuggestedTasks.maleTasks;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.7),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            children: [
              InkText('💡 ${l10n.get('suggestedIdeas')}', style: context.text.headlineSmall),
              const SizedBox(height: 8),
              ...list.map((t) => TapScale(
                    onTap: () {
                      // Men set it as the focus; women add it to the list (original behaviour).
                      female ? notifier.updateRoleTask(t, false) : notifier.updateMainTask(t);
                      Navigator.pop(context);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: context.palette.ruled))),
                      child: Row(
                        children: [
                          Text('•  ', style: TextStyle(color: context.palette.pen, fontSize: 20)),
                          Expanded(child: Text(t, style: context.text.titleMedium)),
                        ],
                      ),
                    ),
                  )),
            ],
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------------------ Household

  Widget _household(BuildContext context, WidgetRef ref, DailyEntry data, int i) {
    final l10n = AppLocalizations.of(context);
    final notifier = ref.read(dailyEntryProvider.notifier);
    const c = CategoryColors.household;
    const emojis = {
      'cleaning': ('🧹', EmojiMotion.wiggle),
      'cooking': ('🍳', EmojiMotion.steam),
      'laundry': ('👗', EmojiMotion.float),
      'childcare': ('👶', EmojiMotion.pulse),
      'groceries': ('🛒', EmojiMotion.bounce),
      'organizing': ('📦', EmojiMotion.wiggle),
    };
    final done = householdKeys.where((k) => data.roleSpecificTasks[k] == true).length;

    return SectionCard(
      index: i,
      title: l10n.get('household'),
      illustration: Illustration(
          painter: homePainter, color: c, done: done == householdKeys.length, period: const Duration(seconds: 2)),
      color: c,
      progress: done / householdKeys.length,
      child: _grid(
        3,
        householdKeys.map((k) {
          final checked = data.roleSpecificTasks[k] ?? false;
          return CheckTile(
            art: AnimatedEmoji(emojis[k]!.$1, motion: emojis[k]!.$2, active: checked),
            label: l10n.get(k),
            color: c,
            checked: checked,
            seed: k.length,
            onTap: () => notifier.updateRoleTask(k, !checked),
          );
        }).toList(),
      ),
    );
  }

  // -------------------------------------------------------------- Parents

  Widget _parents(BuildContext context, WidgetRef ref, DailyEntry data, int i) {
    final l10n = AppLocalizations.of(context);
    final notifier = ref.read(dailyEntryProvider.notifier);
    const c = CategoryColors.family;
    const items = [
      ('callParents', phonePainter),
      ('visitParents', housePainter),
      ('duaaParents', duaaPainter),
      ('helpParents', bagPainter),
      ('remindParents', remindPainter),
    ];
    var done = items.where((t) => data.roleSpecificTasks[t.$1] == true).length;
    if (data.silatRahim) done++;

    return SectionCard(
      index: i,
      title: l10n.get('parentsCorner'),
      illustration: Illustration(
          painter: parentsPainter, color: c, done: done == items.length + 1, period: const Duration(seconds: 3)),
      color: c,
      progress: done / (items.length + 1),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _grid(
            3,
            items.map((t) {
              final checked = data.roleSpecificTasks[t.$1] ?? false;
              return CheckTile(
                art: Illustration(painter: t.$2, color: c, size: 52, done: checked, period: const Duration(seconds: 3)),
                label: l10n.get(t.$1),
                color: c,
                checked: checked,
                seed: t.$1.length,
                onTap: () => notifier.updateRoleTask(t.$1, !checked),
              );
            }).toList(),
          ),
          const SizedBox(height: 12),
          CheckRow(
            emoji: '💞',
            label: l10n.get('silatRahim'),
            color: c,
            checked: data.silatRahim,
            onTap: () => notifier.updateSilatRahim(!data.silatRahim),
          ),
          if (ref.watch(relativesProvider).people.isEmpty)
            StatefulTextField(
              key: ValueKey('familyTies_${data.id}'),
              initialValue: data.familyTiesName,
              decoration: InputDecoration(hint: InkText('✎ ${l10n.get('whoDidYouConnect')}')),
              onChanged: notifier.updateFamilyTiesName,
            ),
          const SizedBox(height: 14),
          const RelativesPanel(),
        ],
      ),
    );
  }

  // ------------------------------------------------------------ Knowledge

  Widget _knowledge(BuildContext context, WidgetRef ref, DailyEntry data, int i) {
    final l10n = AppLocalizations.of(context);
    final notifier = ref.read(dailyEntryProvider.notifier);
    const c = CategoryColors.knowledge;
    final extra = data.roleSpecificTasks.entries.where((e) => e.key.startsWith('knowledge_')).toList();
    final video = data.roleSpecificTasks['usefulVideo'] ?? false;
    final done = (data.knowledgeCompleted ? 1 : 0) + (video ? 1 : 0) + extra.where((e) => e.value).length;
    final total = 2 + extra.length;

    return SectionCard(
      index: i,
      title: l10n.get('knowledgeZone'),
      illustration:
          Illustration(painter: growingBookPainter, color: c, done: done == total, period: const Duration(seconds: 6)),
      color: c,
      progress: done / total,
      paper: PaperKind.ruled,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const LibraryShelf(),
          const SizedBox(height: 14),
          Row(
            children: [
              Illustration(painter: videoPainter, color: c, size: 52, done: video, period: const Duration(seconds: 3)),
              const SizedBox(width: 6),
              Expanded(
                child: CheckRow(
                  label: l10n.get('usefulVideo'),
                  color: c,
                  checked: video,
                  onTap: () => notifier.updateRoleTask('usefulVideo', !video),
                ),
              ),
              // a name and a link, kept on the shelf with the books
              TextButton(onPressed: () => showAddLibrarySheet(context, ref, start: LibType.video), child: Text(l10n.get('addVideo'), style: context.text.titleSmall?.copyWith(color: c))),
            ],
          ),
          if (extra.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text('${l10n.get('moreReadings')}:', style: context.text.titleMedium),
            ...extra.map((e) => TodoTile(
                  label: e.key.replaceFirst('knowledge_', ''),
                  done: e.value,
                  color: c,
                  onToggle: () => notifier.updateRoleTask(e.key, !e.value),
                  onDelete: () => _removed(context, l10n, notifier.removeRoleTask(e.key)),
                )),
          ],
        ],
      ),
    );
  }

  // -------------------------------------------------------------- Fitness

  Widget _fitness(BuildContext context, WidgetRef ref, DailyEntry data, int i) {
    final l10n = AppLocalizations.of(context);
    final notifier = ref.read(dailyEntryProvider.notifier);
    final c = female ? CategoryColors.tasks : CategoryColors.fitness;
    final extra = data.roleSpecificTasks.entries.where((e) => e.key.startsWith('fitness_')).toList();

    return SectionCard(
      index: i,
      title: l10n.get('fitnessZone'),
      illustration: Illustration(
        painter: sportPainter(her: female),
        color: c,
        size: 92,
        done: data.fitnessDuration > 0,
        period: const Duration(seconds: 7),
      ),
      color: c,
      paper: PaperKind.grid,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FitnessPanel(color: c),
          if (extra.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text('${l10n.get('otherActivities')}:', style: context.text.titleMedium),
            ...extra.map((e) => TodoTile(
                  label: e.key.replaceFirst('fitness_', ''),
                  done: e.value,
                  color: c,
                  onToggle: () => notifier.updateRoleTask(e.key, !e.value),
                  onDelete: () => _removed(context, l10n, notifier.removeRoleTask(e.key)),
                )),
          ],
        ],
      ),
    );
  }

  // ---------------------------------------------------------------- Money

  Widget _money(BuildContext context, WidgetRef ref, int i) {
    final l10n = AppLocalizations.of(context);
    final spent = ref.watch(expensesProvider).on(dayKey(ref.watch(currentDateProvider))).isNotEmpty;
    return SectionCard(
      index: i,
      title: l10n.get('moneyZone'),
      illustration: Illustration(painter: walletPainter, color: CategoryColors.money, size: 88, done: spent, period: const Duration(seconds: 4)),
      color: CategoryColors.money,
      progress: spent ? 1 : 0,
      paper: PaperKind.grid,
      child: const ExpensePanel(),
    );
  }

  // ------------------------------------------------------------ Self care

  Widget _selfCare(BuildContext context, WidgetRef ref, DailyEntry data, int i) {
    final l10n = AppLocalizations.of(context);
    final notifier = ref.read(dailyEntryProvider.notifier);
    final c = female ? CategoryColors.hijab : CategoryColors.selfCare;

    return SectionCard(
      index: i,
      title: female ? l10n.get('hijabProgress') : l10n.get('gazeLowering'),
      illustration: Illustration(
        painter: female ? hijabBloomPainter : loweredGazePainter,
        color: c,
        size: 88,
        done: data.selfCareProgress >= 100,
        period: const Duration(seconds: 4),
      ),
      color: c,
      progress: data.selfCareProgress / 100,
      child: Column(
        children: [
          GentleWords(her: female, color: c),
          StarRating(
            value: (data.selfCareProgress / 20).round(),
            color: c,
            onChanged: (n) => notifier.updateSelfCareProgress(n * 20),
          ),
          if (female) const UsInvitation(),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------- Water

  Widget _water(BuildContext context, WidgetRef ref, DailyEntry data, int i) {
    final l10n = AppLocalizations.of(context);
    final notifier = ref.read(dailyEntryProvider.notifier);
    final p = context.palette;
    const c = CategoryColors.water;

    return SectionCard(
      index: i,
      title: l10n.get('waterTracker'),
      illustration: Illustration(
        painter: glassPainter,
        color: c,
        size: 64,
        done: data.waterIntake >= 8,
        period: const Duration(seconds: 2),
      ),
      color: c,
      progress: (data.waterIntake / 8).clamp(0.0, 1.0),
      child: Row(
        children: [
          Polaroid(
            angle: -0.05,
            tape: p.tapes[1],
            caption: '${data.waterIntake}/8',
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
              child: WaterGlass(level: data.waterIntake / 8, width: 58, height: 78),
            ),
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: List.generate(8, (idx) {
                final filled = idx < data.waterIntake;
                return TapScale(
                  onTap: () => notifier.updateWaterIntake(filled ? idx : idx + 1),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SketchCheckbox(
                        checked: filled,
                        color: c,
                        boxColor: p.ink.withValues(alpha: 0.5),
                        size: 32,
                        seed: idx + 20,
                      ),
                      Text('${idx + 1}', style: context.text.labelSmall?.copyWith(color: p.muted, height: 1)),
                    ],
                  ),
                );
              }),
            ),
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------- helpers

  static Widget _grid(int columns, List<Widget> children) {
    return LayoutBuilder(builder: (context, c) {
      const gap = 10.0;
      final w = (c.maxWidth - gap * (columns - 1)) / columns;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: children.map((ch) => SizedBox(width: w, child: ch)).toList(),
      );
    });
  }
}

/// Five stars (like "Hijab progress" in the printed journal); each star = 20%.
class StarRating extends StatelessWidget {
  final int value;
  final Color color;
  final ValueChanged<int> onChanged;
  const StarRating({super.key, required this.value, required this.color, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: List.generate(5, (i) {
        final on = i < value;
        return TapScale(
          onTap: () => onChanged(value == i + 1 ? i : i + 1),
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: on ? 1 : 0),
            duration: Duration(milliseconds: 500 + i * 60),
            curve: Curves.elasticOut,
            builder: (context, v, _) => Transform.rotate(
              angle: (1 - v.clamp(0.0, 1.0)) * (on ? 1.2 : 0),
              child: Transform.scale(
                scale: 0.9 + 0.3 * v.clamp(0.0, 1.3),
                child: Doodle(
                  on ? Icons.star_rounded : Icons.star_outline_rounded,
                  size: 40,
                  color: on ? color : p.ink.withValues(alpha: 0.45),
                ),
              ),
            ),
          ),
        );
      }),
    );
  }
}
