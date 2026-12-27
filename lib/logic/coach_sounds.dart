import '../services/paper_sounds.dart' show PaperSound;
import '../widgets/illustrations/coach.dart' show CoachMood;

/// How long a move with a sound takes, from beginning to end: the recordings
/// keep this pace.
const heardPace = Duration(milliseconds: 4200);

/// The sound of a move, and how far into its loop it's heard (0 to 1), so it
/// comes with what is seen. Most moves are silent, and worship always is.
({PaperSound sound, double at})? soundOf(CoachMood move) => switch (move) {
      CoachMood.water => (sound: PaperSound.drink, at: 0.44),
      CoachMood.tea => (sound: PaperSound.drink, at: 0.38),
      CoachMood.pour => (sound: PaperSound.pour, at: 0.18),
      CoachMood.clap => (sound: PaperSound.clap, at: 0.143),
      CoachMood.sweep => (sound: PaperSound.sweep, at: 0.05),
      CoachMood.brush => (sound: PaperSound.brush, at: 0.13),
      CoachMood.run => (sound: PaperSound.steps, at: 0.02),
      CoachMood.write => (sound: PaperSound.scribble, at: 0.01),
      CoachMood.stretch => (sound: PaperSound.cloth, at: 0.05),
      CoachMood.hug => (sound: PaperSound.cloth, at: 0.26),
      _ => null,
    };
