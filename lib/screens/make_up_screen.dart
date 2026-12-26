import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_localizations.dart';
import '../logic/day_score.dart' show fardPrayers;
import '../logic/make_up.dart';
import '../logic/prayer_schedule.dart' show timeProvider;
import '../logic/rest_days.dart';
import '../models/user_role.dart';
import '../providers/app_providers.dart';
import '../providers/companion_provider.dart';
import '../providers/rukhsah_provider.dart';
import '../providers/seasonal_provider.dart' show hijriOffsetProvider;
import '../services/paper_sounds.dart';
import '../theme/app_palette.dart';
import '../theme/app_tokens.dart';
import '../widgets/companion/coach_moment.dart';
import '../widgets/illustrations/base.dart';
import '../widgets/illustrations/coach.dart' show CoachMood;
import '../widgets/illustrations/coach_scenes.dart';
import '../widgets/illustrations/held_icons.dart' show datesPainter;
import '../widgets/illustrations/light_icons.dart';
import '../widgets/journal/paper.dart';
import '../widgets/journal/sketch.dart';
import '../widgets/ui/motion.dart';
import '../widgets/ui/paper_button.dart';
import '../widgets/ui/picture_card.dart';
import '../widgets/ui/undo.dart';

const _datesColor = Color(0xFF4F9C95);

(IlloPainterFn, Color) _look(String kind) {
  final i = fardPrayers.indexOf(kind);
  if (i < 0) return (datesPainter, _datesColor);
  final paint = lanternPainter(lanternGlass[i]);
  return ((canvas, size, t, done, c) => paint(canvas, size, t, 1, c), lanternGlass[i]); // always lit: no lamp is out here
}

/// Fasts of Ramadan her days of rest already added up. They're counted there
/// and only shown here, so nobody writes them twice.
final _owedProvider = Provider<int>((ref) => ref.watch(userRoleProvider) != UserRole.adultFemale
    ? 0
    : ref.watch(restDaysProvider).owed(ref.watch(timeProvider), offset: ref.watch(hijriOffsetProvider)));

String _name(AppLocalizations l10n, String kind) => l10n.get(kind == MakeUp.fasting ? 'mkFasting' : kind);

/// The way in, under the day's prayers.
class MakeUpDoor extends ConsumerWidget {
  const MakeUpDoor({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    return Semantics(
      button: true,
      child: TapScale(
        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const MakeUpScreen())),
        child: SketchBorder(
          color: _datesColor.withValues(alpha: 0.6),
          seed: 29,
          fill: Color.alphaBlend(_datesColor.withValues(alpha: 0.1), p.card),
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          child: Row(children: [
            Illustration(painter: _look('isha').$1, color: _datesColor, size: 48),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(l10n.get('mkTitle'), style: context.text.titleMedium?.copyWith(color: p.ink)),
                Text(l10n.get('mkDoor', her: ref.watch(speaksToHerProvider)), style: context.text.labelLarge?.copyWith(color: p.muted, height: 1.35)),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

/// The make-up log: a number the user wrote for each prayer and for fasting,
/// going down one at a time. No dates, no colours of blame, and no reminders.
class MakeUpScreen extends ConsumerWidget {
  const MakeUpScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final log = ref.watch(makeUpProvider), her = ref.watch(speaksToHerProvider);
    final owed = ref.watch(_owedProvider);
    int left(String k) => log.leftOf(k) + (k == MakeUp.fasting ? owed : 0);
    final open = [for (final k in MakeUp.kinds) if (left(k) > 0) k];

    void one(String kind) {
      HapticFeedback.lightImpact();
      PaperSounds.play(PaperSound.check);
      final VoidCallback back;
      if (kind == MakeUp.fasting && owed > 0) {
        final days = ref.read(restDaysProvider.notifier);
        void add(int n) => days.put(RestDays.saved().makeUp(n));
        add(1);
        back = () {
          if (days.mounted) add(-1); // also once the page is closed
        };
      } else {
        back = ref.read(makeUpProvider.notifier).one(kind);
      }
      offerUndo(ScaffoldMessenger.of(context), l10n, l10n.fmt('mkWritten', {'k': _name(l10n, kind)}), back);
    }

    return Scaffold(
      appBar: AppBar(title: Text(l10n.get('mkTitle'))),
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
                  scene: open.isEmpty && log.doneInAll > 0 ? CoachScene.proud : CoachScene.rest,
                  doing: open.isEmpty && log.doneInAll > 0 ? null : CoachMood.dua,
                  size: 190,
                  title: l10n.get(open.isNotEmpty ? 'mkHello' : (log.doneInAll > 0 ? 'mkAllDone' : 'mkEmpty'), her: her),
                  line: l10n.get(open.isEmpty && log.doneInAll == 0 ? 'mkEmptyLine' : 'mkLine', her: her),
                ),
              ),
              const SizedBox(height: 18),
              PicturePairs([
                for (final k in open)
                  PictureCard(
                    look: _look(k),
                    seed: MakeUp.kinds.indexOf(k),
                    label: _name(l10n, k),
                    line: l10n.fmt('mkLeft', {'n': left(k)}),
                    button: l10n.get(k == MakeUp.fasting ? 'mkOneDay' : 'mkOne'),
                    onTap: () => one(k),
                  ),
              ]),
              if (log.doneInAll > 0) ...[
                const SizedBox(height: 16),
                Text(l10n.fmt('mkDone', {'n': log.doneInAll}, her: her), textAlign: TextAlign.center, style: context.text.titleMedium?.copyWith(color: p.ink)),
              ],
              const SizedBox(height: 18),
              Center(
                child: PaperButton(
                  label: l10n.get(open.isEmpty ? 'mkWrite' : 'mkEdit', her: her),
                  color: _datesColor,
                  filled: open.isEmpty,
                  onTap: () => showModalBottomSheet<void>(context: context, isScrollControlled: true, showDragHandle: true, builder: (_) => const _Numbers()),
                ),
              ),
              const SizedBox(height: 22),
              Text(l10n.get('mkAsk', her: her), textAlign: TextAlign.center, style: context.text.bodyMedium?.copyWith(color: p.muted, height: 1.5)),
              const SizedBox(height: 6),
              Text(l10n.get('heldPrivate'), textAlign: TextAlign.center, style: context.text.labelMedium?.copyWith(color: p.muted)),
            ]),
          ),
        ),
      ),
    );
  }
}

