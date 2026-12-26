import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_gen_ar.dart';
import 'app_localizations_gen_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizationsGen
/// returned by `AppLocalizationsGen.of(context)`.
///
/// Applications need to include `AppLocalizationsGen.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations_gen.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizationsGen.localizationsDelegates,
///   supportedLocales: AppLocalizationsGen.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizationsGen.supportedLocales
/// property.
abstract class AppLocalizationsGen {
  AppLocalizationsGen(String locale)
      : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizationsGen of(BuildContext context) {
    return Localizations.of<AppLocalizationsGen>(context, AppLocalizationsGen)!;
  }

  static const LocalizationsDelegate<AppLocalizationsGen> delegate =
      _AppLocalizationsGenDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
    delegate,
    ...GlobalMaterialLocalizations.delegates,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('en')
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'Korrasti'**
  String get appTitle;

  /// No description provided for @appTitleKids.
  ///
  /// In en, this message translates to:
  /// **'My Beautiful Day ⭐'**
  String get appTitleKids;

  /// No description provided for @greeting.
  ///
  /// In en, this message translates to:
  /// **'Assalamu Alaikum'**
  String get greeting;

  /// No description provided for @selectRole.
  ///
  /// In en, this message translates to:
  /// **'Select Role'**
  String get selectRole;

  /// No description provided for @man.
  ///
  /// In en, this message translates to:
  /// **'Man'**
  String get man;

  /// No description provided for @woman.
  ///
  /// In en, this message translates to:
  /// **'Woman'**
  String get woman;

  /// No description provided for @child.
  ///
  /// In en, this message translates to:
  /// **'Child'**
  String get child;

  /// No description provided for @quranZone.
  ///
  /// In en, this message translates to:
  /// **'Quran & Azkar'**
  String get quranZone;

  /// No description provided for @quranWord.
  ///
  /// In en, this message translates to:
  /// **'Daily Quran'**
  String get quranWord;

  /// No description provided for @pagesRead.
  ///
  /// In en, this message translates to:
  /// **'Pages Read'**
  String get pagesRead;

  /// No description provided for @morningAzkar.
  ///
  /// In en, this message translates to:
  /// **'Morning Azkar'**
  String get morningAzkar;

  /// No description provided for @eveningAzkar.
  ///
  /// In en, this message translates to:
  /// **'Evening Azkar'**
  String get eveningAzkar;

  /// No description provided for @prayerZone.
  ///
  /// In en, this message translates to:
  /// **'Prayer Tracker'**
  String get prayerZone;

  /// No description provided for @fajr.
  ///
  /// In en, this message translates to:
  /// **'Fajr'**
  String get fajr;

  /// No description provided for @duha.
  ///
  /// In en, this message translates to:
  /// **'Duha'**
  String get duha;

  /// No description provided for @dhuhr.
  ///
  /// In en, this message translates to:
  /// **'Dhuhr'**
  String get dhuhr;

  /// No description provided for @asr.
  ///
  /// In en, this message translates to:
  /// **'Asr'**
  String get asr;

  /// No description provided for @maghrib.
  ///
  /// In en, this message translates to:
  /// **'Maghrib'**
  String get maghrib;

  /// No description provided for @isha.
  ///
  /// In en, this message translates to:
  /// **'Isha'**
  String get isha;

  /// No description provided for @witr.
  ///
  /// In en, this message translates to:
  /// **'Witr'**
  String get witr;

  /// No description provided for @sunnahBefore.
  ///
  /// In en, this message translates to:
  /// **'Sunnah Before'**
  String get sunnahBefore;

  /// No description provided for @fard.
  ///
  /// In en, this message translates to:
  /// **'Fard'**
  String get fard;

  /// No description provided for @sunnahAfter.
  ///
  /// In en, this message translates to:
  /// **'Sunnah After'**
  String get sunnahAfter;

  /// No description provided for @onTime.
  ///
  /// In en, this message translates to:
  /// **'On Time'**
  String get onTime;

  /// No description provided for @surahName.
  ///
  /// In en, this message translates to:
  /// **'Surah Name'**
  String get surahName;

  /// No description provided for @juz.
  ///
  /// In en, this message translates to:
  /// **'Juz'**
  String get juz;

  /// No description provided for @knowledgeZone.
  ///
  /// In en, this message translates to:
  /// **'Knowledge'**
  String get knowledgeZone;

  /// No description provided for @bookTitle.
  ///
  /// In en, this message translates to:
  /// **'Book / Video Title'**
  String get bookTitle;

  /// No description provided for @completed.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get completed;

  /// No description provided for @fitnessZone.
  ///
  /// In en, this message translates to:
  /// **'Fitness'**
  String get fitnessZone;

  /// No description provided for @minutes.
  ///
  /// In en, this message translates to:
  /// **'minutes'**
  String get minutes;

  /// No description provided for @running.
  ///
  /// In en, this message translates to:
  /// **'Running'**
  String get running;

  /// No description provided for @walking.
  ///
  /// In en, this message translates to:
  /// **'Walking'**
  String get walking;

  /// No description provided for @cycling.
  ///
  /// In en, this message translates to:
  /// **'Cycling'**
  String get cycling;

  /// No description provided for @gym.
  ///
  /// In en, this message translates to:
  /// **'Gym'**
  String get gym;

  /// No description provided for @selfCare.
  ///
  /// In en, this message translates to:
  /// **'Self Care'**
  String get selfCare;

  /// No description provided for @gazeLowering.
  ///
  /// In en, this message translates to:
  /// **'Gaze Lowering'**
  String get gazeLowering;

  /// No description provided for @hijabProgress.
  ///
  /// In en, this message translates to:
  /// **'Hijab Check'**
  String get hijabProgress;

  /// No description provided for @moodToday.
  ///
  /// In en, this message translates to:
  /// **'Mood Today'**
  String get moodToday;

  /// No description provided for @taskZone.
  ///
  /// In en, this message translates to:
  /// **'Daily Task'**
  String get taskZone;

  /// No description provided for @mainTask.
  ///
  /// In en, this message translates to:
  /// **'Main Task'**
  String get mainTask;

  /// No description provided for @silatRahim.
  ///
  /// In en, this message translates to:
  /// **'Silat Al-Rahim'**
  String get silatRahim;

  /// No description provided for @parentsCorner.
  ///
  /// In en, this message translates to:
  /// **'Parents Corner'**
  String get parentsCorner;

  /// No description provided for @callParents.
  ///
  /// In en, this message translates to:
  /// **'Call'**
  String get callParents;

  /// No description provided for @visitParents.
  ///
  /// In en, this message translates to:
  /// **'Visit'**
  String get visitParents;

  /// No description provided for @duaaParents.
  ///
  /// In en, this message translates to:
  /// **'Duaa'**
  String get duaaParents;

  /// No description provided for @helpParents.
  ///
  /// In en, this message translates to:
  /// **'Help'**
  String get helpParents;

  /// No description provided for @remindParents.
  ///
  /// In en, this message translates to:
  /// **'Remind Parents'**
  String get remindParents;

  /// No description provided for @whoDidYouConnect.
  ///
  /// In en, this message translates to:
  /// **'Who did you connect with?'**
  String get whoDidYouConnect;

  /// No description provided for @homeTasks.
  ///
  /// In en, this message translates to:
  /// **'Home Tasks'**
  String get homeTasks;

  /// No description provided for @cleaning.
  ///
  /// In en, this message translates to:
  /// **'Cleaning'**
  String get cleaning;

  /// No description provided for @cooking.
  ///
  /// In en, this message translates to:
  /// **'Cooking'**
  String get cooking;

  /// No description provided for @laundry.
  ///
  /// In en, this message translates to:
  /// **'Laundry'**
  String get laundry;

  /// No description provided for @childcare.
  ///
  /// In en, this message translates to:
  /// **'Childcare'**
  String get childcare;

  /// No description provided for @groceries.
  ///
  /// In en, this message translates to:
  /// **'Groceries'**
  String get groceries;

  /// No description provided for @organizing.
  ///
  /// In en, this message translates to:
  /// **'Organizing'**
  String get organizing;

  /// No description provided for @childTasks.
  ///
  /// In en, this message translates to:
  /// **'My Activities'**
  String get childTasks;

  /// No description provided for @nap.
  ///
  /// In en, this message translates to:
  /// **'Nap Time'**
  String get nap;

  /// No description provided for @food.
  ///
  /// In en, this message translates to:
  /// **'Ate Well'**
  String get food;

  /// No description provided for @play.
  ///
  /// In en, this message translates to:
  /// **'Playtime'**
  String get play;

  /// No description provided for @homework.
  ///
  /// In en, this message translates to:
  /// **'Homework'**
  String get homework;

  /// No description provided for @reading.
  ///
  /// In en, this message translates to:
  /// **'Reading'**
  String get reading;

  /// No description provided for @helping.
  ///
  /// In en, this message translates to:
  /// **'Helping'**
  String get helping;

  /// No description provided for @waterTracker.
  ///
  /// In en, this message translates to:
  /// **'Water Intake'**
  String get waterTracker;

  /// No description provided for @cups.
  ///
  /// In en, this message translates to:
  /// **'cups'**
  String get cups;

  /// No description provided for @treasureChest.
  ///
  /// In en, this message translates to:
  /// **'Treasure Chest'**
  String get treasureChest;

  /// No description provided for @stars.
  ///
  /// In en, this message translates to:
  /// **'Stars'**
  String get stars;

  /// No description provided for @goodDeeds.
  ///
  /// In en, this message translates to:
  /// **'Good Deeds'**
  String get goodDeeds;

  /// No description provided for @greetingMorning.
  ///
  /// In en, this message translates to:
  /// **'Good morning'**
  String get greetingMorning;

  /// No description provided for @greetingAfternoon.
  ///
  /// In en, this message translates to:
  /// **'Good afternoon'**
  String get greetingAfternoon;

  /// No description provided for @greetingEvening.
  ///
  /// In en, this message translates to:
  /// **'Good evening'**
  String get greetingEvening;

  /// No description provided for @salam.
  ///
  /// In en, this message translates to:
  /// **'Assalamu Alaikum'**
  String get salam;

  /// No description provided for @today.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get today;

  /// No description provided for @blessedDay.
  ///
  /// In en, this message translates to:
  /// **'a blessed day'**
  String get blessedDay;

  /// No description provided for @dayPercentComplete.
  ///
  /// In en, this message translates to:
  /// **'{pct}% complete'**
  String dayPercentComplete(Object pct);

  /// No description provided for @dayNotYetAvailable.
  ///
  /// In en, this message translates to:
  /// **'not yet available'**
  String get dayNotYetAvailable;

  /// No description provided for @insights.
  ///
  /// In en, this message translates to:
  /// **'Insights'**
  String get insights;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @nextPrayer.
  ///
  /// In en, this message translates to:
  /// **'Next prayer'**
  String get nextPrayer;

  /// No description provided for @prayedIt.
  ///
  /// In en, this message translates to:
  /// **'I prayed'**
  String get prayedIt;

  /// No description provided for @allPrayersDone.
  ///
  /// In en, this message translates to:
  /// **'All five prayers done'**
  String get allPrayersDone;

  /// No description provided for @allPrayersDoneSub.
  ///
  /// In en, this message translates to:
  /// **'May Allah accept from you 🤍'**
  String get allPrayersDoneSub;

  /// No description provided for @prayersLeft.
  ///
  /// In en, this message translates to:
  /// **'prayers left today'**
  String get prayersLeft;

  /// No description provided for @rakaat.
  ///
  /// In en, this message translates to:
  /// **'rak\'ah'**
  String get rakaat;

  /// No description provided for @pages.
  ///
  /// In en, this message translates to:
  /// **'pages'**
  String get pages;

  /// No description provided for @level.
  ///
  /// In en, this message translates to:
  /// **'Level'**
  String get level;

  /// No description provided for @xpToNext.
  ///
  /// In en, this message translates to:
  /// **'XP to next level'**
  String get xpToNext;

  /// No description provided for @dayStreak.
  ///
  /// In en, this message translates to:
  /// **'day streak'**
  String get dayStreak;

  /// No description provided for @streakGraceNote.
  ///
  /// In en, this message translates to:
  /// **'One day missed — the streak is still in your hands'**
  String get streakGraceNote;

  /// No description provided for @streakResumeHint.
  ///
  /// In en, this message translates to:
  /// **'Continue from where you left off'**
  String get streakResumeHint;

  /// No description provided for @streak66Note.
  ///
  /// In en, this message translates to:
  /// **'Habits settle in ~66 days — one miss never erases the path'**
  String get streak66Note;

  /// No description provided for @termHasanat.
  ///
  /// In en, this message translates to:
  /// **'Hasanat'**
  String get termHasanat;

  /// No description provided for @termAjr.
  ///
  /// In en, this message translates to:
  /// **'Ajr'**
  String get termAjr;

  /// No description provided for @termThawab.
  ///
  /// In en, this message translates to:
  /// **'Thawab'**
  String get termThawab;

  /// No description provided for @termAmal.
  ///
  /// In en, this message translates to:
  /// **'Deeds'**
  String get termAmal;

  /// No description provided for @termPoints.
  ///
  /// In en, this message translates to:
  /// **'Points'**
  String get termPoints;

  /// No description provided for @termSunbulah.
  ///
  /// In en, this message translates to:
  /// **'Ear of corn'**
  String get termSunbulah;

  /// No description provided for @termFasilah.
  ///
  /// In en, this message translates to:
  /// **'A sapling'**
  String get termFasilah;

  /// No description provided for @termGhars.
  ///
  /// In en, this message translates to:
  /// **'Planting'**
  String get termGhars;

  /// No description provided for @termZad.
  ///
  /// In en, this message translates to:
  /// **'Provision for the journey'**
  String get termZad;

  /// No description provided for @termAthar.
  ///
  /// In en, this message translates to:
  /// **'A trace left'**
  String get termAthar;

  /// No description provided for @termRewardWarn.
  ///
  /// In en, this message translates to:
  /// **'names a reward that is with Allah alone — the app cannot count it'**
  String get termRewardWarn;

  /// No description provided for @termNimah.
  ///
  /// In en, this message translates to:
  /// **'Ni‘mah'**
  String get termNimah;

  /// No description provided for @termBarakah.
  ///
  /// In en, this message translates to:
  /// **'Barakah'**
  String get termBarakah;

  /// No description provided for @seasonAuto.
  ///
  /// In en, this message translates to:
  /// **'Seasonal look: automatic'**
  String get seasonAuto;

  /// No description provided for @seasonPinned.
  ///
  /// In en, this message translates to:
  /// **'Seasonal look: always on'**
  String get seasonPinned;

  /// No description provided for @seasonOff.
  ///
  /// In en, this message translates to:
  /// **'Seasonal look: off'**
  String get seasonOff;

  /// No description provided for @seasonRamadan.
  ///
  /// In en, this message translates to:
  /// **'Ramadan'**
  String get seasonRamadan;

  /// No description provided for @seasonLastTen.
  ///
  /// In en, this message translates to:
  /// **'Last ten nights'**
  String get seasonLastTen;

  /// No description provided for @seasonEidFitr.
  ///
  /// In en, this message translates to:
  /// **'Eid al-Fitr'**
  String get seasonEidFitr;

  /// No description provided for @seasonDhulHijjah.
  ///
  /// In en, this message translates to:
  /// **'First ten of Dhul-Hijjah'**
  String get seasonDhulHijjah;

  /// No description provided for @seasonEidAdha.
  ///
  /// In en, this message translates to:
  /// **'Eid al-Adha'**
  String get seasonEidAdha;

  /// No description provided for @seasonArafah.
  ///
  /// In en, this message translates to:
  /// **'Day of Arafah'**
  String get seasonArafah;

  /// No description provided for @seasonMuharram.
  ///
  /// In en, this message translates to:
  /// **'Muharram'**
  String get seasonMuharram;

  /// No description provided for @seasonIsraMiraj.
  ///
  /// In en, this message translates to:
  /// **'Isra’ wal-Mi‘raj'**
  String get seasonIsraMiraj;

  /// No description provided for @gardenTitle.
  ///
  /// In en, this message translates to:
  /// **'Work garden · last 28 days'**
  String get gardenTitle;

  /// No description provided for @gardenHint.
  ///
  /// In en, this message translates to:
  /// **'Empty soil is not a failed day — like the ear of wheat, it stands again.'**
  String get gardenHint;

  /// No description provided for @woopTitle.
  ///
  /// In en, this message translates to:
  /// **'My if-then plan'**
  String get woopTitle;

  /// No description provided for @woopSub.
  ///
  /// In en, this message translates to:
  /// **'Write one sentence: If…, then I will… — small and real.'**
  String get woopSub;

  /// No description provided for @woopSaved.
  ///
  /// In en, this message translates to:
  /// **'Plan saved'**
  String get woopSaved;

  /// No description provided for @textSizeTitle.
  ///
  /// In en, this message translates to:
  /// **'Text size'**
  String get textSizeTitle;

  /// No description provided for @textSizeSub.
  ///
  /// In en, this message translates to:
  /// **'Bigger words if reading is hard'**
  String get textSizeSub;

  /// No description provided for @textSizeNormal.
  ///
  /// In en, this message translates to:
  /// **'Normal'**
  String get textSizeNormal;

  /// No description provided for @textSizeLarger.
  ///
  /// In en, this message translates to:
  /// **'Larger'**
  String get textSizeLarger;

  /// No description provided for @textSizeLargest.
  ///
  /// In en, this message translates to:
  /// **'Largest'**
  String get textSizeLargest;

  /// No description provided for @textSizeHuge.
  ///
  /// In en, this message translates to:
  /// **'Huge'**
  String get textSizeHuge;

  /// No description provided for @textSizeNote.
  ///
  /// In en, this message translates to:
  /// **'Also follows your phone’s own font size setting.'**
  String get textSizeNote;

  /// No description provided for @woopEmpty.
  ///
  /// In en, this message translates to:
  /// **'Write the wish and the then-action first'**
  String get woopEmpty;

  /// No description provided for @urgeTitle.
  ///
  /// In en, this message translates to:
  /// **'Ride the urge'**
  String get urgeTitle;

  /// No description provided for @urgeBody.
  ///
  /// In en, this message translates to:
  /// **'Ninety seconds. Breathe — the wave passes.'**
  String get urgeBody;

  /// No description provided for @urgeStart.
  ///
  /// In en, this message translates to:
  /// **'Start 90s'**
  String get urgeStart;

  /// No description provided for @rukhsahTitle.
  ///
  /// In en, this message translates to:
  /// **'Rest days (rukhsah)'**
  String get rukhsahTitle;

  /// No description provided for @rukhsahSub.
  ///
  /// In en, this message translates to:
  /// **'Private pause for illness or menstruation — worship reframes, streak stays safe'**
  String get rukhsahSub;

  /// No description provided for @rukhsahOn.
  ///
  /// In en, this message translates to:
  /// **'Rukhsah on'**
  String get rukhsahOn;

  /// No description provided for @rukhsahOff.
  ///
  /// In en, this message translates to:
  /// **'Rukhsah off'**
  String get rukhsahOff;

  /// No description provided for @rukhsahNote.
  ///
  /// In en, this message translates to:
  /// **'Stored only on this phone. Your reward is with Allah — the garden just rests.'**
  String get rukhsahNote;

  /// No description provided for @weeklyProgress.
  ///
  /// In en, this message translates to:
  /// **'This week'**
  String get weeklyProgress;

  /// No description provided for @history.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get history;

  /// No description provided for @noDataTitle.
  ///
  /// In en, this message translates to:
  /// **'Your journey starts today'**
  String get noDataTitle;

  /// No description provided for @noDataSub.
  ///
  /// In en, this message translates to:
  /// **'Log a prayer or a page of Quran and your progress will appear here.'**
  String get noDataSub;

  /// No description provided for @avgScore.
  ///
  /// In en, this message translates to:
  /// **'Weekly average'**
  String get avgScore;

  /// No description provided for @bestStreak.
  ///
  /// In en, this message translates to:
  /// **'Best streak'**
  String get bestStreak;

  /// No description provided for @totalPages.
  ///
  /// In en, this message translates to:
  /// **'Quran pages'**
  String get totalPages;

  /// No description provided for @fardThisWeek.
  ///
  /// In en, this message translates to:
  /// **'Fard prayers'**
  String get fardThisWeek;

  /// No description provided for @prayerConsistency.
  ///
  /// In en, this message translates to:
  /// **'Prayer consistency'**
  String get prayerConsistency;

  /// No description provided for @last5Weeks.
  ///
  /// In en, this message translates to:
  /// **'Last 5 weeks'**
  String get last5Weeks;

  /// No description provided for @less.
  ///
  /// In en, this message translates to:
  /// **'Less'**
  String get less;

  /// No description provided for @more.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get more;

  /// No description provided for @increase.
  ///
  /// In en, this message translates to:
  /// **'Increase'**
  String get increase;

  /// No description provided for @decrease.
  ///
  /// In en, this message translates to:
  /// **'Decrease'**
  String get decrease;

  /// No description provided for @taskRemoved.
  ///
  /// In en, this message translates to:
  /// **'Removed'**
  String get taskRemoved;

  /// No description provided for @itemRemoved.
  ///
  /// In en, this message translates to:
  /// **'Removed'**
  String get itemRemoved;

  /// No description provided for @appearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get appearance;

  /// No description provided for @light.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get light;

  /// No description provided for @dark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get dark;

  /// No description provided for @system.
  ///
  /// In en, this message translates to:
  /// **'Auto'**
  String get system;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @profileType.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get profileType;

  /// No description provided for @account.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get account;

  /// No description provided for @signOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get signOut;

  /// No description provided for @deleteAccount.
  ///
  /// In en, this message translates to:
  /// **'Delete my account'**
  String get deleteAccount;

  /// No description provided for @deleteAccountWarning.
  ///
  /// In en, this message translates to:
  /// **'This deletes your account and everything saved in it: your days, spending, plans, points and family membership, online and on this phone. If you use the offline app with the same account, its online copy goes too. It cannot be undone.'**
  String get deleteAccountWarning;

  /// No description provided for @deleteAccountConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete for good'**
  String get deleteAccountConfirm;

  /// No description provided for @deleteAccountDone.
  ///
  /// In en, this message translates to:
  /// **'Your account and its data were deleted.'**
  String get deleteAccountDone;

  /// No description provided for @deleteAccountFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t delete the account. Check your connection and try again.'**
  String get deleteAccountFailed;

  /// No description provided for @deleteAccountNotYet.
  ///
  /// In en, this message translates to:
  /// **'Deleting the account isn\'t available yet. Nothing was deleted.'**
  String get deleteAccountNotYet;

  /// No description provided for @signedInAs.
  ///
  /// In en, this message translates to:
  /// **'Signed in as'**
  String get signedInAs;

  /// No description provided for @guest.
  ///
  /// In en, this message translates to:
  /// **'Guest'**
  String get guest;

  /// No description provided for @guestStart.
  ///
  /// In en, this message translates to:
  /// **'Start without an account'**
  String get guestStart;

  /// No description provided for @guestStartWhy.
  ///
  /// In en, this message translates to:
  /// **'Everything you write stays on this phone. No email, no password, nothing sent anywhere.'**
  String get guestStartWhy;

  /// No description provided for @guestStartNote.
  ///
  /// In en, this message translates to:
  /// **'You can make an account later from Settings, if you want a copy kept safe.'**
  String get guestStartNote;

  /// No description provided for @guestYouAre.
  ///
  /// In en, this message translates to:
  /// **'You are using the app without an account. Everything is saved on this phone.'**
  String get guestYouAre;

  /// No description provided for @guestMakeAccount.
  ///
  /// In en, this message translates to:
  /// **'Make an account to keep a copy'**
  String get guestMakeAccount;

  /// No description provided for @guestSignIn.
  ///
  /// In en, this message translates to:
  /// **'I already have an account'**
  String get guestSignIn;

  /// No description provided for @firstRunWelcome.
  ///
  /// In en, this message translates to:
  /// **'Hello — let us set up your page'**
  String get firstRunWelcome;

  /// No description provided for @addNew.
  ///
  /// In en, this message translates to:
  /// **'Add new…'**
  String get addNew;

