import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../../data/docs/heart.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/app_providers.dart';
import '../../providers/companion_provider.dart';
import '../../screens/mushaf_screen.dart';
import '../../theme/app_palette.dart';
import '../journal/sketch.dart';
import 'notebook.dart';
import '../../data/docs/synced_doc.dart' show dayKey;

String _id(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// At night, two minutes to close the day: how it was, one line about it, and
/// one thing for tomorrow. Shown once a night, and gone once closed or put off.
class NightClose extends ConsumerStatefulWidget {
  const NightClose({super.key});

  /// From eight in the evening, on today's page, until it is closed.
  static bool due(DateTime now, DateTime day) =>
      DateUtils.isSameDay(now, day) && now.hour >= 20 && Hive.box('settings').get('nightClosed') != _id(now);

  @override
  ConsumerState<NightClose> createState() => _NightCloseState();
}

class _NightCloseState extends ConsumerState<NightClose> {
  final _line = TextEditingController(), _tomorrow = TextEditingController();
  bool _gone = false;

  @override
  void dispose() {
    _line.dispose();
    _tomorrow.dispose();
    super.dispose();
  }

  void _close() {
    final day = ref.read(currentDateProvider), entry = ref.read(dailyEntryProvider.notifier), line = _line.text.trim();
    if (line.isNotEmpty) {
      final was = ref.read(dailyEntryProvider).reflection.trim();
      entry.updateReflection(was.isEmpty ? line : '$was\n$line');
    }
    if (_tomorrow.text.trim().isNotEmpty) entry.planTomorrow(_tomorrow.text);
    Hive.box('settings').put('nightClosed', _id(day));
    HapticFeedback.lightImpact();
    setState(() => _gone = true);
  }

  @override
  Widget build(BuildContext context) {
    if (_gone) return const SizedBox();
    final l10n = AppLocalizations.of(context), her = ref.watch(speaksToHerProvider), p = context.palette;
    final day = dayKey(ref.watch(currentDateProvider)), picked = ref.watch(heartProvider).moodsOn(day)['night'];
    const ink = Color(0xFF7A62A8);
    InputDecoration hint(String key) => InputDecoration(
          hintText: l10n.get(key, her: her),
          hintStyle: context.text.bodyLarge?.copyWith(color: context.pencil),
          isDense: true,
          filled: false,
          contentPadding: const EdgeInsets.symmetric(vertical: 10),
          border: UnderlineInputBorder(borderSide: BorderSide(color: p.ruled)),
          enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: p.ruled)),
        );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: SketchBorder(
        color: ink,
        seed: 83,
        fill: ink.withValues(alpha: 0.05),
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(l10n.get('nightTitle', her: her), style: context.text.headlineSmall?.copyWith(color: context.myInk, height: 1.3)),
          Text(l10n.get('nightHow', her: her), style: context.text.bodyMedium?.copyWith(color: context.pencil)),
          const SizedBox(height: 6),
          Wrap(spacing: 4, runSpacing: 4, children: [
            for (final m in adultMoods)
              InkWord(l10n.get(m.labelKey, her: her), small: true, on: picked == m.emoji, patch: ink.withValues(alpha: 0.5), onTap: () {
                HapticFeedback.selectionClick();
                ref.read(heartProvider.notifier).setMood(day, 'night', m.emoji);
              }),
          ]),
          TextField(controller: _line, maxLines: 2, minLines: 1, style: context.text.bodyLarge?.copyWith(color: context.myInk), decoration: hint('nightLine')),
          TextField(controller: _tomorrow, maxLines: 1, style: context.text.bodyLarge?.copyWith(color: context.myInk), decoration: hint('nightTomorrow')),
          const SizedBox(height: 8),
          Row(children: [
            InkWord(l10n.get('nightDone', her: her), small: true, on: true, patch: const Color(0xFF6BAA8A), onTap: _close),
            const Spacer(),
            InkWord(l10n.get('notTonight'), small: true, color: context.pencil, patch: context.pencil.withValues(alpha: 0.4), onTap: () {
              Hive.box('settings').put('nightClosed', _id(ref.read(currentDateProvider)));
              setState(() => _gone = true);
            }),
          ]),
        ]),
      ),
    );
  }
}

/// After three days or more away: no count of what was missed, only one small
/// thing to begin again with. Shown once, on the first page of the return.
class WelcomeBack extends ConsumerStatefulWidget {
  const WelcomeBack({super.key});

  @override
  ConsumerState<WelcomeBack> createState() => _WelcomeBackState();
}

class _WelcomeBackState extends ConsumerState<WelcomeBack> {
  late final bool _show;
  bool _gone = false;

  @override
  void initState() {
    super.initState();
    final box = Hive.box('settings'), now = DateTime.now(), seen = DateTime.tryParse(box.get('lastSeenDay', defaultValue: '') as String);
    _show = seen != null && DateUtils.dateOnly(now).difference(DateUtils.dateOnly(seen)).inDays >= 3;
    box.put('lastSeenDay', _id(now));
  }

  @override
  Widget build(BuildContext context) {
    if (!_show || _gone) return const SizedBox();
    final l10n = AppLocalizations.of(context), her = ref.watch(speaksToHerProvider), name = ref.watch(companionPrefsProvider).name.trim();
    const ink = Color(0xFF4E8A6A);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: SketchBorder(
        color: ink,
        seed: 91,
        fill: ink.withValues(alpha: 0.05),
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(name.isEmpty ? l10n.get('backMissed', her: her) : l10n.fmt('backMissedName', {'n': name}, her: her), style: context.text.headlineSmall?.copyWith(color: context.myInk, height: 1.3)),
          Text(l10n.get('backNoCount', her: her), style: context.text.bodyLarge?.copyWith(color: context.myInk, height: 1.4)),
          const SizedBox(height: 8),
          Wrap(spacing: 6, runSpacing: 6, children: [
            InkWord(l10n.get('backRead', her: her), small: true, patch: ink.withValues(alpha: 0.5), onTap: () {
              setState(() => _gone = true);
              MushafScreen.open(context);
            }),
            InkWord(l10n.get('backPray', her: her), small: true, on: true, patch: ink.withValues(alpha: 0.5), onTap: () => setState(() => _gone = true)),
          ]),
        ]),
      ),
    );
  }
}
