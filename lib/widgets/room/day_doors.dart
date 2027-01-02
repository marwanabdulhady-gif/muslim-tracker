import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../../data/docs/heart.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/app_providers.dart';
import '../../providers/companion_provider.dart';
import '../../screens/assistants_screen.dart';
import '../../screens/mushaf_screen.dart';
import '../../services/assistant_hub.dart';
import '../../services/assistant_invites.dart';
import '../../theme/app_palette.dart';
import '../illustrations/base.dart' show Illustration;
import '../illustrations/guest_icons.dart' show shutDoorPainter;
import '../journal/sketch.dart';
import 'notebook.dart';
import 'verse_act.dart' show VerseActNight;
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
          const VerseActNight(),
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

/// One line while an assistant stands at the door, waiting to be let in.
class DoorLine extends ConsumerWidget {
  const DoorLine({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final it = ref.watch(latestInviteProvider).valueOrNull;
    if (it == null || !it.knocked) return const SizedBox();
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Semantics(
        button: true,
        child: InkWell(
          onTap: () async {
            await AssistantsScreen.open(context);
            ref.invalidate(latestInviteProvider);
          },
          borderRadius: BorderRadius.circular(10),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Row(children: [
              const Illustration(painter: shutDoorPainter, color: Color(0xFF3F6E9A), size: 40),
              const SizedBox(width: 10),
              Expanded(child: Text(l10n.fmt('guestDoorLine', {'who': it.name}, her: ref.watch(speaksToHerProvider)), style: context.text.titleMedium?.copyWith(color: context.myInk, height: 1.3))),
              Icon(l10n.isRtl ? Icons.chevron_left_rounded : Icons.chevron_right_rounded, color: context.pencil),
            ]),
          ),
        ),
      ),
    );
  }
}

/// What an assistant sent for this day: what records by itself is shown
/// with a way back; prayers, Quran, focus and notes wait for a tap.
class InboxCard extends ConsumerStatefulWidget {
  const InboxCard({super.key});

  @override
  ConsumerState<InboxCard> createState() => _InboxCardState();
}

class _InboxCardState extends ConsumerState<InboxCard> {
  final _undo = <String, void Function()>{}; // applied here, by id
  final _shown = <String, InboxItem>{};
  final _handled = <String>{};
  bool _open = false; // one closed line until tapped

  String _line(AppLocalizations l10n, InboxItem it, bool her) {
    final t = (it.item['text'] as String? ?? '').trim();
    int n(String k) => (it.item[k] as num?)?.toInt() ?? 0;
    return switch (it.kind) {
      'prayer' => l10n.fmt(it.item['on_time'] == true ? 'inboxPrayerOnTime' : 'inboxPrayer', {'p': l10n.get(it.item['prayer'] as String? ?? '')}, her: her),
      'quran_pages' => l10n.fmt('inboxQuran', {'n': n('pages')}, her: her),
      'task_done' => l10n.fmt('inboxTaskDone', {'t': t}, her: her),
      'task_add' => l10n.fmt('inboxTaskAdd', {'t': t}),
      'focus' => l10n.fmt('inboxFocus', {'n': n('minutes'), 't': t}),
      'sport' => l10n.fmt('inboxSport', {'n': n('minutes'), 't': (it.item['activity'] as String? ?? '').trim()}),
      'water' => l10n.fmt('inboxWater', {'n': n('glasses')}),
      _ => t,
    };
  }

  void _take(InboxItem it, String status) {
    if (status == 'applied') _undo[it.id] = applyInboxItem(ref, it);
    _handled.add(it.id);
    _shown[it.id] = it.withStatus(status);
    ref.read(assistantHubProvider).mark(it.id, status).catchError((_) {});
    HapticFeedback.selectionClick();
    setState(() {});
  }