  /// No description provided for @suggestedIdeas.
  ///
  /// In en, this message translates to:
  /// **'Suggested ideas'**
  String get suggestedIdeas;

  /// No description provided for @noTasksYet.
  ///
  /// In en, this message translates to:
  /// **'Nothing here yet — add your first to-do.'**
  String get noTasksYet;

  /// No description provided for @moreReadings.
  ///
  /// In en, this message translates to:
  /// **'More readings'**
  String get moreReadings;

  /// No description provided for @otherActivities.
  ///
  /// In en, this message translates to:
  /// **'Other activities'**
  String get otherActivities;

  /// No description provided for @glasses.
  ///
  /// In en, this message translates to:
  /// **'glasses'**
  String get glasses;

  /// No description provided for @selectJuz.
  ///
  /// In en, this message translates to:
  /// **'Choose Juz'**
  String get selectJuz;

  /// No description provided for @selectSurah.
  ///
  /// In en, this message translates to:
  /// **'Choose Surah'**
  String get selectSurah;

  /// No description provided for @chooseJuzFirst.
  ///
  /// In en, this message translates to:
  /// **'Choose a Juz first'**
  String get chooseJuzFirst;

  /// No description provided for @focusOfDay.
  ///
  /// In en, this message translates to:
  /// **'Focus of the day'**
  String get focusOfDay;

  /// No description provided for @toDoList.
  ///
  /// In en, this message translates to:
  /// **'To-do list'**
  String get toDoList;

  /// No description provided for @notCompleted.
  ///
  /// In en, this message translates to:
  /// **'Not completed'**
  String get notCompleted;

  /// No description provided for @household.
  ///
  /// In en, this message translates to:
  /// **'Household'**
  String get household;

  /// No description provided for @growth.
  ///
  /// In en, this message translates to:
  /// **'Growth'**
  String get growth;

  /// No description provided for @family.
  ///
  /// In en, this message translates to:
  /// **'Family'**
  String get family;

  /// No description provided for @worship.
  ///
  /// In en, this message translates to:
  /// **'Worship'**
  String get worship;

  /// No description provided for @dailyLife.
  ///
  /// In en, this message translates to:
  /// **'Daily life'**
  String get dailyLife;

  /// No description provided for @encourage0.
  ///
  /// In en, this message translates to:
  /// **'A new day, a fresh start. Bismillah.'**
  String get encourage0;

  /// No description provided for @encourage1.
  ///
  /// In en, this message translates to:
  /// **'Good start — keep the momentum going.'**
  String get encourage1;

  /// No description provided for @encourage2.
  ///
  /// In en, this message translates to:
  /// **'More than halfway there, mashaAllah!'**
  String get encourage2;

  /// No description provided for @encourage3.
  ///
  /// In en, this message translates to:
  /// **'Almost done — finish strong.'**
  String get encourage3;

  /// No description provided for @encourage4.
  ///
  /// In en, this message translates to:
  /// **'Day complete. Alhamdulillah!'**
  String get encourage4;

  /// No description provided for @quran.
  ///
  /// In en, this message translates to:
  /// **'Quran'**
  String get quran;

  /// No description provided for @prayers.
  ///
  /// In en, this message translates to:
  /// **'Prayers'**
  String get prayers;

  /// No description provided for @fitness.
  ///
  /// In en, this message translates to:
  /// **'Fitness'**
  String get fitness;

  /// No description provided for @water.
  ///
  /// In en, this message translates to:
  /// **'Water'**
  String get water;

  /// No description provided for @earnedStars.
  ///
  /// In en, this message translates to:
  /// **'stars earned'**
  String get earnedStars;

  /// No description provided for @mood.
  ///
  /// In en, this message translates to:
  /// **'Mood'**
  String get mood;

  /// No description provided for @readPages.
  ///
  /// In en, this message translates to:
  /// **'Read {n} pages'**
  String readPages(Object n);

  /// No description provided for @notRead.
  ///
  /// In en, this message translates to:
  /// **'Not read'**
  String get notRead;

  /// No description provided for @noTask.
  ///
  /// In en, this message translates to:
  /// **'No task recorded'**
  String get noTask;

  /// No description provided for @arabic.
  ///
  /// In en, this message translates to:
  /// **'العربية'**
  String get arabic;

  /// No description provided for @english.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get english;

  /// No description provided for @welcomeBack.
  ///
  /// In en, this message translates to:
  /// **'Welcome back'**
  String get welcomeBack;

  /// No description provided for @signInSub.
  ///
  /// In en, this message translates to:
  /// **'Sign in to keep your progress safe across devices'**
  String get signInSub;

  /// No description provided for @email.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get email;

  /// No description provided for @password.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get password;

  /// No description provided for @showPassword.
  ///
  /// In en, this message translates to:
  /// **'Show password'**
  String get showPassword;

  /// No description provided for @hidePassword.
  ///
  /// In en, this message translates to:
  /// **'Hide password'**
  String get hidePassword;

  /// No description provided for @hijriLess.
  ///
  /// In en, this message translates to:
  /// **'One day earlier'**
  String get hijriLess;

  /// No description provided for @hijriMore.
  ///
  /// In en, this message translates to:
  /// **'One day later'**
  String get hijriMore;

  /// No description provided for @signIn.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get signIn;

  /// No description provided for @noAccount.
  ///
  /// In en, this message translates to:
  /// **'Don\'t have an account?'**
  String get noAccount;

  /// No description provided for @signUp.
  ///
  /// In en, this message translates to:
  /// **'Sign up'**
  String get signUp;

  /// No description provided for @createAccount.
  ///
  /// In en, this message translates to:
  /// **'Create account'**
  String get createAccount;

  /// No description provided for @signUpSub.
  ///
  /// In en, this message translates to:
  /// **'Start building beautiful daily habits'**
  String get signUpSub;

  /// No description provided for @confirmPassword.
  ///
  /// In en, this message translates to:
  /// **'Confirm password'**
  String get confirmPassword;

  /// No description provided for @haveAccount.
  ///
  /// In en, this message translates to:
  /// **'Already have an account?'**
  String get haveAccount;

  /// No description provided for @enterEmail.
  ///
  /// In en, this message translates to:
  /// **'Please enter your email'**
  String get enterEmail;

  /// No description provided for @enterPassword.
  ///
  /// In en, this message translates to:
  /// **'Please enter your password'**
  String get enterPassword;

  /// No description provided for @passwordShort.
  ///
  /// In en, this message translates to:
  /// **'At least 6 characters'**
  String get passwordShort;

  /// No description provided for @passwordsDontMatch.
  ///
  /// In en, this message translates to:
  /// **'Passwords do not match'**
  String get passwordsDontMatch;

  /// No description provided for @accountCreated.
  ///
  /// In en, this message translates to:
  /// **'Account created! Check your email to verify it.'**
  String get accountCreated;

  /// No description provided for @unexpectedError.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Please try again.'**
  String get unexpectedError;

  /// No description provided for @invalidEmail.
  ///
  /// In en, this message translates to:
  /// **'That email looks incomplete — check it and try again'**
  String get invalidEmail;

  /// No description provided for @forgotPassword.
  ///
  /// In en, this message translates to:
  /// **'Forgot your password?'**
  String get forgotPassword;

  /// No description provided for @forgotPasswordBody.
  ///
  /// In en, this message translates to:
  /// **'Write your email and we will send you a link to set a new password.'**
  String get forgotPasswordBody;

  /// No description provided for @sendResetLink.
  ///
  /// In en, this message translates to:
  /// **'Send reset link'**
  String get sendResetLink;

  /// No description provided for @resetLinkSent.
  ///
  /// In en, this message translates to:
  /// **'If this email has an account, a reset link is on its way. Check your inbox.'**
  String get resetLinkSent;

  /// No description provided for @authInvalidCredentials.
  ///
  /// In en, this message translates to:
  /// **'That email and password do not match. Check them, or reset your password below.'**
  String get authInvalidCredentials;

  /// No description provided for @authAlreadyRegistered.
  ///
  /// In en, this message translates to:
  /// **'This email already has an account. Try signing in instead.'**
  String get authAlreadyRegistered;

  /// No description provided for @authEmailNotConfirmed.
  ///
  /// In en, this message translates to:
  /// **'Your email is not confirmed yet. Open the confirmation link we sent you, then sign in.'**
  String get authEmailNotConfirmed;

  /// No description provided for @authWeakPassword.
  ///
  /// In en, this message translates to:
  /// **'That password is too weak — at least 6 characters.'**
  String get authWeakPassword;

  /// No description provided for @authRateLimited.
  ///
  /// In en, this message translates to:
  /// **'Too many tries just now. Wait a minute and try again.'**
  String get authRateLimited;

  /// No description provided for @authNetwork.
  ///
  /// In en, this message translates to:
  /// **'No connection right now. Check your internet and try again.'**
  String get authNetwork;

  /// No description provided for @ok.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get ok;

  /// No description provided for @tapToLog.
  ///
  /// In en, this message translates to:
  /// **'Tap to log'**
  String get tapToLog;

  /// No description provided for @done.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get done;

  /// No description provided for @sunnah.
  ///
  /// In en, this message translates to:
  /// **'Sunnah'**
  String get sunnah;

  /// No description provided for @usefulVideo.
  ///
  /// In en, this message translates to:
  /// **'A useful video'**
  String get usefulVideo;

  /// No description provided for @minutesShort.
  ///
  /// In en, this message translates to:
  /// **'{m} min'**
  String minutesShort(Object m);

  /// No description provided for @hoursMinutesShort.
  ///
  /// In en, this message translates to:
  /// **'{h}h {m}m'**
  String hoursMinutesShort(Object h, Object m);

  /// No description provided for @timeNow.
  ///
  /// In en, this message translates to:
  /// **'It\'s time for'**
  String get timeNow;

  /// No description provided for @timeLeft.
  ///
  /// In en, this message translates to:
  /// **'Time left:'**
  String get timeLeft;

  /// No description provided for @startsIn.
  ///
  /// In en, this message translates to:
  /// **'in'**
  String get startsIn;

  /// No description provided for @now.
  ///
  /// In en, this message translates to:
  /// **'now'**
  String get now;

  /// No description provided for @missedQ.
  ///
  /// In en, this message translates to:
  /// **'not logged'**
  String get missedQ;

  /// No description provided for @notLoggedYet.
  ///
  /// In en, this message translates to:
  /// **'Not logged yet:'**
  String get notLoggedYet;

  /// No description provided for @logPending.
  ///
  /// In en, this message translates to:
  /// **'Log them'**
  String get logPending;

  /// No description provided for @loggedN.
  ///
  /// In en, this message translates to:
  /// **'Logged {n} prayers'**
  String loggedN(Object n);

  /// No description provided for @undo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get undo;

  /// No description provided for @myHabits.
  ///
  /// In en, this message translates to:
  /// **'My habits'**
  String get myHabits;

  /// No description provided for @myHabitsSub.
  ///
  /// In en, this message translates to:
  /// **'Show only what you want to track. Start small — you can add more anytime.'**
  String get myHabitsSub;

  /// No description provided for @myCity.
  ///
  /// In en, this message translates to:
  /// **'My city'**
  String get myCity;

  /// No description provided for @myCitySub.
  ///
  /// In en, this message translates to:
  /// **'For accurate prayer times (calculated on your phone)'**
  String get myCitySub;

  /// No description provided for @welcomeTitle.
  ///
  /// In en, this message translates to:
  /// **'Your daily journal'**
  String get welcomeTitle;

  /// No description provided for @welcomeSub.
  ///
  /// In en, this message translates to:
  /// **'A calm place to keep track of your prayers, Quran and good habits — one small step a day.'**
  String get welcomeSub;

  /// No description provided for @whoAreYou.
  ///
  /// In en, this message translates to:
  /// **'Who is this journal for?'**
  String get whoAreYou;

  /// No description provided for @next.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get next;

  /// No description provided for @back.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get back;

  /// No description provided for @start.
  ///
  /// In en, this message translates to:
  /// **'Let\'s start'**
  String get start;

  /// No description provided for @habit_prayer.
  ///
  /// In en, this message translates to:
  /// **'Prayer'**
  String get habit_prayer;

  /// No description provided for @habit_quran.
  ///
  /// In en, this message translates to:
  /// **'Quran & Azkar'**
  String get habit_quran;

  /// No description provided for @habit_tasks.
  ///
  /// In en, this message translates to:
  /// **'Task of the day'**
  String get habit_tasks;

  /// No description provided for @habit_household.
  ///
  /// In en, this message translates to:
  /// **'Household'**
  String get habit_household;

  /// No description provided for @habit_parents.
  ///
  /// In en, this message translates to:
  /// **'Parents & family'**
  String get habit_parents;

  /// No description provided for @habit_knowledge.
  ///
  /// In en, this message translates to:
  /// **'Knowledge'**
  String get habit_knowledge;

  /// No description provided for @habit_fitness.
  ///
  /// In en, this message translates to:
  /// **'Fitness'**
  String get habit_fitness;

  /// No description provided for @habit_selfCare.
  ///
  /// In en, this message translates to:
  /// **'Self-discipline'**
  String get habit_selfCare;

  /// No description provided for @habit_water.
  ///
  /// In en, this message translates to:
  /// **'Water'**
  String get habit_water;

  /// No description provided for @habit_money.
  ///
  /// In en, this message translates to:
  /// **'Spending'**
  String get habit_money;

  /// No description provided for @habit_care.
  ///
  /// In en, this message translates to:
  /// **'Self-care & pampering'**
  String get habit_care;

  /// No description provided for @careTitle.
  ///
  /// In en, this message translates to:
  /// **'Pamper & balance'**
  String get careTitle;

  /// No description provided for @careSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Your right, not a luxury'**
  String get careSubtitle;

  /// No description provided for @careSummaryDefault.
  ///
  /// In en, this message translates to:
  /// **'A few minutes for yourself today?'**
  String get careSummaryDefault;

  /// No description provided for @careDailyTitle.
  ///
  /// In en, this message translates to:
  /// **'Simple care today'**
  String get careDailyTitle;

  /// No description provided for @careBodyRight.
  ///
  /// In en, this message translates to:
  /// **'“Your body has a right over you” (Bukhari) — looking after it is worship.'**
  String get careBodyRight;

  /// No description provided for @careSkinAm.
  ///
  /// In en, this message translates to:
  /// **'Morning skin'**
  String get careSkinAm;

  /// No description provided for @careSkinPm.
  ///
  /// In en, this message translates to:
  /// **'Night skin'**
  String get careSkinPm;

  /// No description provided for @carePamper.
  ///
  /// In en, this message translates to:
  /// **'I pampered myself'**
  String get carePamper;

  /// No description provided for @careRest.
  ///
  /// In en, this message translates to:
  /// **'Rest / early sleep'**
  String get careRest;

  /// No description provided for @careSkipOk.
  ///
  /// In en, this message translates to:
  /// **'Skip any of them — no streak is broken, nothing is lost.'**
  String get careSkipOk;

  /// No description provided for @careRhythmTitle.
  ///
  /// In en, this message translates to:
  /// **'Pamper dates (not daily)'**
  String get careRhythmTitle;

  /// No description provided for @careRhythmSub.
  ///
  /// In en, this message translates to:
  /// **'Salon and home care has its own rhythm. Tap when you did it.'**
  String get careRhythmSub;

  /// No description provided for @careManicure.
  ///
  /// In en, this message translates to:
  /// **'Manicure (hands)'**
  String get careManicure;

  /// No description provided for @carePedicure.
  ///
  /// In en, this message translates to:
  /// **'Pedicure (feet)'**
  String get carePedicure;

  /// No description provided for @careHairMask.
  ///
  /// In en, this message translates to:
  /// **'Hair mask'**
  String get careHairMask;

  /// No description provided for @careFaceMask.
  ///
  /// In en, this message translates to:
  /// **'Face mask'**
  String get careFaceMask;

  /// No description provided for @careDidIt.
  ///
  /// In en, this message translates to:
  /// **'Did it'**
  String get careDidIt;

  /// No description provided for @careLoggedToday.
  ///
  /// In en, this message translates to:
  /// **'logged for today 🤍'**
  String get careLoggedToday;

  /// No description provided for @careNotMedical.
  ///
  /// In en, this message translates to:
  /// **'Gentle reminders only — not medical advice. Ask a doctor about your feet if you have diabetes or poor circulation.'**
  String get careNotMedical;

  /// No description provided for @balTitle.
  ///
  /// In en, this message translates to:
  /// **'Balance'**
  String get balTitle;

  /// No description provided for @balSub.
  ///
  /// In en, this message translates to:
  /// **'Home, husband, children, work — and you. Small moments count more than a perfect day.'**
  String get balSub;

  /// No description provided for @balMarried.
  ///
  /// In en, this message translates to:
  /// **'Married'**
  String get balMarried;

  /// No description provided for @balHasKids.
  ///
  /// In en, this message translates to:
  /// **'I have children'**
  String get balHasKids;

  /// No description provided for @balHasWork.
  ///
  /// In en, this message translates to:
  /// **'I work'**
  String get balHasWork;

  /// No description provided for @balEngaged.
  ///
  /// In en, this message translates to:
  /// **'I\'m engaged'**
  String get balEngaged;

  /// No description provided for @cycleTitle.
  ///
  /// In en, this message translates to:
  /// **'Your days & your rest'**
  String get cycleTitle;

  /// No description provided for @cycleSubtitle.
  ///
  /// In en, this message translates to:
  /// **'A kind word every day — and all of it stays yours'**
  String get cycleSubtitle;

  /// No description provided for @cycleTodayTitle.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get cycleTodayTitle;

  /// No description provided for @cycleMarkOn.
  ///
  /// In en, this message translates to:
  /// **'Today is one of my days'**
  String get cycleMarkOn;

  /// No description provided for @cycleMarkedToday.
  ///
  /// In en, this message translates to:
  /// **'Today is logged as one of your days'**
  String get cycleMarkedToday;

  /// No description provided for @cycleMarkedDone.
  ///
  /// In en, this message translates to:
  /// **'Logged. Take it easy today 🤍'**
  String get cycleMarkedDone;

  /// No description provided for @cycleUnmarkedDone.
  ///
  /// In en, this message translates to:
  /// **'Removed — no problem at all'**
  String get cycleUnmarkedDone;

  /// No description provided for @cycleLastLogged.
  ///
  /// In en, this message translates to:
  /// **'Last time you logged: {n} days ago'**
  String cycleLastLogged(Object n);

  /// No description provided for @cycleLastLoggedToday.
  ///
  /// In en, this message translates to:
  /// **'You logged today'**
  String get cycleLastLoggedToday;

  /// No description provided for @cycleNeverLogged.
  ///
  /// In en, this message translates to:
  /// **'Nothing logged yet — tap “Today is one of my days” whenever you want to'**
  String get cycleNeverLogged;

  /// No description provided for @cycleDayN.
  ///
  /// In en, this message translates to:
  /// **'Day {n} of your days'**
  String cycleDayN(Object n);

  /// No description provided for @cycleHeadsUp.
  ///
  /// In en, this message translates to:
  /// **'It might be close — not certain, and not a rule you have to follow'**
  String get cycleHeadsUp;

  /// No description provided for @cycleBodyRightAr.
  ///
  /// In en, this message translates to:
  /// **'«وإن لجسدك عليك حقًا»'**
  String get cycleBodyRightAr;

  /// No description provided for @cycleBodyRightTr.
  ///
  /// In en, this message translates to:
  /// **'“Your body has a right over you” — al-Bukhari'**
  String get cycleBodyRightTr;

  /// No description provided for @cycleDhikrAr.
  ///
  /// In en, this message translates to:
  /// **'«لا يزال لسانك رطبًا من ذكر الله»'**
  String get cycleDhikrAr;

  /// No description provided for @cycleDhikrTr.
  ///
  /// In en, this message translates to:
  /// **'“Keep your tongue moist with the remembrance of Allah” — al-Tirmidhi'**
  String get cycleDhikrTr;

  /// No description provided for @cycleVerseAr.
  ///
  /// In en, this message translates to:
  /// **'﴿ لَا يُكَلِّفُ اللَّهُ نَفْسًا إِلَّا وُسْعَهَا ﴾'**
  String get cycleVerseAr;

  /// No description provided for @cycleVerseTr.
  ///
  /// In en, this message translates to:
  /// **'“Allah does not burden a soul beyond what it can bear” — al-Baqarah, 2:286'**
  String get cycleVerseTr;

  /// No description provided for @cycleHeadsUpToggle.
  ///
  /// In en, this message translates to:
  /// **'Gently tell me when it might be near'**
  String get cycleHeadsUpToggle;

  /// No description provided for @cycleNotMedical.
  ///
  /// In en, this message translates to:
  /// **'These are gentle reminders, not medical advice. If the pain is strong or unusual, please see a doctor.'**
  String get cycleNotMedical;

  /// No description provided for @cyclePrivate.
  ///
  /// In en, this message translates to:
  /// **'🔒 All of it is on this phone only — no account, nothing uploaded.'**
  String get cyclePrivate;

  /// No description provided for @cycleGentleNoteTitle.
  ///
  /// In en, this message translates to:
  /// **'A line for you today'**
  String get cycleGentleNoteTitle;

  /// No description provided for @cycleOpen.
  ///
  /// In en, this message translates to:
  /// **'Open your days'**
  String get cycleOpen;

  /// No description provided for @cycleP1.
  ///
  /// In en, this message translates to:
  /// **'Your body is doing real work today. Rest is not laziness.'**
  String get cycleP1;

  /// No description provided for @cycleP2.
  ///
  /// In en, this message translates to:
  /// **'Be gentle with yourself today — you deserve the kindness you give everyone else.'**
  String get cycleP2;

  /// No description provided for @cycleP3.
  ///
  /// In en, this message translates to:
  /// **'Not everything has to happen today. What you manage is enough.'**
  String get cycleP3;

  /// No description provided for @cycleP4.
  ///
  /// In en, this message translates to:
  /// **'If you feel heavy, that is real — and it will pass. Be soft with yourself until it does.'**
  String get cycleP4;

  /// No description provided for @cycleP5.
  ///
  /// In en, this message translates to:
  /// **'You are not behind. You are a person, not a machine.'**
  String get cycleP5;

  /// No description provided for @cycleA1.
  ///
  /// In en, this message translates to:
  /// **'Your body just went through something. Give it a few quiet days.'**
  String get cycleA1;

  /// No description provided for @cycleA2.
  ///
  /// In en, this message translates to:
  /// **'The first days after can be tired too — go slowly, there is no rush.'**
  String get cycleA2;

  /// No description provided for @cycleA3.
  ///
  /// In en, this message translates to:
  /// **'Water, warmth, sleep. Small things, and they genuinely help.'**
  String get cycleA3;

  /// No description provided for @cycleA4.
  ///
  /// In en, this message translates to:
  /// **'You carried it well. Now let yourself be looked after a little.'**
  String get cycleA4;

  /// No description provided for @cycleU1.
  ///
  /// In en, this message translates to:
  /// **'A quiet check-in: how is your body today?'**
  String get cycleU1;

  /// No description provided for @cycleU2.
  ///
  /// In en, this message translates to:
  /// **'You do not have to wait for a hard day to be kind to yourself.'**
  String get cycleU2;

  /// No description provided for @cycleU3.
  ///
  /// In en, this message translates to:
  /// **'However today goes, you are allowed to take care of yourself first.'**
  String get cycleU3;

  /// No description provided for @cycleU4.
  ///
  /// In en, this message translates to:
  /// **'Nothing is required of you here. This is only a soft place to land.'**
  String get cycleU4;

  /// No description provided for @cycleN1.
  ///
  /// In en, this message translates to:
  /// **'This space is yours if you want it. Nothing here is required.'**
  String get cycleN1;

  /// No description provided for @cycleN2.
  ///
  /// In en, this message translates to:
  /// **'You can log a day, or not. Both are fine.'**
  String get cycleN2;

  /// No description provided for @cycleN3.
  ///
  /// In en, this message translates to:
  /// **'No numbers, no streak, no judgement — only kind words when you need them.'**
  String get cycleN3;

