import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/gentle_words.dart';
import '../l10n/app_localizations.dart';
import '../logic/night_catch_up.dart';
import '../logic/prayer_schedule.dart';
import '../logic/prayer_settings.dart';
import '../providers/app_providers.dart';
import '../providers/companion_provider.dart';
import '../providers/preferences_provider.dart';
import '../services/paper_sounds.dart';
import '../theme/app_palette.dart';
import '../theme/app_tokens.dart';
import '../widgets/ai/held_back_sheet.dart';
import '../widgets/companion/coach_moment.dart';
import '../widgets/habits/my_habits_card.dart' show clockOf;
import '../widgets/illustrations/coach.dart' show CoachMood;
import '../widgets/illustrations/coach_scenes.dart';
import '../widgets/illustrations/habit_icons.dart' show mushafPainter, prayingPainter;
import '../widgets/journal/paper.dart';
import '../widgets/ui/picture_card.dart';
import '../widgets/ui/quote_card.dart';

/// Last night's portion and prayer, made up in the morning. Voluntary, never
/// scored, and gone by Dhuhr.
class NightScreen extends ConsumerStatefulWidget {
  const NightScreen({super.key});

  static Future<void> open(BuildContext context) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const NightScreen()));

  @override
  ConsumerState<NightScreen> createState() => _NightScreenState();
}

class _NightScreenState extends ConsumerState<NightScreen> {
  // what was open when the page was: ticking one must not take its card away
  late final List<NightThing> _things = ref.read(nightLeftProvider);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final lang = ref.watch(localeProvider).languageCode, her = ref.watch(speaksToHerProvider);
    final done = ref.watch(nightDoneProvider), now = currentTime(ref);
    final schedule = PrayerSchedule.of(ref.watch(cityProvider), now, rules: ref.watch(prayerRulesProvider));
    final all = _things.isNotEmpty && _things.every(done.contains);
    const colors = {NightThing.quran: Color(0xFF3F8F6B), NightThing.prayer: Color(0xFF6C7BC4)};

    PictureCard card(NightThing x) {
      final open = isOpenNow(x, schedule, now), from = catchUpTime(x, schedule).$1;
      final isDone = done.contains(x);
      return PictureCard(
        look: (x == NightThing.quran ? mushafPainter : prayingPainter(her: her), colors[x]!),
        seed: x.index,
        size: 120,
        on: isDone,
        label: l10n.get(x == NightThing.quran ? 'ntQuran' : 'ntPrayer'),
        line: !open && now.isBefore(from) ? l10n.fmt('ntFrom', {'t': clockOf(context, from.hour * 60 + from.minute)}) : l10n.get(x == NightThing.quran ? 'ntQuranLine' : 'ntPrayerLine'),
        button: open && !isDone ? l10n.get(x == NightThing.quran ? 'ntRead' : 'ntPrayed') : null,
        onTap: !open && !isDone
            ? null
            : () {
                HapticFeedback.lightImpact();
                if (!isDone) PaperSounds.play(PaperSound.check);
                ref.read(nightDoneProvider.notifier).set(x, !isDone);
              },
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(l10n.get('ntTitle'))),
      body: SingleChildScrollView(
        child: PaperBackground(
          kind: PaperKind.ruled,
          margin: false,
          child: Container(
            constraints: BoxConstraints(minHeight: MediaQuery.sizeOf(context).height),
            padding: const EdgeInsets.fromLTRB(AppSpace.page, 12, AppSpace.page, 60),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Center(
                child: CoachMoment(
                  scene: all ? CoachScene.proud : CoachScene.hello,
                  doing: all ? null : CoachMood.lantern,
                  size: 190,
                  title: l10n.get(all ? 'ntDone' : 'ntHello', her: her),
                  line: l10n.get(all ? 'ntDoneLine' : 'ntLine', her: her),
                ),
              ),
              const SizedBox(height: 18),
              if (_things.length == 1) Center(child: SizedBox(width: 230, child: card(_things.single))) else PicturePairs([for (final x in _things) card(x)]),
              for (final x in _things) ...[
                const SizedBox(height: 16),
                QuoteCard(x == NightThing.quran ? nightQuran : nightPrayer, color: colors[x]!, lang: lang),
              ],
              const SizedBox(height: 18),
              if (!all)
                Center(
                  child: TextButton(
                    onPressed: () => showHeldBack(context, ref),
                    child: Text(l10n.get('heldTitle'), style: context.text.titleSmall?.copyWith(color: p.pen)),
                  ),
                ),
              Text(l10n.get('ntExtra'), textAlign: TextAlign.center, style: context.text.labelLarge?.copyWith(color: p.muted, height: 1.4)),
            ]),
          ),
        ),
      ),
    );
  }
}