/// A number for each, typed or stepped. An estimate is fine.
class _Numbers extends ConsumerStatefulWidget {
  const _Numbers();

  @override
  ConsumerState<_Numbers> createState() => _NumbersState();
}

class _NumbersState extends ConsumerState<_Numbers> {
  late final _fields = {for (final k in MakeUp.kinds) k: TextEditingController(text: _text(ref.read(makeUpProvider).leftOf(k)))};

  static String _text(int n) => n == 0 ? '' : '$n';

  @override
  void dispose() {
    for (final f in _fields.values) {
      f.dispose();
    }
    super.dispose();
  }

  int _now(String k) => MakeUp.read(_fields[k]!.text) ?? 0;

  void _save() {
    final notifier = ref.read(makeUpProvider.notifier);
    for (final k in MakeUp.kinds) {
      if (_now(k) != ref.read(makeUpProvider).leftOf(k)) notifier.write(k, _now(k));
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(l10n.get('mkAbout', her: ref.watch(speaksToHerProvider)), textAlign: TextAlign.center, style: context.text.bodyLarge?.copyWith(color: p.ink, height: 1.4)),
          if (ref.watch(_owedProvider) case final n when n > 0) ...[
            const SizedBox(height: 6),
            Text(l10n.fmt('mkOwed', {'n': n}), textAlign: TextAlign.center, style: context.text.titleSmall?.copyWith(color: p.muted, height: 1.4)),
          ],
          const SizedBox(height: 10),
          for (final k in MakeUp.kinds)
            Row(children: [
              Illustration(painter: _look(k).$1, color: _look(k).$2, size: 44),
              const SizedBox(width: 10),
              Expanded(child: Text(_name(l10n, k), style: context.text.titleMedium?.copyWith(color: p.ink))),
              SizedBox(
                width: 110,
                child: TextField(
                  key: ValueKey('makeUp_$k'),
                  controller: _fields[k],
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  inputFormatters: [FilteringTextInputFormatter.allow(RegExp('[0-9٠-٩]')), LengthLimitingTextInputFormatter(4)],
                  decoration: InputDecoration(hintText: '0', labelText: null, semanticCounterText: _name(l10n, k)),
                  style: context.text.titleLarge?.copyWith(color: p.ink),
                ),
              ),
            ]),
          const SizedBox(height: 16),
          Center(child: PaperButton(label: l10n.get('mkSave', her: ref.watch(speaksToHerProvider)), color: _datesColor, filled: true, onTap: _save)),
        ]),
      ),
    );
  }
}