  /// No description provided for @cycleCareTitle.
  ///
  /// In en, this message translates to:
  /// **'Your body has a right over you'**
  String get cycleCareTitle;

  /// No description provided for @cycleStepWater.
  ///
  /// In en, this message translates to:
  /// **'Drink water'**
  String get cycleStepWater;

  /// No description provided for @cycleStepWarmth.
  ///
  /// In en, this message translates to:
  /// **'Something warm'**
  String get cycleStepWarmth;

  /// No description provided for @cycleStepRest.
  ///
  /// In en, this message translates to:
  /// **'Rest a little'**
  String get cycleStepRest;

  /// No description provided for @cycleStepGentle.
  ///
  /// In en, this message translates to:
  /// **'Move gently if you can'**
  String get cycleStepGentle;

  /// No description provided for @cycleStepFood.
  ///
  /// In en, this message translates to:
  /// **'Light, kind food'**
  String get cycleStepFood;

  /// No description provided for @cycleStepQuiet.
  ///
  /// In en, this message translates to:
  /// **'Some quiet'**
  String get cycleStepQuiet;

  /// No description provided for @cycleWorshipTitle.
  ///
  /// In en, this message translates to:
  /// **'Your worship stays open'**
  String get cycleWorshipTitle;

  /// No description provided for @cycleBodyPure.
  ///
  /// In en, this message translates to:
  /// **'Your body is pure — praise be to Allah. Worship stays open to you.'**
  String get cycleBodyPure;

  /// No description provided for @cycleNoQada.
  ///
  /// In en, this message translates to:
  /// **'Prayer is lifted in these days, and there is no making it up afterwards.'**
  String get cycleNoQada;

  /// No description provided for @cycleReward.
  ///
  /// In en, this message translates to:
  /// **'And stepping back in obedience carries reward — this is not a lack.'**
  String get cycleReward;

  /// No description provided for @cycleDhikr.
  ///
  /// In en, this message translates to:
  /// **'Dhikr'**
  String get cycleDhikr;

  /// No description provided for @cycleDua.
  ///
  /// In en, this message translates to:
  /// **'Dua'**
  String get cycleDua;

  /// No description provided for @cycleIstighfar.
  ///
  /// In en, this message translates to:
  /// **'Istighfar'**
  String get cycleIstighfar;

  /// No description provided for @cycleSadaqa.
  ///
  /// In en, this message translates to:
  /// **'Sadaqa'**
  String get cycleSadaqa;

  /// No description provided for @cycleListen.
  ///
  /// In en, this message translates to:
  /// **'Listen to Qur\'an'**
  String get cycleListen;

  /// No description provided for @cyclePartnerTitle.
  ///
  /// In en, this message translates to:
  /// **'Between you and him'**
  String get cyclePartnerTitle;

  /// No description provided for @cyclePartnerSub.
  ///
  /// In en, this message translates to:
  /// **'A few small words prevent a big hurt'**
  String get cyclePartnerSub;

  /// No description provided for @cycleSayTitle.
  ///
  /// In en, this message translates to:
  /// **'You could say to him'**
  String get cycleSayTitle;

  /// No description provided for @cycleSay1.
  ///
  /// In en, this message translates to:
  /// **'“I\'m tired today — I need a bit of gentleness, not solutions.”'**
  String get cycleSay1;

  /// No description provided for @cycleSay2.
  ///
  /// In en, this message translates to:
  /// **'“It\'s one of my days. I\'m not upset with you, I just need rest.”'**
  String get cycleSay2;

  /// No description provided for @cycleSay3.
  ///
  /// In en, this message translates to:
  /// **'“Something small from you today would mean a lot to me.”'**
  String get cycleSay3;

  /// No description provided for @cycleHeTitle.
  ///
  /// In en, this message translates to:
  /// **'And he could'**
  String get cycleHeTitle;

  /// No description provided for @cycleHe1.
  ///
  /// In en, this message translates to:
  /// **'Take one thing off her list today without being asked.'**
  String get cycleHe1;

  /// No description provided for @cycleHe2.
  ///
  /// In en, this message translates to:
  /// **'Not take a short answer personally for a couple of days.'**
  String get cycleHe2;

  /// No description provided for @cycleHe3.
  ///
  /// In en, this message translates to:
  /// **'Bring her something warm and let her sleep early.'**
  String get cycleHe3;

  /// No description provided for @cycleLoadTitle.
  ///
  /// In en, this message translates to:
  /// **'Not everything has to happen today'**
  String get cycleLoadTitle;

  /// No description provided for @cycleLoadBoth.
  ///
  /// In en, this message translates to:
  /// **'The house, the children and the work will wait a little. You come first today.'**
  String get cycleLoadBoth;

  /// No description provided for @cycleLoadKids.
  ///
  /// In en, this message translates to:
  /// **'The house does not have to be perfect today. The children need you calm, not flawless.'**
  String get cycleLoadKids;

  /// No description provided for @cycleLoadWork.
  ///
  /// In en, this message translates to:
  /// **'Do what you must at work and leave the rest. Today is not the day to prove anything.'**
  String get cycleLoadWork;

  /// No description provided for @cycleLoadPlain.
  ///
  /// In en, this message translates to:
  /// **'Let something drop today on purpose. That is wisdom, not failure.'**
  String get cycleLoadPlain;

  /// No description provided for @balWhoToday.
  ///
  /// In en, this message translates to:
  /// **'Who got a moment today?'**
  String get balWhoToday;

  /// No description provided for @balMe.
  ///
  /// In en, this message translates to:
  /// **'Myself'**
  String get balMe;

  /// No description provided for @balHome.
  ///
  /// In en, this message translates to:
  /// **'My home'**
  String get balHome;

  /// No description provided for @balHusband.
  ///
  /// In en, this message translates to:
  /// **'My husband'**
  String get balHusband;

  /// No description provided for @balKids.
  ///
  /// In en, this message translates to:
  /// **'My children'**
  String get balKids;

  /// No description provided for @balWork.
  ///
  /// In en, this message translates to:
  /// **'My work'**
  String get balWork;

  /// No description provided for @moneyZone.
  ///
  /// In en, this message translates to:
  /// **'My spending'**
  String get moneyZone;

  /// No description provided for @spentToday.
  ///
  /// In en, this message translates to:
  /// **'Spent today'**
  String get spentToday;

  /// No description provided for @moneySettings.
  ///
  /// In en, this message translates to:
  /// **'Spending settings'**
  String get moneySettings;

  /// No description provided for @thisMonth.
  ///
  /// In en, this message translates to:
  /// **'This month'**
  String get thisMonth;

  /// No description provided for @overBudget.
  ///
  /// In en, this message translates to:
  /// **'Over budget by {n} {c}'**
  String overBudget(Object c, Object n);

  /// No description provided for @budgetLeft.
  ///
  /// In en, this message translates to:
  /// **'{n} {c} left of {m}'**
  String budgetLeft(Object c, Object m, Object n);

  /// No description provided for @noSpendingToday.
  ///
  /// In en, this message translates to:
  /// **'Nothing spent yet today.'**
  String get noSpendingToday;

  /// No description provided for @addExpense.
  ///
  /// In en, this message translates to:
  /// **'Add spending'**
  String get addExpense;

  /// No description provided for @repeatExpense.
  ///
  /// In en, this message translates to:
  /// **'Repeat {n} {c}'**
  String repeatExpense(Object c, Object n);

  /// No description provided for @expenseAdded.
  ///
  /// In en, this message translates to:
  /// **'Added {n} {c}'**
  String expenseAdded(Object c, Object n);

  /// No description provided for @editExpense.
  ///
  /// In en, this message translates to:
  /// **'Edit spending'**
  String get editExpense;

  /// No description provided for @fromBank.
  ///
  /// In en, this message translates to:
  /// **'Bank messages'**
  String get fromBank;

  /// No description provided for @amount.
  ///
  /// In en, this message translates to:
  /// **'Amount'**
  String get amount;

  /// No description provided for @amountInvalid.
  ///
  /// In en, this message translates to:
  /// **'Write a number above 0'**
  String get amountInvalid;

  /// No description provided for @spentOn.
  ///
  /// In en, this message translates to:
  /// **'What on? (optional)'**
  String get spentOn;

  /// No description provided for @currency.
  ///
  /// In en, this message translates to:
  /// **'Currency'**
  String get currency;

  /// No description provided for @monthlyBudget.
  ///
  /// In en, this message translates to:
  /// **'Monthly budget'**
  String get monthlyBudget;

  /// No description provided for @budgetHint.
  ///
  /// In en, this message translates to:
  /// **'Leave empty for no budget'**
  String get budgetHint;

  /// No description provided for @bankSms.
  ///
  /// In en, this message translates to:
  /// **'Read bank messages'**
  String get bankSms;

  /// No description provided for @bankSmsPrivacy.
  ///
  /// In en, this message translates to:
  /// **'Read on your phone only — no message ever leaves it. Codes (OTP) are ignored.'**
  String get bankSmsPrivacy;

  /// No description provided for @bankSmsAsk.
  ///
  /// In en, this message translates to:
  /// **'The app will read card purchases, withdrawals and transfers from your bank text messages, and show them for you to confirm. It reads them on your phone only, skips codes, and starts from the beginning of this month. Allow?'**
  String get bankSmsAsk;

  /// No description provided for @allow.
  ///
  /// In en, this message translates to:
  /// **'Allow'**
  String get allow;

  /// No description provided for @bankFound.
  ///
  /// In en, this message translates to:
  /// **'New from your bank'**
  String get bankFound;

  /// No description provided for @bankReadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t read the messages. Check the permission in phone settings.'**
  String get bankReadFailed;

  /// No description provided for @bankNothingNew.
  ///
  /// In en, this message translates to:
  /// **'Nothing new from your bank since last time.'**
  String get bankNothingNew;

  /// No description provided for @bankAddN.
  ///
  /// In en, this message translates to:
  /// **'Add {n}'**
  String bankAddN(Object n);

  /// No description provided for @bankLater.
  ///
  /// In en, this message translates to:
  /// **'Later'**
  String get bankLater;

  /// No description provided for @bankTotal.
  ///
  /// In en, this message translates to:
  /// **'Total {amount} {cur}'**
  String bankTotal(Object amount, Object cur);

  /// No description provided for @bankSelectAll.
  ///
  /// In en, this message translates to:
  /// **'Select all'**
  String get bankSelectAll;

  /// No description provided for @bankSelectNone.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get bankSelectNone;

  /// No description provided for @bankLearned.
  ///
  /// In en, this message translates to:
  /// **'as you taught me'**
  String get bankLearned;

  /// No description provided for @txn_purchase.
  ///
  /// In en, this message translates to:
  /// **'Purchase'**
  String get txn_purchase;

  /// No description provided for @txn_withdrawal.
  ///
  /// In en, this message translates to:
  /// **'Cash withdrawal'**
  String get txn_withdrawal;

  /// No description provided for @txn_transfer.
  ///
  /// In en, this message translates to:
  /// **'Transfer'**
  String get txn_transfer;

  /// No description provided for @txn_bill.
  ///
  /// In en, this message translates to:
  /// **'Bill'**
  String get txn_bill;

  /// No description provided for @whereMoneyWent.
  ///
  /// In en, this message translates to:
  /// **'Where the money went'**
  String get whereMoneyWent;

  /// No description provided for @charityShare.
  ///
  /// In en, this message translates to:
  /// **'🤲 Charity: {n} {c} ({p}% of spending)'**
  String charityShare(Object c, Object n, Object p);

  /// No description provided for @cat_food.
  ///
  /// In en, this message translates to:
  /// **'Food'**
  String get cat_food;

  /// No description provided for @cat_groceries.
  ///
  /// In en, this message translates to:
  /// **'Groceries'**
  String get cat_groceries;

  /// No description provided for @cat_transport.
  ///
  /// In en, this message translates to:
  /// **'Transport'**
  String get cat_transport;

  /// No description provided for @cat_bills.
  ///
  /// In en, this message translates to:
  /// **'Bills'**
  String get cat_bills;

  /// No description provided for @cat_home.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get cat_home;

  /// No description provided for @cat_health.
  ///
  /// In en, this message translates to:
  /// **'Health'**
  String get cat_health;

  /// No description provided for @cat_family.
  ///
  /// In en, this message translates to:
  /// **'Family'**
  String get cat_family;

  /// No description provided for @cat_shopping.
  ///
  /// In en, this message translates to:
  /// **'Shopping'**
  String get cat_shopping;

  /// No description provided for @cat_learning.
  ///
  /// In en, this message translates to:
  /// **'Learning'**
  String get cat_learning;

  /// No description provided for @cat_charity.
  ///
  /// In en, this message translates to:
  /// **'Charity'**
  String get cat_charity;

  /// No description provided for @cat_other.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get cat_other;

  /// No description provided for @cur_SAR.
  ///
  /// In en, this message translates to:
  /// **'SAR'**
  String get cur_SAR;

  /// No description provided for @cur_EGP.
  ///
  /// In en, this message translates to:
  /// **'EGP'**
  String get cur_EGP;

  /// No description provided for @cur_AED.
  ///
  /// In en, this message translates to:
  /// **'AED'**
  String get cur_AED;

  /// No description provided for @cur_KWD.
  ///
  /// In en, this message translates to:
  /// **'KWD'**
  String get cur_KWD;

  /// No description provided for @cur_QAR.
  ///
  /// In en, this message translates to:
  /// **'QAR'**
  String get cur_QAR;

  /// No description provided for @cur_BHD.
  ///
  /// In en, this message translates to:
  /// **'BHD'**
  String get cur_BHD;

  /// No description provided for @cur_OMR.
  ///
  /// In en, this message translates to:
  /// **'OMR'**
  String get cur_OMR;

  /// No description provided for @cur_USD.
  ///
  /// In en, this message translates to:
  /// **'USD'**
  String get cur_USD;

  /// No description provided for @cur_EUR.
  ///
  /// In en, this message translates to:
  /// **'EUR'**
  String get cur_EUR;

  /// No description provided for @alwaysOn.
  ///
  /// In en, this message translates to:
  /// **'Always on'**
  String get alwaysOn;

  /// No description provided for @myLibrary.
  ///
  /// In en, this message translates to:
  /// **'My library'**
  String get myLibrary;

  /// No description provided for @azkarShort.
  ///
  /// In en, this message translates to:
  /// **'azkar'**
  String get azkarShort;

  /// No description provided for @viewDay.
  ///
  /// In en, this message translates to:
  /// **'Day'**
  String get viewDay;

  /// No description provided for @viewWeek.
  ///
  /// In en, this message translates to:
  /// **'Week'**
  String get viewWeek;

  /// No description provided for @viewMonth.
  ///
  /// In en, this message translates to:
  /// **'Month'**
  String get viewMonth;

  /// No description provided for @print.
  ///
  /// In en, this message translates to:
  /// **'Print'**
  String get print;

  /// No description provided for @thisWeekLink.
  ///
  /// In en, this message translates to:
  /// **'Back to this week'**
  String get thisWeekLink;

  /// No description provided for @thisMonthLink.
  ///
  /// In en, this message translates to:
  /// **'Back to this month'**
  String get thisMonthLink;

  /// No description provided for @avgPeriod.
  ///
  /// In en, this message translates to:
  /// **'Average'**
  String get avgPeriod;

  /// No description provided for @fitnessMinutes.
  ///
  /// In en, this message translates to:
  /// **'Exercise minutes'**
  String get fitnessMinutes;

  /// No description provided for @tasksDone.
  ///
  /// In en, this message translates to:
  /// **'Tasks done'**
  String get tasksDone;

  /// No description provided for @hasanat.
  ///
  /// In en, this message translates to:
  /// **'Hasanat'**
  String get hasanat;

  /// No description provided for @tapDayHint.
  ///
  /// In en, this message translates to:
  /// **'Tap a day to open its page'**
  String get tapDayHint;

  /// No description provided for @weekTasks.
  ///
  /// In en, this message translates to:
  /// **'Task of each day'**
  String get weekTasks;

  /// No description provided for @noWeekTasks.
  ///
  /// In en, this message translates to:
  /// **'No tasks written this week'**
  String get noWeekTasks;

  /// No description provided for @reflectionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Your notes'**
  String get reflectionsTitle;

  /// No description provided for @goodDays.
  ///
  /// In en, this message translates to:
  /// **'Good days (50%+)'**
  String get goodDays;

  /// No description provided for @prayerStreakMonth.
  ///
  /// In en, this message translates to:
  /// **'Full-prayer streak'**
  String get prayerStreakMonth;

  /// No description provided for @habitRates.
  ///
  /// In en, this message translates to:
  /// **'How often each habit'**
  String get habitRates;

  /// No description provided for @legendLess.
  ///
  /// In en, this message translates to:
  /// **'less'**
  String get legendLess;

  /// No description provided for @legendMore.
  ///
  /// In en, this message translates to:
  /// **'more'**
  String get legendMore;

  /// No description provided for @bestDay.
  ///
  /// In en, this message translates to:
  /// **'best day'**
  String get bestDay;

  /// No description provided for @row_activities.
  ///
  /// In en, this message translates to:
  /// **'Activities'**
  String get row_activities;

  /// No description provided for @row_knowledge.
  ///
  /// In en, this message translates to:
  /// **'Knowledge'**
  String get row_knowledge;

  /// No description provided for @row_task.
  ///
  /// In en, this message translates to:
  /// **'Task'**
  String get row_task;

  /// No description provided for @printTitle.
  ///
  /// In en, this message translates to:
  /// **'Print my journal'**
  String get printTitle;

  /// No description provided for @printWhat.
  ///
  /// In en, this message translates to:
  /// **'What to print'**
  String get printWhat;

  /// No description provided for @printHow.
  ///
  /// In en, this message translates to:
  /// **'How'**
  String get printHow;

  /// No description provided for @printFilled.
  ///
  /// In en, this message translates to:
  /// **'With my data'**
  String get printFilled;

  /// No description provided for @printFilledSub.
  ///
  /// In en, this message translates to:
  /// **'what you logged'**
  String get printFilledSub;

  /// No description provided for @printBlank.
  ///
  /// In en, this message translates to:
  /// **'Blank page'**
  String get printBlank;

  /// No description provided for @printBlankSub.
  ///
  /// In en, this message translates to:
  /// **'to fill in by hand'**
  String get printBlankSub;

  /// No description provided for @printPreview.
  ///
  /// In en, this message translates to:
  /// **'Preview & print'**
  String get printPreview;

  /// No description provided for @salawatShort.
  ///
  /// In en, this message translates to:
  /// **'Salawat'**
  String get salawatShort;

  /// No description provided for @activityLabel.
  ///
  /// In en, this message translates to:
  /// **'Activity'**
  String get activityLabel;

  /// No description provided for @withWhom.
  ///
  /// In en, this message translates to:
  /// **'With whom'**
  String get withWhom;

  /// No description provided for @dayScore.
  ///
  /// In en, this message translates to:
  /// **'Day %'**
  String get dayScore;

  /// No description provided for @habitGrid.
  ///
  /// In en, this message translates to:
  /// **'Habit grid'**
  String get habitGrid;

  /// No description provided for @weekReview.
  ///
  /// In en, this message translates to:
  /// **'Week review'**
  String get weekReview;

  /// No description provided for @habitTracker.
  ///
  /// In en, this message translates to:
  /// **'Habit tracker'**
  String get habitTracker;

  /// No description provided for @monthReview.
  ///
  /// In en, this message translates to:
  /// **'Month review'**
  String get monthReview;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @share_bank_title.
  ///
  /// In en, this message translates to:
  /// **'Bank message shared with you'**
  String get share_bank_title;

  /// No description provided for @share_note_title.
  ///
  /// In en, this message translates to:
  /// **'Shared with you'**
  String get share_note_title;

  /// No description provided for @share_bank_action.
  ///
  /// In en, this message translates to:
  /// **'Record this expense'**
  String get share_bank_action;

  /// No description provided for @share_note_action.
  ///
  /// In en, this message translates to:
  /// **'Add to today\'s tasks'**
  String get share_note_action;

  /// No description provided for @share_saved.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get share_saved;

  /// No description provided for @share_assistant_title.
  ///
  /// In en, this message translates to:
  /// **'An assistant suggested this expense'**
  String get share_assistant_title;

  /// No description provided for @connShare.
  ///
  /// In en, this message translates to:
  /// **'Share from other apps'**
  String get connShare;

  /// No description provided for @connShareHint.
  ///
  /// In en, this message translates to:
  /// **'Always ready: in WhatsApp or Messages tap Share and pick Korrasti — bank messages become expenses, anything else becomes a task. No permission needed.'**
  String get connShareHint;

  /// No description provided for @connAssistant.
  ///
  /// In en, this message translates to:
  /// **'AI assistants'**
  String get connAssistant;

  /// No description provided for @connAssistantScopes.
  ///
  /// In en, this message translates to:
  /// **'Scopes: read today, read expenses, propose an expense (you confirm), chat with the coach. Nothing writes without you.'**
  String get connAssistantScopes;

  /// No description provided for @connCalendar.
  ///
  /// In en, this message translates to:
  /// **'Calendar (write-only)'**
  String get connCalendar;

  /// No description provided for @connCalendarHint.
  ///
  /// In en, this message translates to:
  /// **'Copy 7 days of prayer times as a calendar file and import it yourself. The app never reads your calendar.'**
  String get connCalendarHint;

  /// No description provided for @connCalendarCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy prayer calendar'**
  String get connCalendarCopy;

  /// No description provided for @connCalendarDone.
  ///
  /// In en, this message translates to:
  /// **'Copied — paste/import it in your calendar app.'**
  String get connCalendarDone;

  /// No description provided for @connHealth.
  ///
  /// In en, this message translates to:
  /// **'Health numbers'**
  String get connHealth;

  /// No description provided for @connHealthHint.
  ///
  /// In en, this message translates to:
  /// **'Not reading HealthKit/Health Connect yet. An automation or assistant can propose steps/sleep with an add-health link; you confirm in the app.'**
  String get connHealthHint;

  /// No description provided for @share_health_title.
  ///
  /// In en, this message translates to:
  /// **'Health numbers proposed for today'**
  String get share_health_title;

  /// No description provided for @share_health_action.
  ///
  /// In en, this message translates to:
  /// **'Save these numbers'**
  String get share_health_action;

  /// No description provided for @connPauseToday.
  ///
  /// In en, this message translates to:
  /// **'Pause today'**
  String get connPauseToday;

  /// No description provided for @connResume.
  ///
  /// In en, this message translates to:
  /// **'Resume'**
  String get connResume;

  /// No description provided for @connPaused.
  ///
  /// In en, this message translates to:
  /// **'Paused until tomorrow'**
  String get connPaused;

  /// No description provided for @connAssistantHint.
  ///
  /// In en, this message translates to:
  /// **'An assistant can suggest an expense by link, but nothing is saved until you tap confirm here. Reading your data needs your signed-in account; revoke it by signing out or removing the connector in the assistant.'**
  String get connAssistantHint;

  /// No description provided for @share_already_saved.
  ///
  /// In en, this message translates to:
  /// **'Already recorded — no duplicate added'**
  String get share_already_saved;

  /// No description provided for @connBankAuto.
  ///
  /// In en, this message translates to:
  /// **'On — reads by itself when you open the app and asks you to confirm'**
  String get connBankAuto;

  /// No description provided for @connBankOffHint.
  ///
  /// In en, this message translates to:
  /// **'Off — turn on and bank purchases are read on your phone only and shown for you to confirm; codes are skipped'**
  String get connBankOffHint;

  /// No description provided for @connBankNeedsPermission.
  ///
  /// In en, this message translates to:
  /// **'On in the app, but the phone permission is off — tap Enable to allow it again'**
  String get connBankNeedsPermission;

  /// No description provided for @connBankDeniedNext.
  ///
  /// In en, this message translates to:
  /// **'Nothing was read. To allow it later: phone Settings > Apps > Korrasti > Permissions > SMS. Or share a bank message to the app manually.'**
  String get connBankDeniedNext;

  /// No description provided for @connNotifDeniedNext.
  ///
  /// In en, this message translates to:
  /// **'Notifications stayed off. To allow them later: phone Settings > Apps > Korrasti > Notifications.'**
  String get connNotifDeniedNext;

