import '../logic/companion.dart' show Say;
import '../widgets/illustrations/coach.dart' show CoachMood;

/// Raise it, and rewrite [news], with each version that has something to show.
const newsId = 1;

/// What the last version brought, in three lines.
const news = [
  (CoachMood.gift, Say('أهلك بقوا هنا', 'Your family is here'), Say('كل واحد ليه رسمة ولون. لبّسهم زي ما تحب.', 'Each one has a drawing and a colour. Dress them as you like.', 'كل واحد ليه رسمة ولون. لبّسيهم زي ما تحبي.')),
  (CoachMood.think, Say('فكرة النهارده', "Today's idea"), Say('كروت صغيرة تقلّبها، واللي يعجبك يدخل يومك.', 'Small cards to flip through. What you like joins your day.', 'كروت صغيرة تقلّبيها، واللي يعجبك يدخل يومك.')),
  (CoachMood.thumb, Say('اتفقنا', "It's agreed"), Say('حدد معاد مع حد، وابعتله الكارت.', 'Set a time with someone and send them the card.', 'حددي معاد مع حد، وابعتيله الكارت.')),
];
