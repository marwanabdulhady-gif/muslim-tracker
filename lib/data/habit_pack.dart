import 'package:flutter/material.dart' show Color;

import '../logic/companion.dart' show Say;
import '../widgets/illustrations/base.dart' show IlloPainterFn;
import '../widgets/illustrations/coach.dart' show CoachMood;
import '../widgets/illustrations/habit_icons.dart';
import '../widgets/illustrations/pack_icons.dart';
import '../widgets/illustrations/scenes.dart' show targetPainter;

/// A small habit to pick from. Nothing here joins a day until it's picked.
class PackHabit {
  final String id; // starts with 'habit:', see isHabitKey
  final String icon; // in [habitIcons]
  final String emoji; // where a sentence needs one
  final CoachMood move; // what the coach does with the user
  final Say name, call;

  /// The minute of the day from which the coach brings it up.
  final int from;

  /// Not named on a locked phone.
  final bool private;
  const PackHabit(this.id, this.icon, this.emoji, this.move, this.name, this.call, this.from, {this.private = false});
}

/// The drawings a habit can have.
Map<String, (IlloPainterFn, Color)> habitIcons({required bool her}) => {
      'tooth': (toothPainter, const Color(0xFF3BA3C4)),
      'bed': (bedPainter, const Color(0xFF6F93B8)),
      'night': (earlyNightPainter, const Color(0xFF7C6BB0)),
      'walk': (walkPainter, const Color(0xFF4F9D69)),
      'stretch': (stretchPainter(her: her), const Color(0xFFE07A5F)),
      'apple': (applePainter, const Color(0xFF6E9B6A)),
      'capsule': (capsulePainter, const Color(0xFFDC5B62)),
      'phone': (phoneAwayPainter, const Color(0xFF7A8794)),
      'giving': (givingPainter, const Color(0xFFC58B2A)),
      'plant': (plantPainter, const Color(0xFF5E9C6B)),
      'cream': (creamPainter, const Color(0xFFD9798F)),
      'breath': (breathPainter, const Color(0xFF4C9A8B)),
      'book': (growingBookPainter, const Color(0xFF8A6BBE)),
      'home': (homePainter, const Color(0xFFC9764D)),
      'target': (targetPainter, const Color(0xFFD08A2E)),
    };

const habitPack = [
  PackHabit('habit:teeth', 'tooth', '✨', CoachMood.brush, Say('غسيل السنان', 'Brush my teeth'),
      Say('يلا نغسل سنانّا سوا، دقيقتين بس.', "Let's brush our teeth together, just two minutes."), 21 * 60 + 30),
  PackHabit('habit:bed', 'bed', '🏡', CoachMood.sweep, Say('ترتيب السرير', 'Make my bed'),
      Say('رتّب سريرك، وابدأ يومك بحاجة خلصت.', 'Make your bed, and start the day with something done.', 'رتّبي سريرك، وابدئي يومك بحاجة خلصت.'), 7 * 60),
  PackHabit('habit:sleep', 'night', '🌙', CoachMood.sleepy, Say('نوم بدري', 'An early night'),
      Say('عينيك تقلت؟ يلا ننام بدري النهارده.', "Eyes getting heavy? Let's have an early night.", 'عينيكي تقلت؟ يلا ننام بدري النهارده.'), 22 * 60),
  PackHabit('habit:walk', 'walk', '🚶', CoachMood.walk, Say('مشي ربع ساعة', 'Walk for 15 minutes'),
      Say('البس الكوتشي، وأنا سابقك ع الباب.', 'Put your shoes on. I am already at the door.', 'البسي الكوتشي، وأنا سابقاكي ع الباب.'), 17 * 60),
  PackHabit('habit:stretch', 'stretch', '🤸', CoachMood.stretch, Say('فرد الجسم', 'Stretch'),
      Say('افرد جسمك معايا، خمس دقايق.', 'Stretch with me, five minutes.', 'افردي جسمك معايا، خمس دقايق.'), 11 * 60),
  PackHabit('habit:food', 'apple', '🍎', CoachMood.dates, Say('أكلة صحية', 'Something healthy'),
      Say('كُل حاجة تفرّح جسمك النهارده.', 'Eat something your body will thank you for.', 'كُلي حاجة تفرّح جسمك النهارده.'), 13 * 60),
  PackHabit('habit:medicine', 'capsule', '💊', CoachMood.water, Say('الدوا في معاده', 'Medicine on time'),
      Say('معاد دواك. خده مع كوباية مياه.', 'Time for your medicine, with a glass of water.', 'معاد دواكي. خديه مع كوباية مياه.'), 9 * 60, private: true),
  PackHabit('habit:phone', 'phone', '📱', CoachMood.phone, Say('ساعة من غير موبايل', 'An hour without the phone'),
      Say('نيّم الموبايل ساعة، وارجع لنفسك.', 'Put the phone to bed for an hour, and come back to yourself.', 'نيّمي الموبايل ساعة، وارجعي لنفسك.'), 20 * 60),
  PackHabit('habit:charity', 'giving', '🤲', CoachMood.money, Say('صدقة صغيرة', 'A small charity'),
      Say('حاجة بسيطة تطلّعها النهارده، ولو جنيه.', 'Give something small today, even one coin.', 'حاجة بسيطة تطلّعيها النهارده، ولو جنيه.'), 12 * 60, private: true),
  PackHabit('habit:plant', 'plant', '🌱', CoachMood.pour, Say('سقي الزرع', 'Water the plants'),
      Say('زرعتك عطشانة. نسقيها سوا؟', 'Your plant is thirsty. Shall we water it?'), 8 * 60),
  PackHabit('habit:skin', 'cream', '💞', CoachMood.happy, Say('العناية بالبشرة', 'Skin care'),
      Say('دقيقتين دلع لوشك. تستاهل.', 'Two kind minutes for your skin. You deserve them.', 'دقيقتين دلع لوشك يا قمر. تستاهلي.'), 21 * 60),
  PackHabit('habit:smoke', 'breath', '🌿', CoachMood.strong, Say('يوم من غير تدخين', 'A day without smoking'),
      Say('نفس نضيف كمان، وإنت أقوى منها.', 'One more clean breath. You are stronger than it.', 'نفس نضيف كمان، وإنتي أقوى منها.'), 10 * 60, private: true),
];

/// What the coach can do along with a habit the user makes up.
const habitMoves = [
  CoachMood.strong, CoachMood.read, CoachMood.write, CoachMood.walk, CoachMood.pour, CoachMood.tea, //
  CoachMood.call, CoachMood.sweep, CoachMood.brush, CoachMood.flower, CoachMood.run, CoachMood.happy,
];

/// Said about a habit whose own words don't exist or stay off a locked phone.
const anyHabit = Say('عندنا عادة صغيرة النهارده', 'We have a small habit today');
const anyHabitLine = Say('دقيقتين بس، وأعملها معاك.', 'Just two minutes, and I will do it with you.', 'دقيقتين بس، وأعملها معاكي.');