  /// No description provided for @bankAlreadyRecorded.
  ///
  /// In en, this message translates to:
  /// **'looks already recorded by you'**
  String get bankAlreadyRecorded;

  /// No description provided for @connWhatsApp.
  ///
  /// In en, this message translates to:
  /// **'WhatsApp'**
  String get connWhatsApp;

  /// No description provided for @connWhatsAppHint.
  ///
  /// In en, this message translates to:
  /// **'WhatsApp does not let any app read your chats automatically — that is not officially possible. Share a message here only if you want to, as a fallback.'**
  String get connWhatsAppHint;

  /// No description provided for @connIosShortcuts.
  ///
  /// In en, this message translates to:
  /// **'On iPhone, set it up once (2 minutes, iOS 17+): Shortcuts → Automation → New → Message → sender is your bank → Run Immediately → add “URL Encode” on the message, then “Open URL”: muslimtracker://bank-message?text= followed by the encoded text. Each bank text then opens here for your one-tap confirm — nothing is saved without you, and codes are ignored.'**
  String get connIosShortcuts;

  /// No description provided for @refresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get refresh;

  /// No description provided for @you.
  ///
  /// In en, this message translates to:
  /// **'you'**
  String get you;

  /// No description provided for @moodTracker.
  ///
  /// In en, this message translates to:
  /// **'Mood through the day'**
  String get moodTracker;

  /// No description provided for @moodAsk.
  ///
  /// In en, this message translates to:
  /// **'How are you feeling? Tap one for each part of the day.'**
  String get moodAsk;

  /// No description provided for @moodAskShort.
  ///
  /// In en, this message translates to:
  /// **'How are you feeling?'**
  String get moodAskShort;

  /// No description provided for @slotMorning.
  ///
  /// In en, this message translates to:
  /// **'Morning'**
  String get slotMorning;

  /// No description provided for @slotNoon.
  ///
  /// In en, this message translates to:
  /// **'Noon'**
  String get slotNoon;

  /// No description provided for @slotAfternoon.
  ///
  /// In en, this message translates to:
  /// **'Afternoon'**
  String get slotAfternoon;

  /// No description provided for @slotNight.
  ///
  /// In en, this message translates to:
  /// **'Night'**
  String get slotNight;

  /// No description provided for @moodGreat.
  ///
  /// In en, this message translates to:
  /// **'Great'**
  String get moodGreat;

  /// No description provided for @moodGood.
  ///
  /// In en, this message translates to:
  /// **'Good'**
  String get moodGood;

  /// No description provided for @moodMeh.
  ///
  /// In en, this message translates to:
  /// **'Okay'**
  String get moodMeh;

  /// No description provided for @moodLow.
  ///
  /// In en, this message translates to:
  /// **'Low'**
  String get moodLow;

  /// No description provided for @moodHappy.
  ///
  /// In en, this message translates to:
  /// **'Happy'**
  String get moodHappy;

  /// No description provided for @moodSad.
  ///
  /// In en, this message translates to:
  /// **'Sad'**
  String get moodSad;

  /// No description provided for @moodSleepy.
  ///
  /// In en, this message translates to:
  /// **'Sleepy'**
  String get moodSleepy;

  /// No description provided for @moodReply4.
  ///
  /// In en, this message translates to:
  /// **'Alhamdulillah! Say it out loud and thank Allah for it.'**
  String get moodReply4;

  /// No description provided for @moodReply3.
  ///
  /// In en, this message translates to:
  /// **'Good — keep going, and keep your tongue busy with dhikr.'**
  String get moodReply3;

  /// No description provided for @moodReply2.
  ///
  /// In en, this message translates to:
  /// **'An ordinary day is still a gift. A short walk or two rak‘as can lift it.'**
  String get moodReply2;

  /// No description provided for @moodReply1.
  ///
  /// In en, this message translates to:
  /// **'Allah is with you. Say: “Allahumma inni a‘udhu bika min al-hammi wal-hazan” — and talk to someone you love.'**
  String get moodReply1;

  /// No description provided for @niyyahTitle.
  ///
  /// In en, this message translates to:
  /// **'Renew your intention'**
  String get niyyahTitle;

  /// No description provided for @niyyahHadith.
  ///
  /// In en, this message translates to:
  /// **'Actions are only by intentions, and each person gets what they intended'**
  String get niyyahHadith;

  /// No description provided for @niyyahHadithSrc.
  ///
  /// In en, this message translates to:
  /// **'Bukhari & Muslim'**
  String get niyyahHadithSrc;

  /// No description provided for @niyyahCount.
  ///
  /// In en, this message translates to:
  /// **'{n} of {m} renewed today'**
  String niyyahCount(Object m, Object n);

  /// No description provided for @niyyahAdd.
  ///
  /// In en, this message translates to:
  /// **'Add an action'**
  String get niyyahAdd;

  /// No description provided for @niyyahBefore.
  ///
  /// In en, this message translates to:
  /// **'Before'**
  String get niyyahBefore;

  /// No description provided for @niyyahRenew.
  ///
  /// In en, this message translates to:
  /// **'I renewed my intention'**
  String get niyyahRenew;

  /// No description provided for @niyyahUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get niyyahUndo;

  /// No description provided for @niyyahAction.
  ///
  /// In en, this message translates to:
  /// **'Action (e.g. driving)'**
  String get niyyahAction;

  /// No description provided for @niyyahIntent.
  ///
  /// In en, this message translates to:
  /// **'Your intention'**
  String get niyyahIntent;

  /// No description provided for @familyTitle.
  ///
  /// In en, this message translates to:
  /// **'My family'**
  String get familyTitle;

  /// No description provided for @familySignIn.
  ///
  /// In en, this message translates to:
  /// **'Sign in to connect your family.'**
  String get familySignIn;

  /// No description provided for @familyPitch.
  ///
  /// In en, this message translates to:
  /// **'Track together and cheer each other on. Everyone sees each other\'s daily % and prayers — nothing else.'**
  String get familyPitch;

  /// No description provided for @familyCreate.
  ///
  /// In en, this message translates to:
  /// **'Start a family'**
  String get familyCreate;

  /// No description provided for @familyJoin.
  ///
  /// In en, this message translates to:
  /// **'Join with a code'**
  String get familyJoin;

  /// No description provided for @familyCode.
  ///
  /// In en, this message translates to:
  /// **'Code'**
  String get familyCode;

  /// No description provided for @familyName.
  ///
  /// In en, this message translates to:
  /// **'Family name (e.g. The Ahmeds)'**
  String get familyName;

  /// No description provided for @familyYourName.
  ///
  /// In en, this message translates to:
  /// **'Your name in the family (e.g. Dad)'**
  String get familyYourName;

  /// No description provided for @familyAvatar.
  ///
  /// In en, this message translates to:
  /// **'Pick your face'**
  String get familyAvatar;

  /// No description provided for @familyFillBoth.
  ///
  /// In en, this message translates to:
  /// **'Fill in both fields'**
  String get familyFillBoth;

  /// No description provided for @familyCreateGo.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get familyCreateGo;

  /// No description provided for @familyJoinGo.
  ///
  /// In en, this message translates to:
  /// **'Join'**
  String get familyJoinGo;

  /// No description provided for @familyBadCode.
  ///
  /// In en, this message translates to:
  /// **'That code wasn\'t found — check it with your family.'**
  String get familyBadCode;

  /// No description provided for @familyOffline.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t reach the server — check your connection.'**
  String get familyOffline;

  /// No description provided for @familyCodeCopied.
  ///
  /// In en, this message translates to:
  /// **'Code {code} copied — send it to your family'**
  String familyCodeCopied(Object code);

  /// No description provided for @familyInviteHint.
  ///
  /// In en, this message translates to:
  /// **'Copy the code and send it to your family so they can join.'**
  String get familyInviteHint;

  /// No description provided for @familyTapToCheer.
  ///
  /// In en, this message translates to:
  /// **'Tap someone to cheer them on'**
  String get familyTapToCheer;

  /// No description provided for @familyNoLogYet.
  ///
  /// In en, this message translates to:
  /// **'nothing yet'**
  String get familyNoLogYet;

  /// No description provided for @cheersForYou.
  ///
  /// In en, this message translates to:
  /// **'Cheers for you'**
  String get cheersForYou;

  /// No description provided for @familyLeave.
  ///
  /// In en, this message translates to:
  /// **'Leave family'**
  String get familyLeave;

  /// No description provided for @familyLeaveAsk.
  ///
  /// In en, this message translates to:
  /// **'Leave this family? You can join again with the code.'**
  String get familyLeaveAsk;

  /// No description provided for @familyAddShort.
  ///
  /// In en, this message translates to:
  /// **'Add your family'**
  String get familyAddShort;

  /// No description provided for @cheerTitle.
  ///
  /// In en, this message translates to:
  /// **'Cheer {name} on'**
  String cheerTitle(Object name);

  /// No description provided for @cheerOwn.
  ///
  /// In en, this message translates to:
  /// **'…or write your own'**
  String get cheerOwn;

  /// No description provided for @cheerSend.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get cheerSend;

  /// No description provided for @cheerSent.
  ///
  /// In en, this message translates to:
  /// **'Sent to {name} 💌'**
  String cheerSent(Object name);

  /// No description provided for @cheerPrivacy.
  ///
  /// In en, this message translates to:
  /// **'Only they can see it'**
  String get cheerPrivacy;

  /// No description provided for @cheer1.
  ///
  /// In en, this message translates to:
  /// **'Keep going, champ!'**
  String get cheer1;

  /// No description provided for @cheer2.
  ///
  /// In en, this message translates to:
  /// **'May Allah accept it from you 🤲'**
  String get cheer2;

  /// No description provided for @cheer3.
  ///
  /// In en, this message translates to:
  /// **'Proud of you!'**
  String get cheer3;

  /// No description provided for @cheer4.
  ///
  /// In en, this message translates to:
  /// **'Don\'t forget your Quran today'**
  String get cheer4;

  /// No description provided for @cheer5.
  ///
  /// In en, this message translates to:
  /// **'Pray for me 🤍'**
  String get cheer5;

  /// No description provided for @cheer6.
  ///
  /// In en, this message translates to:
  /// **'Let\'s pray Fajr together tomorrow'**
  String get cheer6;

  /// No description provided for @moodRow.
  ///
  /// In en, this message translates to:
  /// **'Mood'**
  String get moodRow;

  /// No description provided for @backupTitle.
  ///
  /// In en, this message translates to:
  /// **'My data online'**
  String get backupTitle;

  /// No description provided for @backupSub.
  ///
  /// In en, this message translates to:
  /// **'Comes back when you reinstall the app'**
  String get backupSub;

  /// No description provided for @backupNow.
  ///
  /// In en, this message translates to:
  /// **'Save now'**
  String get backupNow;

  /// No description provided for @backupVerify.
  ///
  /// In en, this message translates to:
  /// **'Check the backup is complete'**
  String get backupVerify;

  /// No description provided for @backupVerifyOk.
  ///
  /// In en, this message translates to:
  /// **'✅ Checked: {days} days and {docs} documents are all in the cloud copy.'**
  String backupVerifyOk(Object days, Object docs);

  /// No description provided for @backupVerifyMissing.
  ///
  /// In en, this message translates to:
  /// **'⚠️ {n} item(s) on this phone are not in the cloud copy yet. Tap \"Save now\".'**
  String backupVerifyMissing(Object n);

  /// No description provided for @backupDone.
  ///
  /// In en, this message translates to:
  /// **'✅ All saved: {n} days, at {at}'**
  String backupDone(Object at, Object n);

  /// No description provided for @backupNever.
  ///
  /// In en, this message translates to:
  /// **'Not all saved yet. Tap \"Save now\".'**
  String get backupNever;

  /// No description provided for @backupFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t save everything. Check your connection and try again.'**
  String get backupFailed;

  /// No description provided for @backupRestoring.
  ///
  /// In en, this message translates to:
  /// **'Bringing your data…'**
  String get backupRestoring;

  /// No description provided for @backupRestoreFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t bring your saved data. Check your connection.'**
  String get backupRestoreFailed;

  /// No description provided for @backupRetry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get backupRetry;

  /// No description provided for @backupSkip.
  ///
  /// In en, this message translates to:
  /// **'Continue without it for now'**
  String get backupSkip;

  /// No description provided for @savedDaysTitle.
  ///
  /// In en, this message translates to:
  /// **'Your days are here'**
  String get savedDaysTitle;

  /// No description provided for @savedDaysBody.
  ///
  /// In en, this message translates to:
  /// **'This page is blank because it is a new day. Days recorded: {n}. The latest is {last}.'**
  String savedDaysBody(Object last, Object n);

  /// No description provided for @savedDaysOpen.
  ///
  /// In en, this message translates to:
  /// **'See my days'**
  String get savedDaysOpen;

  /// No description provided for @returnTitle.
  ///
  /// In en, this message translates to:
  /// **'We missed you — start gently?'**
  String get returnTitle;

  /// No description provided for @returnBody.
  ///
  /// In en, this message translates to:
  /// **'Nothing you missed needs making up. One small step today is enough.'**
  String get returnBody;

  /// No description provided for @returnTinyWin.
  ///
  /// In en, this message translates to:
  /// **'Drink a glass of water'**
  String get returnTinyWin;

  /// No description provided for @returnNotNow.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get returnNotNow;

  /// No description provided for @returnDone.
  ///
  /// In en, this message translates to:
  /// **'Done — we started gently ✓'**
  String get returnDone;

  /// No description provided for @weeklyPromptTitle.
  ///
  /// In en, this message translates to:
  /// **'Your weekly review is ready'**
  String get weeklyPromptTitle;

  /// No description provided for @weeklyPromptBody.
  ///
  /// In en, this message translates to:
  /// **'A calm look at the week, with no scores and no blame.'**
  String get weeklyPromptBody;

  /// No description provided for @weeklyPromptSnooze.
  ///
  /// In en, this message translates to:
  /// **'Not today'**
  String get weeklyPromptSnooze;

  /// No description provided for @changePassword.
  ///
  /// In en, this message translates to:
  /// **'Change password'**
  String get changePassword;

  /// No description provided for @currentPassword.
  ///
  /// In en, this message translates to:
  /// **'Current password'**
  String get currentPassword;

  /// No description provided for @newPassword.
  ///
  /// In en, this message translates to:
  /// **'New password'**
  String get newPassword;

  /// No description provided for @confirmNewPassword.
  ///
  /// In en, this message translates to:
  /// **'Repeat new password'**
  String get confirmNewPassword;

  /// No description provided for @pwTooShort.
  ///
  /// In en, this message translates to:
  /// **'At least 8 characters'**
  String get pwTooShort;

  /// No description provided for @pwMismatch.
  ///
  /// In en, this message translates to:
  /// **'The two passwords don\'t match'**
  String get pwMismatch;

  /// No description provided for @pwSameAsOld.
  ///
  /// In en, this message translates to:
  /// **'Pick a password different from the current one'**
  String get pwSameAsOld;

  /// No description provided for @pwWrongCurrent.
  ///
  /// In en, this message translates to:
  /// **'The current password is wrong'**
  String get pwWrongCurrent;

  /// No description provided for @pwChanged.
  ///
  /// In en, this message translates to:
  /// **'Password changed ✓'**
  String get pwChanged;

  /// No description provided for @pwFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t change it — check your connection and try again'**
  String get pwFailed;

  /// No description provided for @pwSave.
  ///
  /// In en, this message translates to:
  /// **'Save new password'**
  String get pwSave;

  /// No description provided for @funReminders.
  ///
  /// In en, this message translates to:
  /// **'Friendly nudges'**
  String get funReminders;

  /// No description provided for @funRemindersSub.
  ///
  /// In en, this message translates to:
  /// **'Water, moving and family, with a smile'**
  String get funRemindersSub;

  /// No description provided for @funRemindersNote.
  ///
  /// In en, this message translates to:
  /// **'We stay quiet once you have logged it for the day 🤫'**
  String get funRemindersNote;

  /// No description provided for @waterNudge.
  ///
  /// In en, this message translates to:
  /// **'Drink water'**
  String get waterNudge;

  /// No description provided for @waterNudgeSub.
  ///
  /// In en, this message translates to:
  /// **'A cheeky reminder every few hours'**
  String get waterNudgeSub;

  /// No description provided for @exerciseNudge.
  ///
  /// In en, this message translates to:
  /// **'Time to move'**
  String get exerciseNudge;

  /// No description provided for @exerciseNudgeSub.
  ///
  /// In en, this message translates to:
  /// **'Once a day, at a time you choose'**
  String get exerciseNudgeSub;

  /// No description provided for @silatNudge.
  ///
  /// In en, this message translates to:
  /// **'Call your family'**
  String get silatNudge;

  /// No description provided for @silatNudgeSub.
  ///
  /// In en, this message translates to:
  /// **'Once a week, for silat al-rahim'**
  String get silatNudgeSub;

  /// No description provided for @tryIt.
  ///
  /// In en, this message translates to:
  /// **'Try it'**
  String get tryIt;

  /// No description provided for @every.
  ///
  /// In en, this message translates to:
  /// **'Every'**
  String get every;

  /// No description provided for @every1h.
  ///
  /// In en, this message translates to:
  /// **'1h'**
  String get every1h;

  /// No description provided for @every2h.
  ///
  /// In en, this message translates to:
  /// **'2h'**
  String get every2h;

  /// No description provided for @every3h.
  ///
  /// In en, this message translates to:
  /// **'3h'**
  String get every3h;

  /// No description provided for @fromHour.
  ///
  /// In en, this message translates to:
  /// **'from'**
  String get fromHour;

  /// No description provided for @toHour.
  ///
  /// In en, this message translates to:
  /// **'to'**
  String get toHour;

  /// No description provided for @dailyAt.
  ///
  /// In en, this message translates to:
  /// **'Daily at'**
  String get dailyAt;

  /// No description provided for @skipIfDone.
  ///
  /// In en, this message translates to:
  /// **'(skipped if you already exercised)'**
  String get skipIfDone;

  /// No description provided for @weeklyAt.
  ///
  /// In en, this message translates to:
  /// **'at'**
  String get weeklyAt;

  /// No description provided for @wd1.
  ///
  /// In en, this message translates to:
  /// **'Mon'**
  String get wd1;

  /// No description provided for @wd2.
  ///
  /// In en, this message translates to:
  /// **'Tue'**
  String get wd2;

  /// No description provided for @wd3.
  ///
  /// In en, this message translates to:
  /// **'Wed'**
  String get wd3;

  /// No description provided for @wd4.
  ///
  /// In en, this message translates to:
  /// **'Thu'**
  String get wd4;

  /// No description provided for @wd5.
  ///
  /// In en, this message translates to:
  /// **'Fri'**
  String get wd5;

  /// No description provided for @wd6.
  ///
  /// In en, this message translates to:
  /// **'Sat'**
  String get wd6;

  /// No description provided for @wd7.
  ///
  /// In en, this message translates to:
  /// **'Sun'**
  String get wd7;

  /// No description provided for @relativesTitle.
  ///
  /// In en, this message translates to:
  /// **'Who do you keep ties with?'**
  String get relativesTitle;

  /// No description provided for @addRelative.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get addRelative;

  /// No description provided for @relativesEmpty.
  ///
  /// In en, this message translates to:
  /// **'Add the relatives you want to keep in touch with: mum, grandma, an aunt… We only ever remind you about the people you add.'**
  String get relativesEmpty;

  /// No description provided for @whoToday.
  ///
  /// In en, this message translates to:
  /// **'Who will you reach today?'**
  String get whoToday;

  /// No description provided for @tapToPlan.
  ///
  /// In en, this message translates to:
  /// **'Tap a name to plan today 👆'**
  String get tapToPlan;

  /// No description provided for @rememberInDuaa.
  ///
  /// In en, this message translates to:
  /// **'Remember them in duaa'**
  String get rememberInDuaa;

  /// No description provided for @rahimahullah.
  ///
  /// In en, this message translates to:
  /// **'may Allah have mercy on them'**
  String get rahimahullah;

  /// No description provided for @howWillYouReach.
  ///
  /// In en, this message translates to:
  /// **'How will you reach them?'**
  String get howWillYouReach;

  /// No description provided for @tie_call.
  ///
  /// In en, this message translates to:
  /// **'Called'**
  String get tie_call;

  /// No description provided for @tie_visit.
  ///
  /// In en, this message translates to:
  /// **'Visited'**
  String get tie_visit;

  /// No description provided for @tie_message.
  ///
  /// In en, this message translates to:
  /// **'Messaged'**
  String get tie_message;

  /// No description provided for @tie_duaa.
  ///
  /// In en, this message translates to:
  /// **'Made duaa'**
  String get tie_duaa;

  /// No description provided for @tieDone_call.
  ///
  /// In en, this message translates to:
  /// **'Called ✓'**
  String get tieDone_call;

  /// No description provided for @tieDone_visit.
  ///
  /// In en, this message translates to:
  /// **'Visited ✓'**
  String get tieDone_visit;

  /// No description provided for @tieDone_message.
  ///
  /// In en, this message translates to:
  /// **'Messaged ✓'**
  String get tieDone_message;

  /// No description provided for @tieDone_duaa.
  ///
  /// In en, this message translates to:
  /// **'Duaa ✓'**
  String get tieDone_duaa;

  /// No description provided for @relativeName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get relativeName;

  /// No description provided for @relation.
  ///
  /// In en, this message translates to:
  /// **'Relation'**
  String get relation;

  /// No description provided for @passedAway.
  ///
  /// In en, this message translates to:
  /// **'Passed away (Allah have mercy on them)'**
  String get passedAway;

  /// No description provided for @passedAwaySub.
  ///
  /// In en, this message translates to:
  /// **'Kept for duaa only, never in call reminders'**
  String get passedAwaySub;

  /// No description provided for @rel_mother.
  ///
  /// In en, this message translates to:
  /// **'Mother'**
  String get rel_mother;

  /// No description provided for @rel_father.
  ///
  /// In en, this message translates to:
  /// **'Father'**
  String get rel_father;

  /// No description provided for @rel_grandmother.
  ///
  /// In en, this message translates to:
  /// **'Grandmother'**
  String get rel_grandmother;

  /// No description provided for @rel_grandfather.
  ///
  /// In en, this message translates to:
  /// **'Grandfather'**
  String get rel_grandfather;

  /// No description provided for @rel_sister.
  ///
  /// In en, this message translates to:
  /// **'Sister'**
  String get rel_sister;

  /// No description provided for @rel_brother.
  ///
  /// In en, this message translates to:
  /// **'Brother'**
  String get rel_brother;

  /// No description provided for @rel_maternalAunt.
  ///
  /// In en, this message translates to:
  /// **'Aunt (mother’s side)'**
  String get rel_maternalAunt;

  /// No description provided for @rel_paternalAunt.
  ///
  /// In en, this message translates to:
  /// **'Aunt (father’s side)'**
  String get rel_paternalAunt;

  /// No description provided for @rel_maternalUncle.
  ///
  /// In en, this message translates to:
  /// **'Uncle (mother’s side)'**
  String get rel_maternalUncle;

  /// No description provided for @rel_paternalUncle.
  ///
  /// In en, this message translates to:
  /// **'Uncle (father’s side)'**
  String get rel_paternalUncle;

  /// No description provided for @rel_child.
  ///
  /// In en, this message translates to:
  /// **'Son / daughter'**
  String get rel_child;

  /// No description provided for @rel_cousin.
  ///
  /// In en, this message translates to:
  /// **'Cousin'**
  String get rel_cousin;

  /// No description provided for @rel_otherRelative.
  ///
  /// In en, this message translates to:
  /// **'Relative'**
  String get rel_otherRelative;

  /// No description provided for @insTitle.
  ///
  /// In en, this message translates to:
  /// **'Noticed lately'**
  String get insTitle;

  /// No description provided for @insDismiss.
  ///
  /// In en, this message translates to:
  /// **'Hide for today'**
  String get insDismiss;

  /// No description provided for @insPrayerMissed.
  ///
  /// In en, this message translates to:
  /// **'{p} slipped {n} times in the last 7 days. A gentle reminder after the adhan can help.'**
  String insPrayerMissed(Object n, Object p);

