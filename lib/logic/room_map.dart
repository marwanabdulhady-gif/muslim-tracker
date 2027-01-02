import 'dart:ui';

import '../widgets/illustrations/room.dart' show roomAt;
import 'insights.dart' show CoachAction;
import 'next_step.dart';
import 'together.dart';

/// The app is one room, and every section of the day has its place in it: the
/// rug, the shelves, the desk. A corner holds the sections that belong there,
/// the first one that's tracked leading.
enum RoomNook {
  rug('🕌', ['prayer', 'quran', 'hifz', 'niyyah', 'selfCare', 'habit:charity'], 2.6, 7.2, Offset(98, 237), Offset(120, 184), Rect.fromLTRB(40, 185, 150, 290)),
  shelves('📖', ['knowledge'], 2.45, 4.45, Offset(144, 91), Offset(150, 166), Rect.fromLTRB(88, 60, 165, 185)),
  desk('🎯', ['tasks', 'plans', 'habits', 'money'], 3.0, 2.85, Offset(182, 152), Offset(202, 156), Rect.fromLTRB(168, 80, 240, 180), up: 1.05),
  counter('💧', ['parents', 'family', 'friends', 'gamiya', 'us', 'household', 'habit:bed', 'habit:plant', 'bayti'], 6.0, 2.9, Offset(275, 126), Offset(238, 180), Rect.fromLTRB(240, 100, 310, 225), stands: true),
  seat('🙂', ['mood', 'ease', 'journal', 'voice', 'reflection', 'moments', 'habit:phone'], 8.7, 1.5, Offset(306, 178), Offset(278, 186), Rect.fromLTRB(300, 165, 356, 275), up: 0.9),
  mat('🏃', ['fitness', 'water', 'care', 'habit:walk', 'habit:stretch', 'habit:sleep', 'habit:food', 'habit:teeth', 'habit:skin', 'habit:medicine', 'habit:smoke'], 7.5, 7.5, Offset(154, 292), Offset(180, 226), Rect.fromLTRB(110, 272, 250, 330), stands: true),
  middle('🌱', [], 5.1, 4.9, Offset(185, 236), Offset(183, 200), Rect.fromLTRB(150, 210, 240, 262), stands: true);

  final String icon;
  final List<String> pages;
  final double x, y, up; // where the coach goes, and how high the seat is
  final Offset tag; // where its name is written
  final Offset look; // what the eye rests on up close
  final Rect hit;
  final bool stands;
  const RoomNook(this.icon, this.pages, this.x, this.y, this.tag, this.look, this.hit, {this.up = 0, this.stands = false});

  /// Where the user's own books are named.
  static const books = Offset(92, 128);

  Offset get feet => roomAt(x, y, up);

  /// Where a section is; the middle of the room when it has no place yet.
  static RoomNook of(String page) => values.firstWhere((n) => n.pages.contains(page), orElse: () => desk); // the user's own habits, and anything new, go on the desk
}

/// The section a suggestion is about; null when it's about none.
String? pageOfStep(NextStep step) {
  String? of(CoachAction? a) => switch (a?.type) {
        StepAction.together => Deed.values.byName(a!.value).page,
        StepAction.addWater => 'water',
        StepAction.morningAzkar || StepAction.eveningAzkar || StepAction.sleepAzkar || StepAction.readAzkar => 'quran',
        StepAction.doHabit => 'habits',
        StepAction.finishTask => 'tasks',
        StepAction.restStart || StepAction.restEnd => 'prayer',
        'open_section' => a!.value,
        _ => null,
      };
  return of(step.lead) ?? of(step.action);
}