  void _back(InboxItem it) {
    _undo.remove(it.id)?.call();
    _shown[it.id] = it.withStatus('undone');
    ref.read(assistantHubProvider).mark(it.id, 'undone').catchError((_) {});
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context), her = ref.watch(speaksToHerProvider), day = dayKey(ref.watch(currentDateProvider));
    final waiting = ref.watch(assistantInboxProvider).valueOrNull ?? const <InboxItem>[];
    for (final it in waiting) {
      if (it.day != day || _handled.contains(it.id)) continue;
      _shown[it.id] = it;
      // what records by itself is recorded now, after this frame
      if (!it.waitsForTap) {
        _handled.add(it.id);
        WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? _take(it, 'applied') : null);
      }
    }
    final items = [for (final it in _shown.values) if (it.day == day && it.status != 'declined') it];
    if (items.isEmpty) return const SizedBox();
    final sources = {for (final it in items) it.source}.join(l10n.isRtl ? '، ' : ', ');
    const ink = Color(0xFF3F6E9A);
    final n = items.length;
    final count = l10n.fmt(switch (n) { 1 => 'inboxCount1', 2 => 'inboxCount2', <= 10 => 'inboxCount', _ => 'inboxCountMany' }, {'n': n, 's': sources});
    final waitingNow = [for (final it in items) if (it.status == 'waiting') it];
    if (!_open) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Semantics(
          button: true,
          label: count,
          excludeSemantics: true,
          child: InkWell(
            onTap: () => setState(() => _open = true),
            borderRadius: BorderRadius.circular(10),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Row(children: [
                const Icon(Icons.mark_email_unread_outlined, size: 20, color: ink),
                const SizedBox(width: 8),
                Expanded(child: Text(count, style: context.text.titleMedium?.copyWith(color: context.myInk, height: 1.3))),
                Icon(l10n.isRtl ? Icons.chevron_left_rounded : Icons.chevron_right_rounded, color: context.pencil),
              ]),
            ),
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: SketchBorder(
        color: ink,
        seed: 97,
        fill: ink.withValues(alpha: 0.05),
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          InkWell(
            onTap: () => setState(() => _open = false),
            child: Text(count, style: context.text.titleMedium?.copyWith(color: context.myInk, height: 1.3)),
          ),
          for (final it in items)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(children: [
                Expanded(
                  child: Text(
                    _line(l10n, it, her),
                    style: context.text.bodyLarge?.copyWith(
                      color: it.status == 'undone' ? context.pencil : context.myInk,
                      decoration: it.status == 'undone' ? TextDecoration.lineThrough : null,
                      height: 1.35,
                    ),
                  ),
                ),
                if (it.status == 'waiting') ...[
                  InkWord(l10n.get('inboxTake', her: her), small: true, on: true, patch: const Color(0xFF6BAA8A), onTap: () => _take(it, 'applied')),
                  InkWord(l10n.get('inboxNo'), small: true, color: context.pencil, patch: context.pencil.withValues(alpha: 0.4), onTap: () => _take(it, 'declined')),
                ] else if (it.status == 'applied' && _undo.containsKey(it.id))
                  InkWord(l10n.get('inboxBack', her: her), small: true, color: context.pencil, patch: context.pencil.withValues(alpha: 0.4), onTap: () => _back(it))
                else if (it.status == 'applied')
                  Text('✓', style: context.text.titleMedium?.copyWith(color: const Color(0xFF2E6E50))),
              ]),
            ),
          if (waitingNow.length > 1)
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: InkWord(l10n.get('inboxTakeAll', her: her), small: true, on: true, patch: const Color(0xFF6BAA8A), onTap: () {
                for (final it in waitingNow) {
                  _take(it, 'applied');
                }
              }),
            ),
          if (items.every((it) => it.status != 'waiting'))
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: InkWord(l10n.get('inboxOk'), small: true, patch: ink.withValues(alpha: 0.4), onTap: () => setState(() => _shown.removeWhere((_, it) => it.day == day))),
            ),
        ]),
      ),
    );
  }
}