  /// No description provided for @insPrayerStreak.
  ///
  /// In en, this message translates to:
  /// **'All five prayers, {n} days in a row. Masha’Allah, keep it going!'**
  String insPrayerStreak(Object n);

  /// No description provided for @insQuranGap.
  ///
  /// In en, this message translates to:
  /// **'No Quran for {n} days. Even one page today counts.'**
  String insQuranGap(Object n);

  /// No description provided for @insWaterLow.
  ///
  /// In en, this message translates to:
  /// **'About {n} glasses a day lately; your body wants 8.'**
  String insWaterLow(Object n);

  /// No description provided for @insTaskStuck.
  ///
  /// In en, this message translates to:
  /// **'“{t}” has moved forward {n} days. What is the smallest first step?'**
  String insTaskStuck(Object n, Object t);

  /// No description provided for @insMoodSport.
  ///
  /// In en, this message translates to:
  /// **'Your mood is better on days you move. A short walk today?'**
  String get insMoodSport;

  /// No description provided for @insRelativeGap.
  ///
  /// In en, this message translates to:
  /// **'{n} days since you reached {name}. A two-minute call?'**
  String insRelativeGap(Object n, Object name);

  /// No description provided for @insRelativeNever.
  ///
  /// In en, this message translates to:
  /// **'You haven’t marked a call with {name} yet. Today?'**
  String insRelativeNever(Object name);

  /// No description provided for @insActRemindMe.
  ///
  /// In en, this message translates to:
  /// **'Remind me'**
  String get insActRemindMe;

  /// No description provided for @insActOpenQuran.
  ///
  /// In en, this message translates to:
  /// **'Open Quran'**
  String get insActOpenQuran;

  /// No description provided for @insActWaterNudges.
  ///
  /// In en, this message translates to:
  /// **'Water nudges'**
  String get insActWaterNudges;

  /// No description provided for @insActFirstStep.
  ///
  /// In en, this message translates to:
  /// **'Add a first step'**
  String get insActFirstStep;

  /// No description provided for @insActMove.
  ///
  /// In en, this message translates to:
  /// **'Move now'**
  String get insActMove;

  /// No description provided for @insActPlanToday.
  ///
  /// In en, this message translates to:
  /// **'Plan for today'**
  String get insActPlanToday;

  /// No description provided for @coachTitle.
  ///
  /// In en, this message translates to:
  /// **'Coach'**
  String get coachTitle;

  /// No description provided for @coachDisclaimer.
  ///
  /// In en, this message translates to:
  /// **'I am a companion for your day, not a mufti — for a fatwa, ask a scholar you trust.'**
  String get coachDisclaimer;

  /// No description provided for @exportTitle.
  ///
  /// In en, this message translates to:
  /// **'Your data is yours'**
  String get exportTitle;

  /// No description provided for @exportSub.
  ///
  /// In en, this message translates to:
  /// **'Copy everything saved on this phone — your days, settings and notes — as one JSON text you can keep or move anywhere. Nothing is uploaded.'**
  String get exportSub;

  /// No description provided for @exportCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy my data (JSON)'**
  String get exportCopy;

  /// No description provided for @exportDone.
  ///
  /// In en, this message translates to:
  /// **'Copied — paste it somewhere safe.'**
  String get exportDone;

  /// No description provided for @exportScope_all.
  ///
  /// In en, this message translates to:
  /// **'Everything'**
  String get exportScope_all;

  /// No description provided for @exportScope_moneyOnly.
  ///
  /// In en, this message translates to:
  /// **'Money only'**
  String get exportScope_moneyOnly;

  /// No description provided for @exportScope_todayOnly.
  ///
  /// In en, this message translates to:
  /// **'Today only'**
  String get exportScope_todayOnly;

  /// No description provided for @whiteDaysTitle.
  ///
  /// In en, this message translates to:
  /// **'The white days'**
  String get whiteDaysTitle;

  /// No description provided for @whiteDaysToday.
  ///
  /// In en, this message translates to:
  /// **'Today is one of the white days (13-15 Hijri) — a gentle day to fast if you can.'**
  String get whiteDaysToday;

  /// No description provided for @whiteDaysIn.
  ///
  /// In en, this message translates to:
  /// **'Next white day in {days} day(s) — 13-15 of the Hijri month.'**
  String whiteDaysIn(Object days);

  /// No description provided for @sunnahFastingTitle.
  ///
  /// In en, this message translates to:
  /// **'Monday & Thursday fasting'**
  String get sunnahFastingTitle;

  /// No description provided for @sunnahFastingToday.
  ///
  /// In en, this message translates to:
  /// **'Today is a Monday/Thursday — a gentle day to fast if you can.'**
  String get sunnahFastingToday;

  /// No description provided for @sunnahFastingIn.
  ///
  /// In en, this message translates to:
  /// **'Next is {day}, in {days} day(s) — only if you would like to.'**
  String sunnahFastingIn(Object day, Object days);

  /// No description provided for @fastingMonday.
  ///
  /// In en, this message translates to:
  /// **'Monday'**
  String get fastingMonday;

  /// No description provided for @fastingThursday.
  ///
  /// In en, this message translates to:
  /// **'Thursday'**
  String get fastingThursday;

  /// No description provided for @qiblaFrom.
  ///
  /// In en, this message translates to:
  /// **'Qibla from {city}'**
  String qiblaFrom(Object city);

  /// No description provided for @qiblaKm.
  ///
  /// In en, this message translates to:
  /// **'km to Makkah'**
  String get qiblaKm;

  /// No description provided for @qiblaNote.
  ///
  /// In en, this message translates to:
  /// **'Degrees from true north — line the needle up with a compass.'**
  String get qiblaNote;

  /// No description provided for @qiblaN.
  ///
  /// In en, this message translates to:
  /// **'north'**
  String get qiblaN;

  /// No description provided for @qiblaS.
  ///
  /// In en, this message translates to:
  /// **'south'**
  String get qiblaS;

  /// No description provided for @zakatTitle.
  ///
  /// In en, this message translates to:
  /// **'My zakat'**
  String get zakatTitle;

  /// No description provided for @zakatCash.
  ///
  /// In en, this message translates to:
  /// **'Cash and bank'**
  String get zakatCash;

  /// No description provided for @zakatGold.
  ///
  /// In en, this message translates to:
  /// **'Gold and silver (value)'**
  String get zakatGold;

  /// No description provided for @zakatGoods.
  ///
  /// In en, this message translates to:
  /// **'Trade goods (value)'**
  String get zakatGoods;

  /// No description provided for @zakatDebts.
  ///
  /// In en, this message translates to:
  /// **'Debts due'**
  String get zakatDebts;

  /// No description provided for @zakatNisabGold.
  ///
  /// In en, this message translates to:
  /// **'Nisab: gold 85g'**
  String get zakatNisabGold;

  /// No description provided for @zakatNisabSilver.
  ///
  /// In en, this message translates to:
  /// **'Nisab: silver 595g'**
  String get zakatNisabSilver;

  /// No description provided for @zakatGramPrice.
  ///
  /// In en, this message translates to:
  /// **'Price of one gram today'**
  String get zakatGramPrice;

  /// No description provided for @zakatNeedPrice.
  ///
  /// In en, this message translates to:
  /// **'Type today gram price and I will do the maths.'**
  String get zakatNeedPrice;

  /// No description provided for @zakatBelow.
  ///
  /// In en, this message translates to:
  /// **'Below the nisab ({nisab}) — no zakat due on this.'**
  String zakatBelow(Object nisab);

  /// No description provided for @zakatDue.
  ///
  /// In en, this message translates to:
  /// **'Zakat due: {amount} (nisab {nisab}, rate 2.5%).'**
  String zakatDue(Object amount, Object nisab);

  /// No description provided for @zakatNote.
  ///
  /// In en, this message translates to:
  /// **'A calculator, not a fatwa — and nothing you type here is saved.'**
  String get zakatNote;

  /// No description provided for @coachHint.
  ///
  /// In en, this message translates to:
  /// **'Write to your coach…'**
  String get coachHint;

  /// No description provided for @coachClear.
  ///
  /// In en, this message translates to:
  /// **'Clear chat'**
  String get coachClear;

  /// No description provided for @coachHello.
  ///
  /// In en, this message translates to:
  /// **'Hi! I see your numbers from the last two weeks. Ask me anything about your day, your week or a habit you want to build.'**
  String get coachHello;

  /// No description provided for @coachQ1.
  ///
  /// In en, this message translates to:
  /// **'How was my week?'**
  String get coachQ1;

  /// No description provided for @coachQ2.
  ///
  /// In en, this message translates to:
  /// **'I’m busy this week. What should I focus on?'**
  String get coachQ2;

  /// No description provided for @coachQ3.
  ///
  /// In en, this message translates to:
  /// **'Help me be consistent with Fajr'**
  String get coachQ3;

  /// No description provided for @coachPrivacy.
  ///
  /// In en, this message translates to:
  /// **'The coach reads your daily numbers, tasks and moods from the last two weeks. Never your reflections, family or relatives.'**
  String get coachPrivacy;

  /// No description provided for @coachSettingsSub.
  ///
  /// In en, this message translates to:
  /// **'A daily message, a weekly review and a coach you can talk to. Off until you switch it on.'**
  String get coachSettingsSub;

  /// No description provided for @aiThinking.
  ///
  /// In en, this message translates to:
  /// **'Thinking…'**
  String get aiThinking;

  /// No description provided for @aiReviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Your week, in a few lines'**
  String get aiReviewTitle;

  /// No description provided for @aiReviewPitch.
  ///
  /// In en, this message translates to:
  /// **'Let the coach read your week and write you a short review with three small goals.'**
  String get aiReviewPitch;

  /// No description provided for @aiReviewPitchPast.
  ///
  /// In en, this message translates to:
  /// **'No review was written for this week.'**
  String get aiReviewPitchPast;

  /// No description provided for @aiWriteReview.
  ///
  /// In en, this message translates to:
  /// **'Write my week’s review'**
  String get aiWriteReview;

  /// No description provided for @aiRewriteReview.
  ///
  /// In en, this message translates to:
  /// **'Write it again'**
  String get aiRewriteReview;

  /// No description provided for @aiGoals.
  ///
  /// In en, this message translates to:
  /// **'Goals for next week'**
  String get aiGoals;

  /// No description provided for @aiAddGoal.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get aiAddGoal;

  /// No description provided for @aiDoneTask.
  ///
  /// In en, this message translates to:
  /// **'Set as today’s task ✓'**
  String get aiDoneTask;

  /// No description provided for @aiDoneTodo.
  ///
  /// In en, this message translates to:
  /// **'Added to today ✓'**
  String get aiDoneTodo;

  /// No description provided for @aiDoneReminder.
  ///
  /// In en, this message translates to:
  /// **'Reminder on ✓'**
  String get aiDoneReminder;

  /// No description provided for @aiDonePlan.
  ///
  /// In en, this message translates to:
  /// **'Plan started ✓'**
  String get aiDonePlan;

  /// No description provided for @aiDoneRelative.
  ///
  /// In en, this message translates to:
  /// **'Added to today’s plan ✓'**
  String get aiDoneRelative;

  /// No description provided for @aiErrLimit.
  ///
  /// In en, this message translates to:
  /// **'That’s enough coach for today; see you tomorrow 🙂'**
  String get aiErrLimit;

  /// No description provided for @aiErrAccess.
  ///
  /// In en, this message translates to:
  /// **'The coach isn’t available on this account.'**
  String get aiErrAccess;

  /// No description provided for @aiErrOffline.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t reach the coach. Check your connection.'**
  String get aiErrOffline;

  /// No description provided for @aiErrRefusal.
  ///
  /// In en, this message translates to:
  /// **'The coach couldn’t help with that one.'**
  String get aiErrRefusal;

  /// No description provided for @aiErrServer.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Try again in a bit.'**
  String get aiErrServer;

  /// No description provided for @libLink.
  ///
  /// In en, this message translates to:
  /// **'Link (optional)'**
  String get libLink;

  /// No description provided for @libColor.
  ///
  /// In en, this message translates to:
  /// **'Colour'**
  String get libColor;

  /// No description provided for @libAddLink.
  ///
  /// In en, this message translates to:
  /// **'Add a link'**
  String get libAddLink;

  /// No description provided for @libEditLink.
  ///
  /// In en, this message translates to:
  /// **'Change the link'**
  String get libEditLink;

  /// No description provided for @libBadLink.
  ///
  /// In en, this message translates to:
  /// **'That link doesn’t look right. Try e.g. youtube.com/…'**
  String get libBadLink;

  /// No description provided for @libLinkFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t open the link.'**
  String get libLinkFailed;

  /// No description provided for @ocQ_week.
  ///
  /// In en, this message translates to:
  /// **'How was my week?'**
  String get ocQ_week;

  /// No description provided for @ocQ_busy.
  ///
  /// In en, this message translates to:
  /// **'I’m busy. What should I focus on?'**
  String get ocQ_busy;

  /// No description provided for @ocQ_fajr.
  ///
  /// In en, this message translates to:
  /// **'Help me be consistent with Fajr'**
  String get ocQ_fajr;

  /// No description provided for @ocQ_today.
  ///
  /// In en, this message translates to:
  /// **'What should I start my day with?'**
  String get ocQ_today;

  /// No description provided for @ocQ_quran.
  ///
  /// In en, this message translates to:
  /// **'How do I read more Quran?'**
  String get ocQ_quran;

  /// No description provided for @ocQ_down.
  ///
  /// In en, this message translates to:
  /// **'I’m feeling down'**
  String get ocQ_down;

  /// No description provided for @ocQ_family.
  ///
  /// In en, this message translates to:
  /// **'Who should I call today?'**
  String get ocQ_family;

  /// No description provided for @ocWeekEmpty.
  ///
  /// In en, this message translates to:
  /// **'I need a few more days of your journal to say something fair. Keep logging and ask me again in a couple of days 🙂'**
  String get ocWeekEmpty;

  /// No description provided for @ocWeekScore.
  ///
  /// In en, this message translates to:
  /// **'Your last 7 days: {p}% on average, {f} of {fp} fard prayers.'**
  String ocWeekScore(Object f, Object fp, Object p);

  /// No description provided for @ocWeekBest.
  ///
  /// In en, this message translates to:
  /// **'Your strongest habit: {h} ({p}%). Masha’Allah!'**
  String ocWeekBest(Object h, Object p);

  /// No description provided for @ocWeekWeak.
  ///
  /// In en, this message translates to:
  /// **'What needs a little love: {h} ({p}%). One small step at a time.'**
  String ocWeekWeak(Object h, Object p);

  /// No description provided for @ocBusy.
  ///
  /// In en, this message translates to:
  /// **'When the week is heavy, keep the essentials: the five prayers on time, one page of Quran and water through the day. Everything else is a bonus — Allah doesn’t burden a soul beyond what it can bear.'**
  String get ocBusy;

  /// No description provided for @ocBusyTodo.
  ///
  /// In en, this message translates to:
  /// **'One page of Quran'**
  String get ocBusyTodo;

  /// No description provided for @ocFajrCount.
  ///
  /// In en, this message translates to:
  /// **'You prayed Fajr on {n} of the last {m} days you logged.'**
  String ocFajrCount(Object m, Object n);

  /// No description provided for @ocFajrTips.
  ///
  /// In en, this message translates to:
  /// **'Sleep a little earlier, put the alarm away from the bed, and renew your intention before you sleep. Ask someone at home to wake you too.'**
  String get ocFajrTips;

  /// No description provided for @ocFajrTodo.
  ///
  /// In en, this message translates to:
  /// **'Sleep before 11 tonight'**
  String get ocFajrTodo;

  /// No description provided for @ocTodayIntro.
  ///
  /// In en, this message translates to:
  /// **'Here’s what would make today count:'**
  String get ocTodayIntro;

  /// No description provided for @ocTodayPrayers.
  ///
  /// In en, this message translates to:
  /// **'{n} prayers still to log'**
  String ocTodayPrayers(Object n);

  /// No description provided for @ocTodayQuran.
  ///
  /// In en, this message translates to:
  /// **'your Quran portion'**
  String get ocTodayQuran;

  /// No description provided for @ocTodayTask.
  ///
  /// In en, this message translates to:
  /// **'pick one task for today'**
  String get ocTodayTask;

  /// No description provided for @ocTodayWater.
  ///
  /// In en, this message translates to:
  /// **'{n} more glasses of water'**
  String ocTodayWater(Object n);

  /// No description provided for @ocTodayDone.
  ///
  /// In en, this message translates to:
  /// **'You’ve done the essentials today. Alhamdulillah! Maybe some extra dhikr or call someone you love?'**
  String get ocTodayDone;

  /// No description provided for @ocSetTask.
  ///
  /// In en, this message translates to:
  /// **'Set today’s task'**
  String get ocSetTask;

  /// No description provided for @ocQuran.
  ///
  /// In en, this message translates to:
  /// **'You read about {a} pages a day lately. Try {n} a day this week; small and steady beats big and rare.'**
  String ocQuran(Object a, Object n);

  /// No description provided for @ocQuranTodo.
  ///
  /// In en, this message translates to:
  /// **'Read {n} pages of Quran'**
  String ocQuranTodo(Object n);

  /// No description provided for @ocDown.
  ///
  /// In en, this message translates to:
  /// **'I’m sorry it’s heavy today. Take a breath, make wudu, pray two rak‘as and talk to Allah. Then talk to someone you trust.'**
  String get ocDown;

  /// No description provided for @ocFamily.
  ///
  /// In en, this message translates to:
  /// **'How about {name} today? A two-minute call can light up their day.'**
  String ocFamily(Object name);

  /// No description provided for @ocFamilyNone.
  ///
  /// In en, this message translates to:
  /// **'Add the relatives you want to keep in touch with, and I’ll suggest who to call.'**
  String get ocFamilyNone;

  /// No description provided for @ocUnknown.
  ///
  /// In en, this message translates to:
  /// **'I didn’t catch that. Try one of the questions below.'**
  String get ocUnknown;

  /// No description provided for @ocNeedAi.
  ///
  /// In en, this message translates to:
  /// **'I can answer the questions below right now. For anything else, the smart coach (AI) needs to be switched on in Settings.'**
  String get ocNeedAi;

  /// No description provided for @ocMoveReminder.
  ///
  /// In en, this message translates to:
  /// **'Exercise reminder'**
  String get ocMoveReminder;

  /// No description provided for @ocOpenFamily.
  ///
  /// In en, this message translates to:
  /// **'Open family'**
  String get ocOpenFamily;

  /// No description provided for @ocNudgeNoticed.
  ///
  /// In en, this message translates to:
  /// **'Noticed lately'**
  String get ocNudgeNoticed;

  /// No description provided for @ocNudgeMorningT.
  ///
  /// In en, this message translates to:
  /// **'Good morning ☀'**
  String get ocNudgeMorningT;

  /// No description provided for @ocNudgeMorning1.
  ///
  /// In en, this message translates to:
  /// **'Start with one small win: your morning azkar and one clear task for today.'**
  String get ocNudgeMorning1;

  /// No description provided for @ocNudgeMorning2.
  ///
  /// In en, this message translates to:
  /// **'Renew your intention for the day; even work and food can be worship.'**
  String get ocNudgeMorning2;

  /// No description provided for @ocNudgeMorning3.
  ///
  /// In en, this message translates to:
  /// **'A glass of water and a page of Quran before the day runs away with you.'**
  String get ocNudgeMorning3;

  /// No description provided for @ocNudgeNoonT.
  ///
  /// In en, this message translates to:
  /// **'Midday check-in'**
  String get ocNudgeNoonT;

  /// No description provided for @ocNudgeNoon1.
  ///
  /// In en, this message translates to:
  /// **'How’s your task going? One more step before Asr.'**
  String get ocNudgeNoon1;

  /// No description provided for @ocNudgeNoon2.
  ///
  /// In en, this message translates to:
  /// **'Water break! Your body is about 60% of it.'**
  String get ocNudgeNoon2;

  /// No description provided for @ocNudgeNoon3.
  ///
  /// In en, this message translates to:
  /// **'A page of Quran between work blocks resets the mind.'**
  String get ocNudgeNoon3;

  /// No description provided for @ocNudgeNightT.
  ///
  /// In en, this message translates to:
  /// **'Before you sleep'**
  String get ocNudgeNightT;

  /// No description provided for @ocNudgeNight1.
  ///
  /// In en, this message translates to:
  /// **'Evening azkar, then two lines in your reflection: what went well, what to fix tomorrow.'**
  String get ocNudgeNight1;

  /// No description provided for @ocNudgeNight2.
  ///
  /// In en, this message translates to:
  /// **'Forgive, let go and sleep early for Fajr.'**
  String get ocNudgeNight2;

  /// No description provided for @ocNudgeNight3.
  ///
  /// In en, this message translates to:
  /// **'Thank Allah for three things from today.'**
  String get ocNudgeNight3;

  /// No description provided for @orFard.
  ///
  /// In en, this message translates to:
  /// **'You prayed {f} of {fp} fard prayers.'**
  String orFard(Object f, Object fp);

  /// No description provided for @orBest.
  ///
  /// In en, this message translates to:
  /// **'Your most consistent habit: {h} ({p}%).'**
  String orBest(Object h, Object p);

  /// No description provided for @orQuran.
  ///
  /// In en, this message translates to:
  /// **'You read {n} pages of Quran.'**
  String orQuran(Object n);

  /// No description provided for @orStreak.
  ///
  /// In en, this message translates to:
  /// **'{n} days in a row with all five prayers.'**
  String orStreak(Object n);

  /// No description provided for @orFocus.
  ///
  /// In en, this message translates to:
  /// **'{h} was at {p}% this week.'**
  String orFocus(Object h, Object p);

  /// No description provided for @orGoalPrayers.
  ///
  /// In en, this message translates to:
  /// **'Pray each prayer within 20 minutes of the adhan'**
  String get orGoalPrayers;

  /// No description provided for @orGoalQuran.
  ///
  /// In en, this message translates to:
  /// **'One page of Quran after Fajr'**
  String get orGoalQuran;

  /// No description provided for @orGoalAzkar.
  ///
  /// In en, this message translates to:
  /// **'Morning and evening azkar, even short'**
  String get orGoalAzkar;

  /// No description provided for @orGoalTask.
  ///
  /// In en, this message translates to:
  /// **'Write one main task each morning'**
  String get orGoalTask;

  /// No description provided for @orGoalWater.
  ///
  /// In en, this message translates to:
  /// **'A glass of water with every prayer'**
  String get orGoalWater;

  /// No description provided for @orGoalFitness.
  ///
  /// In en, this message translates to:
  /// **'Walk 15 minutes, three days this week'**
  String get orGoalFitness;

  /// No description provided for @orGoalFamily.
  ///
  /// In en, this message translates to:
  /// **'Call one relative this week'**
  String get orGoalFamily;

  /// No description provided for @orGoalKnowledge.
  ///
  /// In en, this message translates to:
  /// **'Ten minutes of learning a day'**
  String get orGoalKnowledge;

  /// No description provided for @orTitleGreat.
  ///
  /// In en, this message translates to:
  /// **'A strong week, masha’Allah'**
  String get orTitleGreat;

  /// No description provided for @orTitleGood.
  ///
  /// In en, this message translates to:
  /// **'A good week with room to grow'**
  String get orTitleGood;

  /// No description provided for @orTitleStart.
  ///
  /// In en, this message translates to:
  /// **'A fresh start next week'**
  String get orTitleStart;

  /// No description provided for @coachSmart.
  ///
  /// In en, this message translates to:
  /// **'Smart coach (AI)'**
  String get coachSmart;

  /// No description provided for @coachSmartSub.
  ///
  /// In en, this message translates to:
  /// **'For questions you type yourself. The questions above work without it.'**
  String get coachSmartSub;

  /// No description provided for @lcTitle.
  ///
  /// In en, this message translates to:
  /// **'Offline coach'**
  String get lcTitle;

  /// No description provided for @lcPitch.
  ///
  /// In en, this message translates to:
  /// **'Ask the coach anything, or tell it what you did today and it logs it. It works inside your phone, without internet. You download a model once.'**
  String get lcPitch;

