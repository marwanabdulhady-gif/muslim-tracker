import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/docs/house.dart';
import '../data/family/family.dart';
import '../data/family/presence.dart';
import '../logic/coach_look.dart';
import '../widgets/illustrations/coach.dart' show CoachMood;
import '../widgets/illustrations/figures.dart' show FigureStyle;
import '../widgets/quran/halaqa_room.dart' show figureOfAvatar;
import 'door_provider.dart';

/// The cheer that is a glass of tea left on the tray; any other is a letter.
const teaEmoji = '☕';

/// Someone sitting in the family's room, with the app open right now.
@immutable
class MajlisPerson {
  final String id, name;
  final FigureStyle style;
  final CoachLook look;
  final CoachMood mood;
  const MajlisPerson(this.id, this.name, this.style, this.look, this.mood);
}

/// What's open on a slip of paper over the room.
enum MajlisSlip { none, tea, letter, leave, wall, start, me, invite, knock, came }

/// What was last touched in the room.
@immutable
class MajlisTouch {
  final MajlisSlip slip;
  final String? to; // who something is being left for
  final bool left; // you've left something, since the room was opened
  const MajlisTouch({this.slip = MajlisSlip.none, this.to, this.left = false});
}

final majlisTouchProvider = StateProvider<MajlisTouch>((ref) => const MajlisTouch());

/// The family's room as it is now. Who isn't there is never named.
@immutable
class MajlisState {
  final bool family; // there's a family to sit with
  final List<MajlisPerson?> seats; // four of them
  final Cheer? tea, letter; // left for you, and not yet taken
  final Knock? knock; // someone at the door, where I keep it
  final bool alone; // a family, and nobody else in it yet
  final String teaFrom, letterFrom;
  final int khatmas;
  final double next;
  final bool fresh; // one more than was last seen on the wall
  const MajlisState({this.family = false, this.seats = const [null, null, null, null], this.tea, this.letter, this.teaFrom = '', this.letterFrom = '', this.khatmas = 0, this.next = 0, this.fresh = false, this.knock, this.alone = false});
}

final majlisProvider = Provider<MajlisState>((ref) {
  final f = ref.watch(familyProvider), here = ref.watch(familyHereProvider).valueOrNull ?? const <String>{}, seen = ref.watch(houseProvider.select((h) => h.khatmas));
  if (f.family == null) return const MajlisState();
  String name(Cheer? c) => f.members.where((m) => m.userId == c?.fromUser).firstOrNull?.name ?? '';
  final waiting = f.inbox.where((c) => !c.seen && name(c).isNotEmpty);
  final tea = waiting.where((c) => c.emoji == teaEmoji).firstOrNull, letter = waiting.where((c) => c.emoji != teaEmoji).firstOrNull;
  final others = f.members.where((m) => m.userId != f.myId).toList(), sitting = others.where((m) => here.contains(m.userId)).take(4).toList();
  final done = f.khatma.round - 1 + (f.khatma.finished ? 1 : 0);
  return MajlisState(
    family: true,
    seats: [
      for (var i = 0; i < 4; i++)
        if (i < sitting.length)
          () {
            // as they look in the khatma's circle
            final (style, look) = figureOfAvatar(sitting[i].avatar, sitting[i].userId.hashCode + others.indexOf(sitting[i]) + 1);
            return MajlisPerson(sitting[i].userId, sitting[i].name, style, look, i.isEven ? CoachMood.tea : CoachMood.read);
          }()
        else
          null,
    ],
    tea: tea,
    letter: letter,
    teaFrom: name(tea),
    letterFrom: name(letter),
    khatmas: done,
    next: f.khatma.finished ? 0 : f.khatma.read / 30,
    fresh: seen != null && done > seen,
    knock: ref.watch(knocksProvider).where((k) => k.circle.id == f.family!.id).firstOrNull,
    alone: others.isEmpty,
  );
});