  /// No description provided for @lcDownload.
  ///
  /// In en, this message translates to:
  /// **'⬇ Download ({gb} GB)'**
  String lcDownload(Object gb);

  /// No description provided for @lcDownloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading…'**
  String get lcDownloading;

  /// No description provided for @lcDownloadingPct.
  ///
  /// In en, this message translates to:
  /// **'Downloading… {p}%'**
  String lcDownloadingPct(Object p);

  /// No description provided for @lcLoading.
  ///
  /// In en, this message translates to:
  /// **'Waking the coach up… (a few seconds)'**
  String get lcLoading;

  /// No description provided for @lcError.
  ///
  /// In en, this message translates to:
  /// **'That didn’t work. Check your connection and free space, then try again.'**
  String get lcError;

  /// No description provided for @lcRetry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get lcRetry;

  /// No description provided for @lcFailed.
  ///
  /// In en, this message translates to:
  /// **'The offline coach couldn’t answer. Try a shorter question.'**
  String get lcFailed;

  /// No description provided for @lcRemove.
  ///
  /// In en, this message translates to:
  /// **'Delete the model'**
  String get lcRemove;

  /// No description provided for @lcKeepOpen.
  ///
  /// In en, this message translates to:
  /// **'Use Wi-Fi and keep the app open until it finishes. If it stops, it carries on from where it was. Needs 6 GB of RAM or more.'**
  String get lcKeepOpen;

  /// No description provided for @lcPrivacy.
  ///
  /// In en, this message translates to:
  /// **'The model answers inside your phone; your questions aren’t sent to any AI service. The chat is saved in your account with the rest of your journal.'**
  String get lcPrivacy;

  /// No description provided for @lcStartWalk.
  ///
  /// In en, this message translates to:
  /// **'Start the walking plan'**
  String get lcStartWalk;

  /// No description provided for @lcChoose.
  ///
  /// In en, this message translates to:
  /// **'Choose a model to download'**
  String get lcChoose;

  /// No description provided for @lcNoteNile3.
  ///
  /// In en, this message translates to:
  /// **'Egyptian and Arabizi, on Qwen 2.5: lighter and follows instructions well.'**
  String get lcNoteNile3;

  /// No description provided for @lcNoteNile.
  ///
  /// In en, this message translates to:
  /// **'Trained on Egyptian Arabic: speaks Masri most naturally.'**
  String get lcNoteNile;

  /// No description provided for @lcNoteGemma.
  ///
  /// In en, this message translates to:
  /// **'Google’s newest small model: sharper in general, but its Arabic leans formal.'**
  String get lcNoteGemma;

  /// No description provided for @lcNoteGemma4.
  ///
  /// In en, this message translates to:
  /// **'The same model as in Google AI Edge Gallery: the smartest here, slower and 5 GB. Fine on 12–16 GB RAM.'**
  String get lcNoteGemma4;

  /// No description provided for @lcManage.
  ///
  /// In en, this message translates to:
  /// **'Models on your phone'**
  String get lcManage;

  /// No description provided for @lcCustom.
  ///
  /// In en, this message translates to:
  /// **'Added by you'**
  String get lcCustom;

  /// No description provided for @lcDownloadAny.
  ///
  /// In en, this message translates to:
  /// **'⬇ Download'**
  String get lcDownloadAny;

  /// No description provided for @lcOnPhone.
  ///
  /// In en, this message translates to:
  /// **'✓ On your phone · {gb} GB'**
  String lcOnPhone(Object gb);

  /// No description provided for @lcRemoveOne.
  ///
  /// In en, this message translates to:
  /// **'Delete {m} from your phone? You can download it again later.'**
  String lcRemoveOne(Object m);

  /// No description provided for @lcForget.
  ///
  /// In en, this message translates to:
  /// **'Remove from list'**
  String get lcForget;

  /// No description provided for @lcForgetAsk.
  ///
  /// In en, this message translates to:
  /// **'Remove {m} from the list and delete its file?'**
  String lcForgetAsk(Object m);

  /// No description provided for @lcAddTitle.
  ///
  /// In en, this message translates to:
  /// **'Add any model'**
  String get lcAddTitle;

  /// No description provided for @lcAddHint.
  ///
  /// In en, this message translates to:
  /// **'Paste a link to a .gguf file from Hugging Face (open the file page and copy its link). Q4_K_M files of 1B–4B models suit phones best.'**
  String get lcAddHint;

  /// No description provided for @lcAdd.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get lcAdd;

  /// No description provided for @lcBadLink.
  ///
  /// In en, this message translates to:
  /// **'This isn’t a link to a .gguf file.'**
  String get lcBadLink;

  /// No description provided for @lcAddWarn.
  ///
  /// In en, this message translates to:
  /// **'Big models (over ~4 GB) may not run on phones with 8 GB RAM or less. Some models don’t answer well in Egyptian Arabic.'**
  String get lcAddWarn;

  /// No description provided for @askMode.
  ///
  /// In en, this message translates to:
  /// **'💬 Ask'**
  String get askMode;

  /// No description provided for @logMode.
  ///
  /// In en, this message translates to:
  /// **'📝 Log what I did'**
  String get logMode;

  /// No description provided for @logHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. I prayed Asr, read 2 pages, spent 10 riyals on lunch… (tap the keyboard mic to speak)'**
  String get logHint;

  /// No description provided for @logIntro.
  ///
  /// In en, this message translates to:
  /// **'Here’s what I understood. Shall I save it to today’s page?'**
  String get logIntro;

  /// No description provided for @logNothing.
  ///
  /// In en, this message translates to:
  /// **'I couldn’t find anything to log. Try something like: I prayed Asr and drank 2 glasses of water.'**
  String get logNothing;

  /// No description provided for @logConfirm.
  ///
  /// In en, this message translates to:
  /// **'✓ Save to today'**
  String get logConfirm;

  /// No description provided for @logSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved to today’s page ✓'**
  String get logSaved;

  /// No description provided for @logPrayer.
  ///
  /// In en, this message translates to:
  /// **'🕌 {p} prayed'**
  String logPrayer(Object p);

  /// No description provided for @logPrayerLate.
  ///
  /// In en, this message translates to:
  /// **'🕌 {p} prayed (late)'**
  String logPrayerLate(Object p);

  /// No description provided for @logPrayerUnfocused.
  ///
  /// In en, this message translates to:
  /// **'🕌 {p} prayed, without much focus'**
  String logPrayerUnfocused(Object p);

  /// No description provided for @logQuran.
  ///
  /// In en, this message translates to:
  /// **'📖 {n} pages of Quran'**
  String logQuran(Object n);

  /// No description provided for @logWater.
  ///
  /// In en, this message translates to:
  /// **'💧 {n} glasses of water'**
  String logWater(Object n);

  /// No description provided for @logExercise.
  ///
  /// In en, this message translates to:
  /// **'🏃 {n} minutes of exercise{a}'**
  String logExercise(Object a, Object n);

  /// No description provided for @logTodo.
  ///
  /// In en, this message translates to:
  /// **'☐ To do: {t}'**
  String logTodo(Object t);

  /// No description provided for @logSpent.
  ///
  /// In en, this message translates to:
  /// **'💸 {n} spent on {w}'**
  String logSpent(Object n, Object w);

  /// No description provided for @logNoteUnfocused.
  ///
  /// In en, this message translates to:
  /// **'{p}: I wasn’t very focused.'**
  String logNoteUnfocused(Object p);

  /// No description provided for @xOfY.
  ///
  /// In en, this message translates to:
  /// **'{x} of {y}'**
  String xOfY(Object x, Object y);

  /// No description provided for @dayAtGlance.
  ///
  /// In en, this message translates to:
  /// **'Today at a glance'**
  String get dayAtGlance;

  /// No description provided for @backToOverview.
  ///
  /// In en, this message translates to:
  /// **'Today\'s page'**
  String get backToOverview;

  /// No description provided for @viewRoom.
  ///
  /// In en, this message translates to:
  /// **'Room'**
  String get viewRoom;

  /// No description provided for @viewCards.
  ///
  /// In en, this message translates to:
  /// **'Cards'**
  String get viewCards;

  /// No description provided for @pickDate.
  ///
  /// In en, this message translates to:
  /// **'Pick a day'**
  String get pickDate;

  /// No description provided for @viewFull.
  ///
  /// In en, this message translates to:
  /// **'Full page'**
  String get viewFull;

  /// No description provided for @thisWeekUnits.
  ///
  /// In en, this message translates to:
  /// **'units this week'**
  String get thisWeekUnits;

  /// No description provided for @noWorkoutsYet.
  ///
  /// In en, this message translates to:
  /// **'No workouts logged this week yet'**
  String get noWorkoutsYet;

  /// No description provided for @fromYesterday.
  ///
  /// In en, this message translates to:
  /// **'from yesterday'**
  String get fromYesterday;

  /// No description provided for @moveToTomorrow.
  ///
  /// In en, this message translates to:
  /// **'Move to tomorrow'**
  String get moveToTomorrow;

  /// No description provided for @movedToTomorrow.
  ///
  /// In en, this message translates to:
  /// **'Moved to tomorrow'**
  String get movedToTomorrow;

  /// No description provided for @myTasks.
  ///
  /// In en, this message translates to:
  /// **'Task of the day — history'**
  String get myTasks;

  /// No description provided for @tasksAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get tasksAll;

  /// No description provided for @tasksOpen.
  ///
  /// In en, this message translates to:
  /// **'Still open'**
  String get tasksOpen;

  /// No description provided for @tasksFinished.
  ///
  /// In en, this message translates to:
  /// **'Finished'**
  String get tasksFinished;

  /// No description provided for @finishedThisWeek.
  ///
  /// In en, this message translates to:
  /// **'You finished {n} this week — gently does it'**
  String finishedThisWeek(Object n);

  /// No description provided for @taskDone.
  ///
  /// In en, this message translates to:
  /// **'done'**
  String get taskDone;

  /// No description provided for @taskNotDone.
  ///
  /// In en, this message translates to:
  /// **'not done'**
  String get taskNotDone;

  /// No description provided for @addToLibrary.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get addToLibrary;

  /// No description provided for @libraryEmpty.
  ///
  /// In en, this message translates to:
  /// **'Add a book, course or series you want to finish — log a little every day ✍️'**
  String get libraryEmpty;

  /// No description provided for @finishedItems.
  ///
  /// In en, this message translates to:
  /// **'Finished'**
  String get finishedItems;

  /// No description provided for @markFinished.
  ///
  /// In en, this message translates to:
  /// **'Mark as finished'**
  String get markFinished;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @moveUp.
  ///
  /// In en, this message translates to:
  /// **'Move up'**
  String get moveUp;

  /// No description provided for @unitPages.
  ///
  /// In en, this message translates to:
  /// **'pages'**
  String get unitPages;

  /// No description provided for @unitLessons.
  ///
  /// In en, this message translates to:
  /// **'lessons'**
  String get unitLessons;

  /// No description provided for @unitEpisodes.
  ///
  /// In en, this message translates to:
  /// **'episodes'**
  String get unitEpisodes;

  /// No description provided for @lib_book.
  ///
  /// In en, this message translates to:
  /// **'Book'**
  String get lib_book;

  /// No description provided for @lib_course.
  ///
  /// In en, this message translates to:
  /// **'Course'**
  String get lib_course;

  /// No description provided for @lib_series.
  ///
  /// In en, this message translates to:
  /// **'Series'**
  String get lib_series;

  /// No description provided for @lib_podcast.
  ///
  /// In en, this message translates to:
  /// **'Podcast'**
  String get lib_podcast;

  /// No description provided for @libTitle.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get libTitle;

  /// No description provided for @libAuthor.
  ///
  /// In en, this message translates to:
  /// **'Author'**
  String get libAuthor;

  /// No description provided for @libBy.
  ///
  /// In en, this message translates to:
  /// **'Instructor / channel'**
  String get libBy;

  /// No description provided for @libTotal.
  ///
  /// In en, this message translates to:
  /// **'How many {unit}?'**
  String libTotal(Object unit);

  /// No description provided for @libNeedTitleTotal.
  ///
  /// In en, this message translates to:
  /// **'Write a title and how many in total'**
  String get libNeedTitleTotal;

  /// No description provided for @mySports.
  ///
  /// In en, this message translates to:
  /// **'My sports'**
  String get mySports;

  /// No description provided for @newSport.
  ///
  /// In en, this message translates to:
  /// **'New sport'**
  String get newSport;

  /// No description provided for @sportName.
  ///
  /// In en, this message translates to:
  /// **'Sport name'**
  String get sportName;

  /// No description provided for @minShort.
  ///
  /// In en, this message translates to:
  /// **'min'**
  String get minShort;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @swimming.
  ///
  /// In en, this message translates to:
  /// **'Swimming'**
  String get swimming;

  /// No description provided for @football.
  ///
  /// In en, this message translates to:
  /// **'Football'**
  String get football;

  /// No description provided for @stretching.
  ///
  /// In en, this message translates to:
  /// **'Stretching'**
  String get stretching;

  /// No description provided for @homeWorkout.
  ///
  /// In en, this message translates to:
  /// **'Home workout'**
  String get homeWorkout;

  /// No description provided for @pickPlan.
  ///
  /// In en, this message translates to:
  /// **'Pick a ready training plan'**
  String get pickPlan;

  /// No description provided for @pickPlanSub.
  ///
  /// In en, this message translates to:
  /// **'Running, walking, swimming, home workouts…'**
  String get pickPlanSub;

  /// No description provided for @trainingPlans.
  ///
  /// In en, this message translates to:
  /// **'Training plans'**
  String get trainingPlans;

  /// No description provided for @changePlan.
  ///
  /// In en, this message translates to:
  /// **'Change plan'**
  String get changePlan;

  /// No description provided for @sessionOf.
  ///
  /// In en, this message translates to:
  /// **'{n} of {t} sessions done'**
  String sessionOf(Object n, Object t);

  /// No description provided for @todaySession.
  ///
  /// In en, this message translates to:
  /// **'Next session'**
  String get todaySession;

  /// No description provided for @sessionDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get sessionDone;

  /// No description provided for @planComplete.
  ///
  /// In en, this message translates to:
  /// **'Plan complete — well done! 💪'**
  String get planComplete;

  /// No description provided for @startPlan.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get startPlan;

  /// No description provided for @nSessions.
  ///
  /// In en, this message translates to:
  /// **'{n} sessions'**
  String nSessions(Object n);

  /// No description provided for @startKhatma.
  ///
  /// In en, this message translates to:
  /// **'Start a Khatma plan'**
  String get startKhatma;

  /// No description provided for @startKhatmaSub.
  ///
  /// In en, this message translates to:
  /// **'Choose how many days and we\'ll tell you today\'s portion'**
  String get startKhatmaSub;

  /// No description provided for @khatmaPlan.
  ///
  /// In en, this message translates to:
  /// **'Khatma plan'**
  String get khatmaPlan;

  /// No description provided for @finishIn.
  ///
  /// In en, this message translates to:
  /// **'Finish the Quran in'**
  String get finishIn;

  /// No description provided for @nDays.
  ///
  /// In en, this message translates to:
  /// **'{n} days'**
  String nDays(Object n);

  /// No description provided for @startFromJuz.
  ///
  /// In en, this message translates to:
  /// **'Start from Juz'**
  String get startFromJuz;

  /// No description provided for @perDayHint.
  ///
  /// In en, this message translates to:
  /// **'That\'s about {n} pages a day ✍️'**
  String perDayHint(Object n);

  /// No description provided for @savePlan.
  ///
  /// In en, this message translates to:
  /// **'Save plan'**
  String get savePlan;

  /// No description provided for @stopPlan.
  ///
  /// In en, this message translates to:
  /// **'Stop plan'**
  String get stopPlan;

  /// No description provided for @editPlan.
  ///
  /// In en, this message translates to:
  /// **'Edit plan'**
  String get editPlan;

  /// No description provided for @reachedPage.
  ///
  /// In en, this message translates to:
  /// **'You reached page {p} · Juz {j}'**
  String reachedPage(Object j, Object p);

  /// No description provided for @khatmaDone.
  ///
  /// In en, this message translates to:
  /// **'Khatma complete — Alhamdulillah! 🎉'**
  String get khatmaDone;

  /// No description provided for @daysLeftPages.
  ///
  /// In en, this message translates to:
  /// **'{d} days left · {n} pages to go'**
  String daysLeftPages(Object d, Object n);

  /// No description provided for @todayPortion.
  ///
  /// In en, this message translates to:
  /// **'Today\'s portion'**
  String get todayPortion;

  /// No description provided for @ofGoal.
  ///
  /// In en, this message translates to:
  /// **'{n} of {g} pages'**
  String ofGoal(Object g, Object n);

  /// No description provided for @salawat.
  ///
  /// In en, this message translates to:
  /// **'Salawat on the Prophet ﷺ'**
  String get salawat;

  /// No description provided for @tap.
  ///
  /// In en, this message translates to:
  /// **'tap'**
  String get tap;

  /// No description provided for @salawatHint.
  ///
  /// In en, this message translates to:
  /// **'Tap to add one, press and hold to undo one'**
  String get salawatHint;

  /// No description provided for @holdToEdit.
  ///
  /// In en, this message translates to:
  /// **'Press and hold to edit'**
  String get holdToEdit;

  /// No description provided for @holdToDelete.
  ///
  /// In en, this message translates to:
  /// **'Press and hold to delete'**
  String get holdToDelete;

  /// No description provided for @holdToUndo.
  ///
  /// In en, this message translates to:
  /// **'Press and hold to undo'**
  String get holdToUndo;

  /// No description provided for @dayDetails.
  ///
  /// In en, this message translates to:
  /// **'Day details'**
  String get dayDetails;

  /// No description provided for @reflection.
  ///
  /// In en, this message translates to:
  /// **'Today\'s reflection'**
  String get reflection;

  /// No description provided for @reflectionHint.
  ///
  /// In en, this message translates to:
  /// **'Write a line or two…'**
  String get reflectionHint;

  /// No description provided for @reflect0.
  ///
  /// In en, this message translates to:
  /// **'What are you grateful for today?'**
  String get reflect0;

  /// No description provided for @reflect1.
  ///
  /// In en, this message translates to:
  /// **'What is one thing you want to do better tomorrow?'**
  String get reflect1;

  /// No description provided for @reflect2.
  ///
  /// In en, this message translates to:
  /// **'Which moment today brought you closer to Allah?'**
  String get reflect2;

  /// No description provided for @reflect3.
  ///
  /// In en, this message translates to:
  /// **'Who did you make happy today?'**
  String get reflect3;

  /// No description provided for @reflect4.
  ///
  /// In en, this message translates to:
  /// **'What did you learn today?'**
  String get reflect4;

  /// No description provided for @reflect5.
  ///
  /// In en, this message translates to:
  /// **'What made your heart calm today?'**
  String get reflect5;

  /// No description provided for @reflect6.
  ///
  /// In en, this message translates to:
  /// **'Which dua do you want to hold on to this week?'**
  String get reflect6;

  /// No description provided for @fridayTitle.
  ///
  /// In en, this message translates to:
  /// **'Friday sunnahs'**
  String get fridayTitle;

  /// No description provided for @fridaySub.
  ///
  /// In en, this message translates to:
  /// **'Send abundant salawat on the Prophet ﷺ today'**
  String get fridaySub;

  /// No description provided for @friday_kahf.
  ///
  /// In en, this message translates to:
  /// **'Read Surah Al-Kahf'**
  String get friday_kahf;

  /// No description provided for @friday_ghusl.
  ///
  /// In en, this message translates to:
  /// **'Ghusl & perfume'**
  String get friday_ghusl;

  /// No description provided for @friday_dua.
  ///
  /// In en, this message translates to:
  /// **'Dua in the last hour before Maghrib'**
  String get friday_dua;

  /// No description provided for @seasonTitle.
  ///
  /// In en, this message translates to:
  /// **'Islamic seasons look'**
  String get seasonTitle;

  /// No description provided for @seasonSub.
  ///
  /// In en, this message translates to:
  /// **'Changes by itself at maghrib in your city'**
  String get seasonSub;

  /// No description provided for @rewardTermTitle.
  ///
  /// In en, this message translates to:
  /// **'What to call your counter'**
  String get rewardTermTitle;

  /// No description provided for @rewardTermSub.
  ///
  /// In en, this message translates to:
  /// **'Pick the word you would like for daily encouragement'**
  String get rewardTermSub;

  /// No description provided for @rewardTermNote.
  ///
  /// In en, this message translates to:
  /// **'Reward is with Allah alone — this counter is only for keeping track and encouragement, not for counting thawab.'**
  String get rewardTermNote;

  /// No description provided for @madhabTitle.
  ///
  /// In en, this message translates to:
  /// **'When does Asr begin for you?'**
  String get madhabTitle;

  /// No description provided for @madhabSub.
  ///
  /// In en, this message translates to:
  /// **'The four Sunni schools agree on every prayer time except this one.'**
  String get madhabSub;

  /// No description provided for @madhabShafi.
  ///
  /// In en, this message translates to:
  /// **'Shafi’i, Maliki or Hanbali'**
  String get madhabShafi;

  /// No description provided for @madhabHanafi.
  ///
  /// In en, this message translates to:
  /// **'Hanafi'**
  String get madhabHanafi;

  /// No description provided for @madhabShafiHint.
  ///
  /// In en, this message translates to:
  /// **'Shadow as long as the object itself — the earlier time.'**
  String get madhabShafiHint;

  /// No description provided for @madhabHanafiHint.
  ///
  /// In en, this message translates to:
  /// **'Shadow twice the object — later, by about 25 to 40 minutes on a summer afternoon.'**
  String get madhabHanafiHint;

  /// No description provided for @madhabNote.
  ///
  /// In en, this message translates to:
  /// **'Nothing changes until you choose. If you are not sure, ask someone you trust rather than guessing from this screen.'**
  String get madhabNote;

  /// No description provided for @highLatTitle.
  ///
  /// In en, this message translates to:
  /// **'Fajr and Isha where the night never gets fully dark'**
  String get highLatTitle;

  /// No description provided for @highLatAuto.
  ///
  /// In en, this message translates to:
  /// **'Choose for my location'**
  String get highLatAuto;

  /// No description provided for @highLatMiddle.
  ///
  /// In en, this message translates to:
  /// **'Middle of the night'**
  String get highLatMiddle;

  /// No description provided for @highLatSeventh.
  ///
  /// In en, this message translates to:
  /// **'A seventh of the night'**
  String get highLatSeventh;

  /// No description provided for @highLatTwilight.
  ///
  /// In en, this message translates to:
  /// **'From the twilight angle'**
  String get highLatTwilight;

  /// No description provided for @highLatNote.
  ///
  /// In en, this message translates to:
  /// **'Only matters far north or far south. Your times were already using the middle-of-the-night rule.'**
  String get highLatNote;

  /// No description provided for @calcMethodTitle.
  ///
  /// In en, this message translates to:
  /// **'Calculation method'**
  String get calcMethodTitle;

  /// No description provided for @calcMethodSub.
  ///
  /// In en, this message translates to:
  /// **'Which authority\'s angles set Fajr and Isha. Your city\'s method is the default.'**
  String get calcMethodSub;

  /// No description provided for @calcMethodAuto.
  ///
  /// In en, this message translates to:
  /// **'My city\'s method'**
  String get calcMethodAuto;

  /// No description provided for @calcMethodUmmAlQura.
  ///
  /// In en, this message translates to:
  /// **'Umm al-Qura (Makkah)'**
  String get calcMethodUmmAlQura;

  /// No description provided for @calcMethodMwl.
  ///
  /// In en, this message translates to:
  /// **'Muslim World League'**
  String get calcMethodMwl;

  /// No description provided for @calcMethodEgyptian.
  ///
  /// In en, this message translates to:
  /// **'Egyptian Authority'**
  String get calcMethodEgyptian;

  /// No description provided for @calcMethodKarachi.
  ///
  /// In en, this message translates to:
  /// **'Karachi'**
  String get calcMethodKarachi;

  /// No description provided for @calcMethodIsna.
  ///
  /// In en, this message translates to:
  /// **'ISNA (North America)'**
  String get calcMethodIsna;

  /// No description provided for @calcMethodDubai.
  ///
  /// In en, this message translates to:
  /// **'Dubai / Gulf'**
  String get calcMethodDubai;

  /// No description provided for @calcMethodKuwait.
  ///
  /// In en, this message translates to:
  /// **'Kuwait'**
  String get calcMethodKuwait;

  /// No description provided for @calcMethodQatar.
  ///
  /// In en, this message translates to:
  /// **'Qatar'**
  String get calcMethodQatar;

  /// No description provided for @calcMethodTurkey.
  ///
  /// In en, this message translates to:
  /// **'Turkey (Diyanet)'**
  String get calcMethodTurkey;

  /// No description provided for @calcMethodNote.
  ///
  /// In en, this message translates to:
  /// **'Nothing changes until you choose. If your mosque follows a particular method, pick that one; otherwise your city\'s method is fine.'**
  String get calcMethodNote;

  /// No description provided for @wellbeingTitle.
  ///
  /// In en, this message translates to:
  /// **'My time in my notebook'**
  String get wellbeingTitle;

  /// No description provided for @wellbeingSub.
  ///
  /// In en, this message translates to:
  /// **'A gentle look at the time you spend here — only if you want it.'**
  String get wellbeingSub;

  /// No description provided for @wellbeingSwitch.
  ///
  /// In en, this message translates to:
  /// **'Keep a gentle note of my time here'**
  String get wellbeingSwitch;

  /// No description provided for @wellbeingNote.
  ///
  /// In en, this message translates to:
  /// **'Off unless you turn it on. It only ever sees time inside this app — never other apps — stays on this phone, is never backed up, scored, or shown to the coach, and you can clear it any time.'**
  String get wellbeingNote;

  /// No description provided for @wellbeingClear.
  ///
  /// In en, this message translates to:
  /// **'Clear this data'**
  String get wellbeingClear;

  /// No description provided for @settingsSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search settings…'**
  String get settingsSearchHint;

  /// No description provided for @settingsSearchEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing here matches that yet. Try another word — everything is still below when you clear the search.'**
  String get settingsSearchEmpty;

  /// No description provided for @settingsSearchClear.
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get settingsSearchClear;

  /// No description provided for @hideNumbersTitle.
  ///
  /// In en, this message translates to:
  /// **'Without numbers'**
  String get hideNumbersTitle;

  /// No description provided for @hideNumbersSub.
  ///
  /// In en, this message translates to:
  /// **'For days when scores feel like pressure.'**
  String get hideNumbersSub;

  /// No description provided for @hideNumbersSwitch.
  ///
  /// In en, this message translates to:
  /// **'Hide score, streak and level numbers'**
  String get hideNumbersSwitch;

  /// No description provided for @hideNumbersNote.
  ///
  /// In en, this message translates to:
  /// **'The ring, the bar and the encouragement stay — only the digits step aside. Nothing about tracking changes, and you can bring them back any time.'**
  String get hideNumbersNote;

  /// No description provided for @changeCategory.
  ///
  /// In en, this message translates to:
  /// **'Change the category'**
  String get changeCategory;

  /// No description provided for @quietSwitch.
  ///
  /// In en, this message translates to:
  /// **'Don\'t message me between two times'**
  String get quietSwitch;

  /// No description provided for @quietFrom.
  ///
  /// In en, this message translates to:
  /// **'From'**
  String get quietFrom;

  /// No description provided for @quietTo.
  ///
  /// In en, this message translates to:
  /// **'Until'**
  String get quietTo;

  /// No description provided for @quietWhat.
  ///
  /// In en, this message translates to:
  /// **'Nothing will reach you in these hours — not even a reminder to pray. Nothing is saved up for the morning either.'**
  String get quietWhat;

  /// No description provided for @quietOff.
  ///
  /// In en, this message translates to:
  /// **'Right now the app can reach you at any hour, but only about things you switched on yourself.'**
  String get quietOff;

  /// No description provided for @fatigueAsk.
  ///
  /// In en, this message translates to:
  /// **'Today is hard'**
  String get fatigueAsk;

  /// No description provided for @fatigueEndsIn.
  ///
  /// In en, this message translates to:
  /// **'Lighter for {n} more days'**
  String fatigueEndsIn(Object n);

  /// No description provided for @fatigueOnNow.
  ///
  /// In en, this message translates to:
  /// **'Lighter until you say otherwise'**
  String get fatigueOnNow;

  /// No description provided for @fatigueEndNow.
  ///
  /// In en, this message translates to:
  /// **'Back to normal'**
  String get fatigueEndNow;

  /// No description provided for @fatigueHeadlineTired.
  ///
  /// In en, this message translates to:
  /// **'Take it easy today'**
  String get fatigueHeadlineTired;

  /// No description provided for @fatigueHeadlineUnwell.
  ///
  /// In en, this message translates to:
  /// **'Your health comes first'**
  String get fatigueHeadlineUnwell;

  /// No description provided for @fatigueHeadlinePressure.
  ///
  /// In en, this message translates to:
  /// **'This pressure will pass'**
  String get fatigueHeadlinePressure;

  /// No description provided for @fatigueHeadlineLow.
  ///
  /// In en, this message translates to:
  /// **'I am here with you'**
  String get fatigueHeadlineLow;

  /// No description provided for @fatigueHeadlineTravelling.
  ///
  /// In en, this message translates to:
  /// **'It is eased for the traveller'**
  String get fatigueHeadlineTravelling;

  /// No description provided for @fatigueHeadlineUnsaid.
  ///
  /// In en, this message translates to:
  /// **'A lighter day today'**
  String get fatigueHeadlineUnsaid;

  /// No description provided for @fatigueBody.
  ///
  /// In en, this message translates to:
  /// **'Only the essentials stay in front of you: the prayer on time, a little remembrance, and witr. Everything else waits exactly where it is — nothing was deleted, and no counter went back to zero.'**
  String get fatigueBody;

  /// No description provided for @fatigueEnded.
  ///
  /// In en, this message translates to:
  /// **'The lighter days are over. Ease back in — you missed nothing.'**
  String get fatigueEnded;

  /// No description provided for @recoveryOpen.
  ///
  /// In en, this message translates to:
  /// **'I slipped'**
  String get recoveryOpen;

  /// No description provided for @recoveryOpenHint.
  ///
  /// In en, this message translates to:
  /// **'A small pause, not a reset'**
  String get recoveryOpenHint;

  /// No description provided for @recoveryContainTitle.
  ///
  /// In en, this message translates to:
  /// **'It happened. We can understand it together.'**
  String get recoveryContainTitle;

  /// No description provided for @recoveryContainBody.
  ///
  /// In en, this message translates to:
  /// **'Nothing was deleted. You can go back whenever you want.'**
  String get recoveryContainBody;

  /// No description provided for @recoveryContinue.
  ///
  /// In en, this message translates to:
  /// **'I\'m ready'**
  String get recoveryContinue;

  /// No description provided for @recoveryCauseTitle.
  ///
  /// In en, this message translates to:
  /// **'What made it harder this time?'**
  String get recoveryCauseTitle;

  /// No description provided for @recoveryCauseBody.
  ///
  /// In en, this message translates to:
  /// **'Choose one if you want. You can skip this.'**
  String get recoveryCauseBody;

  /// No description provided for @recoveryCauseTired.
  ///
  /// In en, this message translates to:
  /// **'Tired'**
  String get recoveryCauseTired;

  /// No description provided for @recoveryCausePressure.
  ///
  /// In en, this message translates to:
  /// **'Pressure or work'**
  String get recoveryCausePressure;

  /// No description provided for @recoveryCauseWorry.
  ///
  /// In en, this message translates to:
  /// **'Worry'**
  String get recoveryCauseWorry;

  /// No description provided for @recoveryCauseOther.
  ///
  /// In en, this message translates to:
  /// **'Something else'**
  String get recoveryCauseOther;

  /// No description provided for @recoverySkip.
  ///
  /// In en, this message translates to:
  /// **'I don\'t want to say'**
  String get recoverySkip;

  /// No description provided for @recoveryOptionalTitle.
  ///
  /// In en, this message translates to:
  /// **'A little more detail (optional)'**
  String get recoveryOptionalTitle;

  /// No description provided for @recoveryOptionalHint.
  ///
  /// In en, this message translates to:
  /// **'Labels you choose, not a diagnosis.'**
  String get recoveryOptionalHint;

  /// No description provided for @recoveryClear.
  ///
  /// In en, this message translates to:
  /// **'Clear my choices'**
  String get recoveryClear;

  /// No description provided for @recoveryBack.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get recoveryBack;

  /// No description provided for @recoveryActionTitle.
  ///
  /// In en, this message translates to:
  /// **'One small next step'**
  String get recoveryActionTitle;

  /// No description provided for @recoveryActionBody.
  ///
  /// In en, this message translates to:
  /// **'You can choose a different step.'**
  String get recoveryActionBody;

  /// No description provided for @recoveryTakeStep.
  ///
  /// In en, this message translates to:
  /// **'I’ll take this step'**
  String get recoveryTakeStep;

  /// No description provided for @recoveryChange.
  ///
  /// In en, this message translates to:
  /// **'Not this step'**
  String get recoveryChange;

  /// No description provided for @recoveryDoneTitle.
  ///
  /// In en, this message translates to:
  /// **'A small step is enough for now.'**
  String get recoveryDoneTitle;

  /// No description provided for @recoveryDoneBody.
  ///
  /// In en, this message translates to:
  /// **'Nothing was deleted. Take it easy.'**
  String get recoveryDoneBody;

  /// No description provided for @recoveryClose.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get recoveryClose;

  /// No description provided for @recoveryPrivate.
  ///
  /// In en, this message translates to:
  /// **'Only on this phone. Nothing is sent to AI.'**
  String get recoveryPrivate;

  /// No description provided for @recoveryHistoryOpen.
  ///
  /// In en, this message translates to:
  /// **'View private history'**
  String get recoveryHistoryOpen;

  /// No description provided for @recoveryHistoryTitle.
  ///
  /// In en, this message translates to:
  /// **'Private recovery history'**
  String get recoveryHistoryTitle;

  /// No description provided for @recoveryHistoryPrivate.
  ///
  /// In en, this message translates to:
  /// **'Only on this phone, and excluded from cloud backup.'**
  String get recoveryHistoryPrivate;

  /// No description provided for @recoveryHistoryEmpty.
  ///
  /// In en, this message translates to:
  /// **'No recovery steps saved yet.'**
  String get recoveryHistoryEmpty;

  /// No description provided for @recoveryHistoryCause.
  ///
  /// In en, this message translates to:
  /// **'Cause'**
  String get recoveryHistoryCause;

  /// No description provided for @recoveryHistoryLabels.
  ///
  /// In en, this message translates to:
  /// **'Chosen labels'**
  String get recoveryHistoryLabels;

  /// No description provided for @recoveryHistoryRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get recoveryHistoryRemove;

  /// No description provided for @recoveryHistoryRemoveTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove this recovery step?'**
  String get recoveryHistoryRemoveTitle;

  /// No description provided for @recoveryHistoryRemoveBody.
  ///
  /// In en, this message translates to:
  /// **'This deletes only this local event. Your journal stays unchanged.'**
  String get recoveryHistoryRemoveBody;

  /// No description provided for @recoveryHistoryClear.
  ///
  /// In en, this message translates to:
  /// **'Clear history'**
  String get recoveryHistoryClear;

  /// No description provided for @recoveryHistoryClearTitle.
  ///
  /// In en, this message translates to:
  /// **'Clear recovery history?'**
  String get recoveryHistoryClearTitle;

  /// No description provided for @recoveryHistoryClearBody.
  ///
  /// In en, this message translates to:
  /// **'This deletes all recovery steps saved on this phone. Your journal stays unchanged.'**
  String get recoveryHistoryClearBody;

  /// No description provided for @obstacleFutureWorry.
  ///
  /// In en, this message translates to:
  /// **'Future worry'**
  String get obstacleFutureWorry;

  /// No description provided for @obstaclePastGrief.
  ///
  /// In en, this message translates to:
  /// **'Past grief'**
  String get obstaclePastGrief;

  /// No description provided for @obstacleIncapacity.
  ///
  /// In en, this message translates to:
  /// **'Incapacity'**
  String get obstacleIncapacity;

  /// No description provided for @obstacleInertiaLazy.
  ///
  /// In en, this message translates to:
  /// **'Inertia / lazy'**
  String get obstacleInertiaLazy;

  /// No description provided for @obstacleFearJudgment.
  ///
  /// In en, this message translates to:
  /// **'Fear of judgment'**
  String get obstacleFearJudgment;

  /// No description provided for @obstacleScarcityHold.
  ///
  /// In en, this message translates to:
  /// **'Holding back due to scarcity'**
  String get obstacleScarcityHold;

  /// No description provided for @obstacleBurdenDebt.
  ///
  /// In en, this message translates to:
  /// **'Overwhelmed by debt'**
  String get obstacleBurdenDebt;

  /// No description provided for @obstaclePressureOppression.
  ///
  /// In en, this message translates to:
  /// **'Pressure / oppression'**
  String get obstaclePressureOppression;

  /// No description provided for @haltHungry.
  ///
  /// In en, this message translates to:
  /// **'Hungry'**
  String get haltHungry;

  /// No description provided for @haltAngry.
  ///
  /// In en, this message translates to:
  /// **'Angry'**
  String get haltAngry;

  /// No description provided for @haltLonely.
  ///
  /// In en, this message translates to:
  /// **'Lonely'**
  String get haltLonely;

  /// No description provided for @haltTired.
  ///
  /// In en, this message translates to:
  /// **'Tired'**
  String get haltTired;

  /// No description provided for @recoveryActionRest.
  ///
  /// In en, this message translates to:
  /// **'Take a short rest, then choose the smallest step.'**
  String get recoveryActionRest;

  /// No description provided for @recoveryActionEat.
  ///
  /// In en, this message translates to:
  /// **'Eat something light and have some water.'**
  String get recoveryActionEat;

  /// No description provided for @recoveryActionPause.
  ///
  /// In en, this message translates to:
  /// **'Take five minutes without arguing with yourself.'**
  String get recoveryActionPause;

  /// No description provided for @recoveryActionReachOut.
  ///
  /// In en, this message translates to:
  /// **'Send one message to someone you trust.'**
  String get recoveryActionReachOut;

  /// No description provided for @recoveryActionToday.
  ///
  /// In en, this message translates to:
  /// **'Choose one manageable thing for today.'**
  String get recoveryActionToday;

  /// No description provided for @recoveryActionAccept.
  ///
  /// In en, this message translates to:
  /// **'Let the moment be what it was, and begin gently.'**
  String get recoveryActionAccept;

  /// No description provided for @recoveryActionReduce.
  ///
  /// In en, this message translates to:
  /// **'Make the action smaller, not impossible.'**
  String get recoveryActionReduce;

  /// No description provided for @recoveryActionSmallMove.
  ///
  /// In en, this message translates to:
  /// **'Stand up and move for one minute.'**
  String get recoveryActionSmallMove;

  /// No description provided for @recoveryActionImperfect.
  ///
  /// In en, this message translates to:
  /// **'Do a small imperfect first attempt.'**
  String get recoveryActionImperfect;

  /// No description provided for @recoveryActionGiveSmall.
  ///
  /// In en, this message translates to:
  /// **'Give something manageable, without pressure.'**
  String get recoveryActionGiveSmall;

  /// No description provided for @recoveryActionSimplify.
  ///
  /// In en, this message translates to:
  /// **'Put one optional commitment aside for today.'**
  String get recoveryActionSimplify;

  /// No description provided for @recoveryActionHumanSupport.
  ///
  /// In en, this message translates to:
  /// **'Reach out to a person you trust.'**
  String get recoveryActionHumanSupport;

  /// No description provided for @recoveryActionWrite.
  ///
  /// In en, this message translates to:
  /// **'Write one sentence: what would make this lighter?'**
  String get recoveryActionWrite;

  /// No description provided for @weeklyReviewOpen.
  ///
  /// In en, this message translates to:
  /// **'Open my weekly review'**
  String get weeklyReviewOpen;

  /// No description provided for @weeklyTitle.
  ///
  /// In en, this message translates to:
  /// **'My week, without the pressure'**
  String get weeklyTitle;

  /// No description provided for @weeklyHoursLeft.
  ///
  /// In en, this message translates to:
  /// **'{h} hours left this week'**
  String weeklyHoursLeft(Object h);

  /// No description provided for @weeklyCycleWeek.
  ///
  /// In en, this message translates to:
  /// **'Cycle week {n} of 13'**
  String weeklyCycleWeek(Object n);

  /// No description provided for @weeklyRecoveryWeek.
  ///
  /// In en, this message translates to:
  /// **'Week 13 is for recovery and reassessment'**
  String get weeklyRecoveryWeek;

  /// No description provided for @weeklyWeekStart.
  ///
  /// In en, this message translates to:
  /// **'When does your week start?'**
  String get weeklyWeekStart;

  /// No description provided for @weekStartSaturday.
  ///
  /// In en, this message translates to:
  /// **'Saturday'**
  String get weekStartSaturday;

  /// No description provided for @weekStartSunday.
  ///
  /// In en, this message translates to:
  /// **'Sunday'**
  String get weekStartSunday;

  /// No description provided for @weekStartMonday.
  ///
  /// In en, this message translates to:
  /// **'Monday'**
  String get weekStartMonday;

  /// No description provided for @weeklyPrioritiesTitle.
  ///
  /// In en, this message translates to:
  /// **'Three things to keep in sight'**
  String get weeklyPrioritiesTitle;

  /// No description provided for @weeklyPrioritiesHint.
  ///
  /// In en, this message translates to:
  /// **'Choose up to three. Nothing is added automatically.'**
  String get weeklyPrioritiesHint;

  /// No description provided for @weeklyPriorityLimit.
  ///
  /// In en, this message translates to:
  /// **'Three is enough for now. Remove one to choose another.'**
  String get weeklyPriorityLimit;

  /// No description provided for @weeklyPriorityPrayer.
  ///
  /// In en, this message translates to:
  /// **'Keep prayers visible'**
  String get weeklyPriorityPrayer;

  /// No description provided for @weeklyPriorityQuran.
  ///
  /// In en, this message translates to:
  /// **'Make room for Quran'**
  String get weeklyPriorityQuran;

  /// No description provided for @weeklyPriorityFamily.
  ///
  /// In en, this message translates to:
  /// **'Care for family'**
  String get weeklyPriorityFamily;

  /// No description provided for @weeklyPriorityKnowledge.
  ///
  /// In en, this message translates to:
  /// **'Learn something small'**
  String get weeklyPriorityKnowledge;

  /// No description provided for @weeklyPriorityWellbeing.
  ///
  /// In en, this message translates to:
  /// **'Rest and wellbeing'**
  String get weeklyPriorityWellbeing;

  /// No description provided for @weeklyPriorityService.
  ///
  /// In en, this message translates to:
  /// **'Help someone'**
  String get weeklyPriorityService;

  /// No description provided for @weeklyClearPriorities.
  ///
  /// In en, this message translates to:
  /// **'Clear my priorities'**
  String get weeklyClearPriorities;

  /// No description provided for @weeklyNewCycle.
  ///
  /// In en, this message translates to:
  /// **'Start a fresh 12-week cycle'**
  String get weeklyNewCycle;

  /// No description provided for @weeklyReflectionTitle.
  ///
  /// In en, this message translates to:
  /// **'A 30-minute weekly reflection'**
  String get weeklyReflectionTitle;

  /// No description provided for @weeklyReflectionHint.
  ///
  /// In en, this message translates to:
  /// **'Five questions. No score, no streak.'**
  String get weeklyReflectionHint;

  /// No description provided for @weeklyPromptHappened.
  ///
  /// In en, this message translates to:
  /// **'What happened?'**
  String get weeklyPromptHappened;

  /// No description provided for @weeklyPromptWorked.
  ///
  /// In en, this message translates to:
  /// **'What worked?'**
  String get weeklyPromptWorked;

  /// No description provided for @weeklyPromptObstructed.
  ///
  /// In en, this message translates to:
  /// **'What repeatedly got in the way?'**
  String get weeklyPromptObstructed;

  /// No description provided for @weeklyPromptSimplify.
  ///
  /// In en, this message translates to:
  /// **'What should we simplify?'**
  String get weeklyPromptSimplify;

  /// No description provided for @weeklyPromptNext.
  ///
  /// In en, this message translates to:
  /// **'What is the smallest realistic next step?'**
  String get weeklyPromptNext;

  /// No description provided for @weeklyReflectStart.
  ///
  /// In en, this message translates to:
  /// **'Start 30 minutes'**
  String get weeklyReflectStart;

  /// No description provided for @weeklyReflectPause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get weeklyReflectPause;

  /// No description provided for @weeklyReflectResume.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get weeklyReflectResume;

  /// No description provided for @weeklyReflectDone.
  ///
  /// In en, this message translates to:
  /// **'The reflection time is complete. Choose one small step, not a new obligation.'**
  String get weeklyReflectDone;

  /// No description provided for @weeklyClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get weeklyClose;

  /// No description provided for @prayerAnchorTitle.
  ///
  /// In en, this message translates to:
  /// **'Small steps for every prayer'**
  String get prayerAnchorTitle;

  /// No description provided for @prayerAnchorHint.
  ///
  /// In en, this message translates to:
  /// **'Choose one gentle routine for each prayer. Your choice, without pressure.'**
  String get prayerAnchorHint;

  /// No description provided for @vitalityTitle.
  ///
  /// In en, this message translates to:
  /// **'A calm view of your energy'**
  String get vitalityTitle;

  /// No description provided for @vitalityHint.
  ///
  /// In en, this message translates to:
  /// **'Only what you choose to share, without health scores.'**
  String get vitalityHint;

  /// No description provided for @vitalityLocalNote.
  ///
  /// In en, this message translates to:
  /// **'These values stay on this phone. Nothing is read from HealthKit or Health Connect without your tap, and nothing is saved without your confirmation.'**
  String get vitalityLocalNote;

  /// No description provided for @vitalityEmpty.
  ///
  /// In en, this message translates to:
  /// **'Add a few numbers if you want a gentle movement suggestion.'**
  String get vitalityEmpty;

  /// No description provided for @vitalityAddManual.
  ///
  /// In en, this message translates to:
  /// **'Add values manually'**
  String get vitalityAddManual;

  /// No description provided for @vitalityReadHealth.
  ///
  /// In en, this message translates to:
  /// **'Read from phone health'**
  String get vitalityReadHealth;

  /// No description provided for @vitalityHealthUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Phone health reading is not available yet. Manual entry and add-health links still work.'**
  String get vitalityHealthUnavailable;

  /// No description provided for @vitalityHealthDenied.
  ///
  /// In en, this message translates to:
  /// **'Health permission was not granted, so nothing was read.'**
  String get vitalityHealthDenied;

  /// No description provided for @vitalityHealthEmpty.
  ///
  /// In en, this message translates to:
  /// **'No health numbers for today yet, so nothing was saved.'**
  String get vitalityHealthEmpty;

  /// No description provided for @vitalityHealthUpToDate.
  ///
  /// In en, this message translates to:
  /// **'Already up to date — these are the numbers saved for today.'**
  String get vitalityHealthUpToDate;

  /// No description provided for @vitalitySteps.
  ///
  /// In en, this message translates to:
  /// **'steps'**
  String get vitalitySteps;

  /// No description provided for @vitalitySleep.
  ///
  /// In en, this message translates to:
  /// **'sleep minutes'**
  String get vitalitySleep;

  /// No description provided for @vitalityExercise.
  ///
  /// In en, this message translates to:
  /// **'exercise minutes'**
  String get vitalityExercise;

  /// No description provided for @vitalityFastingOn.
  ///
  /// In en, this message translates to:
  /// **'Fasting today'**
  String get vitalityFastingOn;

  /// No description provided for @vitalityStrengthNote.
  ///
  /// In en, this message translates to:
  /// **'Strength is a separate choice, never something this card assumes.'**
  String get vitalityStrengthNote;

  /// No description provided for @vitalityEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit values'**
  String get vitalityEdit;

  /// No description provided for @vitalityClear.
  ///
  /// In en, this message translates to:
  /// **'Clear values'**
  String get vitalityClear;

  /// No description provided for @vitalityEntryTitle.
  ///
  /// In en, this message translates to:
  /// **'Your body, in your own words'**
  String get vitalityEntryTitle;

  /// No description provided for @vitalityEntryHint.
  ///
  /// In en, this message translates to:
  /// **'These are planning values, not medical measurements.'**
  String get vitalityEntryHint;

  /// No description provided for @vitalitySleepMinutes.
  ///
  /// In en, this message translates to:
  /// **'Sleep (minutes)'**
  String get vitalitySleepMinutes;

  /// No description provided for @vitalityExerciseMinutes.
  ///
  /// In en, this message translates to:
  /// **'Exercise (minutes)'**
  String get vitalityExerciseMinutes;

  /// No description provided for @vitalityFasting.
  ///
  /// In en, this message translates to:
  /// **'I am fasting today'**
  String get vitalityFasting;

  /// No description provided for @vitalityWalk.
  ///
  /// In en, this message translates to:
  /// **'A gentle walk'**
  String get vitalityWalk;

  /// No description provided for @vitalityWalkBody.
  ///
  /// In en, this message translates to:
  /// **'Try 15 minutes of walking if it feels comfortable. You can choose something smaller.'**
  String get vitalityWalkBody;

  /// No description provided for @vitalityStretch.
  ///
  /// In en, this message translates to:
  /// **'A little stretching'**
  String get vitalityStretch;

  /// No description provided for @vitalityStretchBody.
  ///
  /// In en, this message translates to:
  /// **'Three minutes of gentle stretching is enough for today.'**
  String get vitalityStretchBody;

  /// No description provided for @vitalityStrength.
  ///
  /// In en, this message translates to:
  /// **'Strength, if you choose it'**
  String get vitalityStrength;

  /// No description provided for @vitalityStrengthBody.
  ///
  /// In en, this message translates to:
  /// **'A separate 20-minute option; no automatic plan is created.'**
  String get vitalityStrengthBody;

  /// No description provided for @vitalityUnavailable.
  ///
  /// In en, this message translates to:
  /// **'No values yet'**
  String get vitalityUnavailable;

  /// No description provided for @vitalityUnavailableBody.
  ///
  /// In en, this message translates to:
  /// **'Add values manually when you want a suggestion.'**
  String get vitalityUnavailableBody;

  /// No description provided for @anchorFajrIntention.
  ///
  /// In en, this message translates to:
  /// **'Intention'**
  String get anchorFajrIntention;

  /// No description provided for @anchorFajrIntentionAction.
  ///
  /// In en, this message translates to:
  /// **'Pause and remember your intention before prayer.'**
  String get anchorFajrIntentionAction;

  /// No description provided for @anchorFajrQuran.
  ///
  /// In en, this message translates to:
  /// **'Quran'**
  String get anchorFajrQuran;

  /// No description provided for @anchorFajrQuranAction.
  ///
  /// In en, this message translates to:
  /// **'Read a few verses before prayer if it is easy.'**
  String get anchorFajrQuranAction;

  /// No description provided for @anchorDhuhrReview.
  ///
  /// In en, this message translates to:
  /// **'Review'**
  String get anchorDhuhrReview;

  /// No description provided for @anchorDhuhrReviewAction.
  ///
  /// In en, this message translates to:
  /// **'Review one small task before Dhuhr.'**
  String get anchorDhuhrReviewAction;

  /// No description provided for @anchorDhuhrPriority.
  ///
  /// In en, this message translates to:
  /// **'Priority'**
  String get anchorDhuhrPriority;

  /// No description provided for @anchorDhuhrPriorityAction.
  ///
  /// In en, this message translates to:
  /// **'Choose the most important thing for the afternoon.'**
  String get anchorDhuhrPriorityAction;

  /// No description provided for @anchorAsrEnergy.
  ///
  /// In en, this message translates to:
  /// **'Energy'**
  String get anchorAsrEnergy;

  /// No description provided for @anchorAsrEnergyAction.
  ///
  /// In en, this message translates to:
  /// **'Drink some water and take one calm breath.'**
  String get anchorAsrEnergyAction;

  /// No description provided for @anchorAsrFamily.
  ///
  /// In en, this message translates to:
  /// **'Family'**
  String get anchorAsrFamily;

  /// No description provided for @anchorAsrFamilyAction.
  ///
  /// In en, this message translates to:
  /// **'Check in on someone you love.'**
  String get anchorAsrFamilyAction;

  /// No description provided for @anchorMaghribReflection.
  ///
  /// In en, this message translates to:
  /// **'Reflection'**
  String get anchorMaghribReflection;

  /// No description provided for @anchorMaghribReflectionAction.
  ///
  /// In en, this message translates to:
  /// **'Give thanks for one blessing today.'**
  String get anchorMaghribReflectionAction;

  /// No description provided for @anchorMaghribGratitude.
  ///
  /// In en, this message translates to:
  /// **'Gratitude'**
  String get anchorMaghribGratitude;

  /// No description provided for @anchorMaghribGratitudeAction.
  ///
  /// In en, this message translates to:
  /// **'Write one blessing before Maghrib.'**
  String get anchorMaghribGratitudeAction;

  /// No description provided for @anchorIshaClosure.
  ///
  /// In en, this message translates to:
  /// **'Closure'**
  String get anchorIshaClosure;

  /// No description provided for @anchorIshaClosureAction.
  ///
  /// In en, this message translates to:
  /// **'End the day with a calm prayer.'**
  String get anchorIshaClosureAction;

  /// No description provided for @anchorIshaPrepare.
  ///
  /// In en, this message translates to:
  /// **'Prepare'**
  String get anchorIshaPrepare;

  /// No description provided for @anchorIshaPrepareAction.
  ///
  /// In en, this message translates to:
  /// **'Set out one small thing for tomorrow.'**
  String get anchorIshaPrepareAction;

  /// No description provided for @quietTitle.
  ///
  /// In en, this message translates to:
  /// **'When may the app speak?'**
  String get quietTitle;

  /// No description provided for @quietSub.
  ///
  /// In en, this message translates to:
  /// **'Choose hours when nothing reaches you'**
  String get quietSub;

  /// No description provided for @hijriOffset.
  ///
  /// In en, this message translates to:
  /// **'Moon-sighting adjustment'**
  String get hijriOffset;

  /// No description provided for @friVirtuesTitle.
  ///
  /// In en, this message translates to:
  /// **'What Friday carries'**
  String get friVirtuesTitle;

  /// No description provided for @friV_day.
  ///
  /// In en, this message translates to:
  /// **'The best day the sun has risen on — Adam was created on it'**
  String get friV_day;

  /// No description provided for @friV_daySrc.
  ///
  /// In en, this message translates to:
  /// **'Narrated by Muslim'**
  String get friV_daySrc;

  /// No description provided for @friV_salawat.
  ///
  /// In en, this message translates to:
  /// **'Send a lot of salawat on the Prophet ﷺ — yours are shown to him'**
  String get friV_salawat;

  /// No description provided for @friV_salawatSrc.
  ///
  /// In en, this message translates to:
  /// **'Narrated by Abu Dawud'**
  String get friV_salawatSrc;

  /// No description provided for @friV_kahf.
  ///
  /// In en, this message translates to:
  /// **'Whoever reads Al-Kahf on Friday has light between the two Fridays'**
  String get friV_kahf;

  /// No description provided for @friV_kahfSrc.
  ///
  /// In en, this message translates to:
  /// **'Narrated by Al-Hakim'**
  String get friV_kahfSrc;

  /// No description provided for @friV_hour.
  ///
  /// In en, this message translates to:
  /// **'There is an hour in it when no Muslim asks Allah for anything but is given it'**
  String get friV_hour;

  /// No description provided for @friV_hourSrc.
  ///
  /// In en, this message translates to:
  /// **'Agreed upon (Bukhari & Muslim)'**
  String get friV_hourSrc;

  /// No description provided for @friStripNote.
  ///
  /// In en, this message translates to:
  /// **'Friday — a blessed day'**
  String get friStripNote;

  /// No description provided for @friWeekTitle.
  ///
  /// In en, this message translates to:
  /// **'Friday in your week'**
  String get friWeekTitle;

  /// No description provided for @friWeekSub.
  ///
  /// In en, this message translates to:
  /// **'The week has a day that is not like the rest'**
  String get friWeekSub;

  /// No description provided for @friTodayIs.
  ///
  /// In en, this message translates to:
  /// **'Today is Friday'**
  String get friTodayIs;

  /// No description provided for @friTomorrow.
  ///
  /// In en, this message translates to:
  /// **'Friday is tomorrow'**
  String get friTomorrow;

  /// No description provided for @friDaysLeft.
  ///
  /// In en, this message translates to:
  /// **'{n} days until Friday'**
  String friDaysLeft(Object n);

  /// No description provided for @friSunnahsOf.
  ///
  /// In en, this message translates to:
  /// **'Friday sunnahs'**
  String get friSunnahsOf;

  /// No description provided for @friWindowNote.
  ///
  /// In en, this message translates to:
  /// **'Al-Kahf\'s time runs from Maghrib on Thursday'**
  String get friWindowNote;

  /// No description provided for @friPast.
  ///
  /// In en, this message translates to:
  /// **'A Friday that has passed'**
  String get friPast;

  /// No description provided for @friGoToFriday.
  ///
  /// In en, this message translates to:
  /// **'Opening that Friday'**
  String get friGoToFriday;

  /// No description provided for @friOpenDay.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get friOpenDay;

  /// No description provided for @friColumnMark.
  ///
  /// In en, this message translates to:
  /// **'Friday'**
  String get friColumnMark;

  /// No description provided for @coachQuickActions.
  ///
  /// In en, this message translates to:
  /// **'Quick actions'**
  String get coachQuickActions;

  /// No description provided for @coachLongPressHint.
  ///
  /// In en, this message translates to:
  /// **'Long-press for quick actions'**
  String get coachLongPressHint;

  /// No description provided for @onboardTimeNote.
  ///
  /// In en, this message translates to:
  /// **'Three small steps, about half a minute'**
  String get onboardTimeNote;

  /// No description provided for @coachAskTitle.
  ///
  /// In en, this message translates to:
  /// **'How would you like me to talk to you?'**
  String get coachAskTitle;

  /// No description provided for @coachAskSub.
  ///
  /// In en, this message translates to:
  /// **'Pick the one that feels right. You can change it whenever you like.'**
  String get coachAskSub;

  /// No description provided for @coachPreviewLabel.
  ///
  /// In en, this message translates to:
  /// **'This is how I will talk to you:'**
  String get coachPreviewLabel;

  /// No description provided for @coachSkipAsk.
  ///
  /// In en, this message translates to:
  /// **'Leave it for now — I can change it later'**
  String get coachSkipAsk;

  /// No description provided for @coachPrivacyNote.
  ///
  /// In en, this message translates to:
  /// **'This stays on this phone. Nobody else sees it.'**
  String get coachPrivacyNote;

  /// No description provided for @coachLookTitle.
  ///
  /// In en, this message translates to:
  /// **'And how would you like me to look?'**
  String get coachLookTitle;

  /// No description provided for @coachLookSub.
  ///
  /// In en, this message translates to:
  /// **'So I feel like someone from where you are.'**
  String get coachLookSub;

  /// No description provided for @coachPerson_friend.
  ///
  /// In en, this message translates to:
  /// **'Like a friend'**
  String get coachPerson_friend;

  /// No description provided for @coachPerson_older.
  ///
  /// In en, this message translates to:
  /// **'Like an older brother or sister'**
  String get coachPerson_older;

  /// No description provided for @coachPerson_parent.
  ///
  /// In en, this message translates to:
  /// **'Like your mum or dad'**
  String get coachPerson_parent;

  /// No description provided for @coachPerson_grandparent.
  ///
  /// In en, this message translates to:
  /// **'Like your grandmother or grandfather'**
  String get coachPerson_grandparent;

  /// No description provided for @coachPerson_teacher.
  ///
  /// In en, this message translates to:
  /// **'Like a teacher'**
  String get coachPerson_teacher;

  /// No description provided for @coachNameFriendF.
  ///
  /// In en, this message translates to:
  /// **'Your friend'**
  String get coachNameFriendF;

  /// No description provided for @coachNameFriendM.
  ///
  /// In en, this message translates to:
  /// **'Your friend'**
  String get coachNameFriendM;

  /// No description provided for @coachNameOlderF.
  ///
  /// In en, this message translates to:
  /// **'Your older sister'**
  String get coachNameOlderF;

  /// No description provided for @coachNameOlderM.
  ///
  /// In en, this message translates to:
  /// **'Your older brother'**
  String get coachNameOlderM;

  /// No description provided for @coachNameParentF.
  ///
  /// In en, this message translates to:
  /// **'Your mother'**
  String get coachNameParentF;

  /// No description provided for @coachNameParentM.
  ///
  /// In en, this message translates to:
  /// **'Your father'**
  String get coachNameParentM;

  /// No description provided for @coachNameGrandF.
  ///
  /// In en, this message translates to:
  /// **'Your grandmother'**
  String get coachNameGrandF;

  /// No description provided for @coachNameGrandM.
  ///
  /// In en, this message translates to:
  /// **'Your grandfather'**
  String get coachNameGrandM;

  /// No description provided for @coachNameTeacherF.
  ///
  /// In en, this message translates to:
  /// **'Your teacher'**
  String get coachNameTeacherF;

  /// No description provided for @coachNameTeacherM.
  ///
  /// In en, this message translates to:
  /// **'Your teacher'**
  String get coachNameTeacherM;

  /// No description provided for @look_scarf.
  ///
  /// In en, this message translates to:
  /// **'With a head scarf'**
  String get look_scarf;

  /// No description provided for @look_khimar.
  ///
  /// In en, this message translates to:
  /// **'With a long khimar'**
  String get look_khimar;

  /// No description provided for @look_amira.
  ///
  /// In en, this message translates to:
  /// **'With an amira'**
  String get look_amira;

  /// No description provided for @look_plain.
  ///
  /// In en, this message translates to:
  /// **'Without a head cover'**
  String get look_plain;

  /// No description provided for @look_abaya.
  ///
  /// In en, this message translates to:
  /// **'In an abaya'**
  String get look_abaya;

  /// No description provided for @look_jalabiya.
  ///
  /// In en, this message translates to:
  /// **'In a galabiya'**
  String get look_jalabiya;

  /// No description provided for @look_jellabaF.
  ///
  /// In en, this message translates to:
  /// **'In a jellaba'**
  String get look_jellabaF;

  /// No description provided for @look_qaftan.
  ///
  /// In en, this message translates to:
  /// **'In a qaftan'**
  String get look_qaftan;

  /// No description provided for @look_blousa.
  ///
  /// In en, this message translates to:
  /// **'In a blousa'**
  String get look_blousa;

  /// No description provided for @look_jebba.
  ///
  /// In en, this message translates to:
  /// **'In a jebba'**
  String get look_jebba;

  /// No description provided for @look_libyanDress.
  ///
  /// In en, this message translates to:
  /// **'In a Libyan dress'**
  String get look_libyanDress;

  /// No description provided for @look_thob.
  ///
  /// In en, this message translates to:
  /// **'In a thob'**
  String get look_thob;

  /// No description provided for @look_shawl.
  ///
  /// In en, this message translates to:
  /// **'With a shawl'**
  String get look_shawl;

  /// No description provided for @look_plainM.
  ///
  /// In en, this message translates to:
  /// **'Plain'**
  String get look_plainM;

  /// No description provided for @look_beard.
  ///
  /// In en, this message translates to:
  /// **'With a beard'**
  String get look_beard;

  /// No description provided for @look_thobeShemagh.
  ///
  /// In en, this message translates to:
  /// **'Thobe and shemagh'**
  String get look_thobeShemagh;

  /// No description provided for @look_thobeGhutra.
  ///
  /// In en, this message translates to:
  /// **'Thobe and ghutra'**
  String get look_thobeGhutra;

  /// No description provided for @look_galabiya.
  ///
  /// In en, this message translates to:
  /// **'In a galabiya'**
  String get look_galabiya;

  /// No description provided for @look_jellabaM.
  ///
  /// In en, this message translates to:
  /// **'In a jellaba'**
  String get look_jellabaM;

  /// No description provided for @look_gandora.
  ///
  /// In en, this message translates to:
  /// **'In a gandora'**
  String get look_gandora;

  /// No description provided for @look_jebbaM.
  ///
  /// In en, this message translates to:
  /// **'In a jebba'**
  String get look_jebbaM;

  /// No description provided for @look_libyanM.
  ///
  /// In en, this message translates to:
  /// **'In Libyan dress'**
  String get look_libyanM;

  /// No description provided for @look_shemagh.
  ///
  /// In en, this message translates to:
  /// **'With a shemagh'**
  String get look_shemagh;

  /// No description provided for @look_imama.
  ///
  /// In en, this message translates to:
  /// **'With an imama'**
  String get look_imama;

  /// No description provided for @coachPersonaSettings.
  ///
  /// In en, this message translates to:
  /// **'Who the coach is to you'**
  String get coachPersonaSettings;

  /// No description provided for @coachPersonaSettingsSub.
  ///
  /// In en, this message translates to:
  /// **'Change how I talk to you and how I look'**
  String get coachPersonaSettingsSub;

  /// No description provided for @kunyaTitle.
  ///
  /// In en, this message translates to:
  /// **'What should I call you?'**
  String get kunyaTitle;

  /// No description provided for @kunyaSub.
  ///
  /// In en, this message translates to:
  /// **'In Arab custom the kindest way to address a woman is by her kunya — Umm followed by her eldest child. Leave it empty if you prefer.'**
  String get kunyaSub;

  /// No description provided for @kunyaHint.
  ///
  /// In en, this message translates to:
  /// **'Umm Muhammad'**
  String get kunyaHint;

  /// No description provided for @kunyaNone.
  ///
  /// In en, this message translates to:
  /// **'No kunya — call me the usual way'**
  String get kunyaNone;

  /// No description provided for @kunyaWarmthNote.
  ///
  /// In en, this message translates to:
  /// **'This is extra warmth, not a correction of anything.'**
  String get kunyaWarmthNote;

  /// No description provided for @coachOpenChat.
  ///
  /// In en, this message translates to:
  /// **'Open the coach'**
  String get coachOpenChat;

  /// No description provided for @reminders.
  ///
  /// In en, this message translates to:
  /// **'Reminders'**
  String get reminders;

  /// No description provided for @remindersSub.
  ///
  /// In en, this message translates to:
  /// **'Gentle notifications on your phone'**
  String get remindersSub;

  /// No description provided for @prayerReminders.
  ///
  /// In en, this message translates to:
  /// **'Remind me if a prayer isn\'t logged'**
  String get prayerReminders;

  /// No description provided for @azkarReminders.
  ///
  /// In en, this message translates to:
  /// **'Morning & evening azkar'**
  String get azkarReminders;

  /// No description provided for @useMyLocation.
  ///
  /// In en, this message translates to:
  /// **'Use my location'**
  String get useMyLocation;

  /// No description provided for @myLocation.
  ///
  /// In en, this message translates to:
  /// **'My location'**
  String get myLocation;

  /// No description provided for @locationDenied.
  ///
  /// In en, this message translates to:
  /// **'Location permission was not granted'**
  String get locationDenied;

  /// No description provided for @locationAskTitle.
  ///
  /// In en, this message translates to:
  /// **'Use your location once?'**
  String get locationAskTitle;

  /// No description provided for @locationAskBody.
  ///
  /// In en, this message translates to:
  /// **'Only to set your city so prayer times match where you are. It is a rough, one-time check that stays on this phone — the app does not follow you. You can also pick your city yourself below, no permission needed.'**
  String get locationAskBody;

  /// No description provided for @locationAskAllow.
  ///
  /// In en, this message translates to:
  /// **'Allow once'**
  String get locationAskAllow;

  /// No description provided for @locationAskManual.
  ///
  /// In en, this message translates to:
  /// **'Pick my city myself'**
  String get locationAskManual;

  /// No description provided for @connectedTitle.
  ///
  /// In en, this message translates to:
  /// **'What\'s connected'**
  String get connectedTitle;

  /// No description provided for @connectedSub.
  ///
  /// In en, this message translates to:
  /// **'Everything linked to this app, and how to undo it'**
  String get connectedSub;

  /// No description provided for @connAccount.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get connAccount;

  /// No description provided for @connGuest.
  ///
  /// In en, this message translates to:
  /// **'No account — everything stays on this phone'**
  String get connGuest;

  /// No description provided for @connSignedIn.
  ///
  /// In en, this message translates to:
  /// **'Signed in — a backup copy is kept for you'**
  String get connSignedIn;

  /// No description provided for @connNotifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get connNotifications;

  /// No description provided for @connOn.
  ///
  /// In en, this message translates to:
  /// **'On'**
  String get connOn;

  /// No description provided for @connOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get connOff;

  /// No description provided for @connLocation.
  ///
  /// In en, this message translates to:
  /// **'Location'**
  String get connLocation;

  /// No description provided for @connLocationMine.
  ///
  /// In en, this message translates to:
  /// **'Your location was used to set the city'**
  String get connLocationMine;

  /// No description provided for @connLocationManual.
  ///
  /// In en, this message translates to:
  /// **'City picked by hand — no location permission'**
  String get connLocationManual;

  /// No description provided for @connBankSms.
  ///
  /// In en, this message translates to:
  /// **'Bank messages'**
  String get connBankSms;

  /// No description provided for @connRevokeHint.
  ///
  /// In en, this message translates to:
  /// **'To undo any of these: turn it off here, or in your phone Settings > Apps > this app > Permissions.'**
  String get connRevokeHint;

  /// No description provided for @connEnable.
  ///
  /// In en, this message translates to:
  /// **'Turn on'**
  String get connEnable;

  /// No description provided for @connDisable.
  ///
  /// In en, this message translates to:
  /// **'Turn off'**
  String get connDisable;

  /// No description provided for @locationFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t get your location'**
  String get locationFailed;

  /// No description provided for @notifPrayerTitle.
  ///
  /// In en, this message translates to:
  /// **'Did you pray {p}?'**
  String notifPrayerTitle(Object p);

  /// No description provided for @notifPrayerBody.
  ///
  /// In en, this message translates to:
  /// **'Tap to log it in your journal 🤍'**
  String get notifPrayerBody;

  /// No description provided for @notifDenied.
  ///
  /// In en, this message translates to:
  /// **'Notifications are turned off for this app in your phone settings'**
  String get notifDenied;

  /// No description provided for @notifMorning.
  ///
  /// In en, this message translates to:
  /// **'Morning azkar 🌅'**
  String get notifMorning;

  /// No description provided for @notifEvening.
  ///
  /// In en, this message translates to:
  /// **'Evening azkar 🌙'**
  String get notifEvening;

  /// No description provided for @notifAzkarBody.
  ///
  /// In en, this message translates to:
  /// **'A few minutes of remembrance for a calm heart'**
  String get notifAzkarBody;

  /// No description provided for @recommended.
  ///
  /// In en, this message translates to:
  /// **'Suggested start'**
  String get recommended;

  /// No description provided for @dearDiary.
  ///
  /// In en, this message translates to:
  /// **'Today\'s page'**
  String get dearDiary;

  /// No description provided for @myNotes.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get myNotes;
}

class _AppLocalizationsGenDelegate
    extends LocalizationsDelegate<AppLocalizationsGen> {
  const _AppLocalizationsGenDelegate();

  @override
  Future<AppLocalizationsGen> load(Locale locale) {
    return SynchronousFuture<AppLocalizationsGen>(
        lookupAppLocalizationsGen(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ar', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsGenDelegate old) => false;
}

AppLocalizationsGen lookupAppLocalizationsGen(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsGenAr();
    case 'en':
      return AppLocalizationsGenEn();
  }

  throw FlutterError(
      'AppLocalizationsGen.delegate failed to load unsupported locale "$locale". This is likely '
      'an issue with the localizations generation tool. Please file an issue '
      'on GitHub with a reproducible sample app and the gen-l10n configuration '
      'that was used.');
}
