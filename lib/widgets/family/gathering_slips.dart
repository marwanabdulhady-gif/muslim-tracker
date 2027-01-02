import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/family/doors.dart';
import '../../data/family/family.dart';
import '../../providers/door_provider.dart';
import '../../theme/app_palette.dart';
import 'door_parts.dart';
import 'door_slips.dart';

/// The next time a gathering meets: coming, or not this time. Numbers only,
/// for that day only.
class SittingSlip extends ConsumerWidget {
  final HaraCircle circle;
  final VoidCallback onPaper, onWho;
  final Widget? top;
  final VoidCallback? onNext; // another sitting of mine
  const SittingSlip({super.key, this.top, this.onNext, required this.circle, required this.onPaper, required this.onWho});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final w = DoorWords.of(context, ref), g = circle.about, c = circle.coming;
    final how = switch (c.count) { 0 => w('comingN0'), 1 => c.me == true ? '' : w('comingN1'), 2 => w('comingN2'), _ => w('comingN', {'n': w.n(c.count)}) };
    Future<void> say(bool yes) async {
      HapticFeedback.selectionClick();
      final wrong = await ref.read(haraProvider.notifier).sayComing(circle.id, yes);
      if (wrong != null && context.mounted) sayBelow(context, w('notNow'));
    }

    return Slip(
      top: top,
      head: circle.group.name,
      says: '${w('meetLine', {'day': w.day(g), 'time': w.time(g), 'place': g.place})}${how.isEmpty ? '' : ' $how'}',
      doing: [
        slipWord(w('coming'), () => say(true), main: c.me == true),
        slipWord(w('notComing'), () => say(false), main: c.me == false),
        slipWord(w('whoIsHere'), onWho, small: true, color: const Color(0xFF6B4A2E)),
        slipWord(w('paper'), onPaper, small: true, color: const Color(0xFF6B4A2E)),
        if (onNext != null) slipWord(w('mineNext'), onNext!, small: true, color: const Color(0xFF6B4A2E)),
      ],
    );
  }
}

/// Someone in a gathering, touched: what can be done, none of it told to them.
class PersonSlip extends ConsumerWidget {
  final HaraCircle circle;
  final FamilyMember person;
  final VoidCallback onShut;
  const PersonSlip({super.key, required this.circle, required this.person, required this.onShut});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final w = DoorWords.of(context, ref), hara = ref.read(haraProvider.notifier);
    Future<void> hide() async {
      final messenger = ScaffoldMessenger.maybeOf(context), undo = w.l10n.get('undo');
      final wrong = await hara.neverSee(circle.id, person.userId);
      onShut();
      messenger?.showSnackBar(SnackBar(
        content: Text(wrong == null ? w('personHidden') : w('notNow')),
        duration: const Duration(seconds: 7),
        persist: false,
        action: wrong == null ? SnackBarAction(label: undo, onPressed: () => hara.seeAgain(person.userId)) : null,
      ));
    }

    return Slip(
      head: person.name,
      says: w('personLine'),
      onClose: onShut,
      middle: Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Column(children: [
          SlipLine(Icons.visibility_off_outlined, w('personHide'), onTap: hide),
          SlipLine(
            Icons.flag_outlined,
            w('personReport'),
            color: slipRed,
            onTap: () => showSlip<void>(
              context,
              (c) => ReportSlip(
                name: person.name,
                send: (why, note) async {
                  final wrong = await hara.report(circle.id, person.userId, why, note);
                  if (wrong != null) throw Exception(wrong);
                },
                after: slipWord(w('personHide'), () {
                  Navigator.maybePop(c);
                  hide();
                }, main: true),
              ),
            ),
          ),
          if (circle.iKeep)
            SlipLine(Icons.person_off_outlined, w('personOut'), color: slipRed, onTap: () async {
              final messenger = ScaffoldMessenger.maybeOf(context), wrong = await hara.keepOut(circle.id, person.userId);
              onShut();
              if (wrong != null) messenger?.showSnackBar(SnackBar(content: Text(w('notNow'))));
            })
          else
            SlipLine(Icons.logout_rounded, w('personLeave'), onTap: () => leaveGathering(context, ref, circle).then((left) => left ? onShut() : null)),
        ]),
      ),
    );
  }
}

/// Leaves a gathering, once they say so again. True when they left.
Future<bool> leaveGathering(BuildContext context, WidgetRef ref, HaraCircle circle) async {
  final w = DoorWords.read(context, ref);
  final sure = await showSlip<bool>(
    context,
    (c) => Slip(
      head: w('paperLeave'),
      says: w('paperLeaveAsk', {'name': circle.group.name}),
      doing: [slipWord(w('paperLeave'), () => Navigator.pop(c, true), main: true, color: slipRed), slipWord(w('doorLater'), () => Navigator.pop(c, false))],
    ),
  );
  if (sure != true) return false;
  final wrong = await ref.read(haraProvider.notifier).leave(circle.id);
  if (wrong != null && context.mounted) sayBelow(context, w('notNow'));
  return wrong == null;
}

/// Everyone in a gathering by first name, and those who can't come to it.
class PeopleSlip extends ConsumerWidget {
  final String circle;
  const PeopleSlip(this.circle, {super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final w = DoorWords.of(context, ref), hara = ref.watch(haraProvider), c = hara.of(circle);
    if (c == null) return const SizedBox.shrink();
    final out = c.iKeep ? ref.watch(keptOutProvider(circle)).valueOrNull ?? const <Hidden>[] : const <Hidden>[];
    return Slip(
      head: c.group.name,
      says: w('paperTaken', {'n': w.n(c.people.length), 'of': w.n(c.about.places)}),
      onClose: () => Navigator.maybePop(context),
      middle: Column(children: [
        for (final p in c.people)
          SlipLine(
            p.userId == c.myId ? Icons.person_rounded : Icons.person_outline_rounded,
            p.userId == c.myId ? '${p.name} (${w.l10n.get('you')})' : p.name,
            end: p.userId == c.myId ? null : const Icon(Icons.more_horiz_rounded, size: 20, color: slipWood),
            onTap: p.userId == c.myId
                ? null
                : () {
                    Navigator.pop(context);
                    showSlip<void>(context, (s) => PersonSlip(circle: c, person: p, onShut: () => Navigator.maybePop(s)));
                  },
          ),
      ]),
      doing: [
        if (out.isNotEmpty) slipWord(w('keptOut', {'n': w.n(out.length)}), () => showSlip<void>(context, (_) => KeptOutSlip(circle)), small: true, color: const Color(0xFF6B4A2E)),
        slipWord(w('paperLeave'), () async {
          final nav = Navigator.of(context);
          if (await leaveGathering(context, ref, c)) nav.popUntil((r) => r is! ModalBottomSheetRoute);
        }, small: true, color: const Color(0xFF7A5A4A)),
      ],
    );
  }
}

/// Those I don't see, each with the way back.
class HiddenSlip extends ConsumerWidget {
  const HiddenSlip({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final w = DoorWords.of(context, ref), all = ref.watch(haraProvider).hidden;
    return Slip(
      head: w('hiddenList', {'n': w.n(all.length)}),
      onClose: () => Navigator.maybePop(context),
      middle: Column(children: [
        for (final h in all) SlipLine(Icons.visibility_off_outlined, h.name, end: slipWord(w('seeAgain'), () => ref.read(haraProvider.notifier).seeAgain(h.id), small: true)),
      ]),
    );
  }
}

/// A new paper, or a change to one: what, where and when.
class WritePaper extends ConsumerStatefulWidget {
  final bool mosque;
  final HaraCircle? was; // being changed
  final void Function(String? id) onDone;
  const WritePaper({super.key, this.mosque = false, this.was, required this.onDone});

  @override
  ConsumerState<WritePaper> createState() => _WritePaperState();
}

class _WritePaperState extends ConsumerState<WritePaper> {
  late final Gathering? _was = widget.was?.about;
  late String _what = _was?.what ?? (widget.mosque ? 'khatma' : 'reading');
  late String _kind = _was?.placeKind ?? (widget.mosque ? 'mosque' : 'library');
  late int _day = _was?.weekday ?? 5;
  late TimeOfDay _at = _was == null ? TimeOfDay(hour: widget.mosque ? 20 : 17, minute: 0) : TimeOfDay(hour: _was!.hour, minute: _was!.minute);
  late final _place = TextEditingController(text: _was?.place), _about = TextEditingController(text: _was?.about);
  late final _name = TextEditingController(text: widget.was?.group.name), _you = TextEditingController(text: widget.was?.me?.name ?? ref.read(haraNameProvider));
  bool _days = false, _busy = false, _touched = false;
  String? _wrong;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _suggest();
  }

  @override
  void dispose() {
    for (final c in [_place, _about, _name, _you]) {
      c.dispose();
    }
    super.dispose();
  }

  /// A name for it, until they write their own.
  void _suggest() {
    if (_touched || widget.was != null) return;
    final w = DoorWords.read(context, ref);
    _name.text = w('name_$_what', {'day': w.l10n.get('day_$_day')});
  }

  Gathering get _g => Gathering(what: _what, about: _about.text.trim(), placeKind: _kind, place: _place.text.trim(), weekday: _day, at: '${_at.hour.toString().padLeft(2, '0')}:${_at.minute.toString().padLeft(2, '0')}');

  Future<void> _hang() async {
    final w = DoorWords.read(context, ref);
    if (_g.place.length < 2 || _name.text.trim().isEmpty || _you.text.trim().isEmpty) return setState(() => _wrong = w('askMissing'));
    setState(() {
      _busy = true;
      _wrong = null;
    });
    final hara = ref.read(haraProvider.notifier), before = {for (final c in ref.read(haraProvider).circles) c.id};
    final wrong = widget.was != null
        ? await hara.change(widget.was!.id, _g)
        : await hara.start(kind: widget.mosque ? 'mosque' : 'club', name: _name.text.trim(), displayName: _you.text.trim(), avatar: ref.read(haraAvatarProvider), g: _g);
    if (!mounted) return;
    if (wrong == null) {
      unawaited(HapticFeedback.mediumImpact());
      return widget.onDone(widget.was?.id ?? ref.read(haraProvider).circles.where((c) => !before.contains(c.id)).firstOrNull?.id);
    }
    setState(() {
      _busy = false;
      _wrong = w(wrong.contains('too many gatherings')
          ? 'askMany'
          : wrong.contains('too many circles')
              ? 'askToday'
              : wrong.contains('held')
                  ? 'doorHeldLine'
                  : 'notNow');
    });
  }

  @override
  Widget build(BuildContext context) {
    final w = DoorWords.of(context, ref), fresh = widget.was == null;
    Widget ask(String q, Widget below) => Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(w(q), style: context.text.titleMedium?.copyWith(color: slipInk, fontWeight: FontWeight.w700)),
            below,
          ]),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Text(fresh ? w(widget.mosque ? 'newMosquePaper' : 'newPaper') : widget.was!.group.name, style: context.text.headlineSmall?.copyWith(color: slipInk, height: 1.3)),
      if (fresh)
        ask('askWhat', Wrap(spacing: 2, children: [
          for (final k in widget.mosque ? Gathering.mosqueWhats : Gathering.whats)
            SlipPick(w('what_$k'), on: _what == k, onTap: () => setState(() {
                  _what = k;
                  _suggest();
                })),
        ])),
      ask('askWhere', Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (!widget.mosque)
          Wrap(spacing: 2, children: [for (final k in Gathering.placeKinds) if (k != 'mosque') SlipPick(w('place_$k'), on: _kind == k, onTap: () => setState(() => _kind = k))]),
        SlipField(_place, label: w(widget.mosque ? 'askPlaceMosque' : 'askPlace'), max: 80),
        Padding(padding: const EdgeInsets.only(top: 3), child: Text(w('askPlaceLine'), style: context.text.bodySmall?.copyWith(color: const Color(0xFF75674F)))),
      ])),
      ask('askWhen', Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 2, children: [
          SlipPick(w('everyDay', {'day': w.l10n.get('day_$_day')}), on: true, onTap: () => setState(() => _days = !_days)),
          SlipPick(w.time(_g), on: true, onTap: () async {
            final t = await showTimePicker(context: context, initialTime: _at);
            if (t != null && mounted) setState(() => _at = t);
          }),
        ]),
        if (_days)
          Wrap(spacing: 2, children: [
            for (final d in const [6, 0, 1, 2, 3, 4, 5])
              SlipPick(w.l10n.get('day_$d'), on: _day == d, onTap: () => setState(() {
                    _day = d;
                    _days = false;
                    _suggest();
                  })),
          ]),
      ])),
      const SizedBox(height: 8),
      if (fresh) ...[
        Listener(onPointerDown: (_) => _touched = true, child: SlipField(_name, label: w('askCalled'))),
        SlipField(_you, label: w('askYou')),
      ],
      SlipField(_about, label: w('askAbout'), max: 140),
      if (_wrong != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_wrong!, textAlign: TextAlign.center, style: context.text.bodyMedium?.copyWith(color: slipRed, height: 1.45))),
      const SizedBox(height: 8),
      Wrap(alignment: WrapAlignment.center, spacing: 14, children: [
        _busy
            ? const SizedBox(height: 46, width: 46, child: Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: slipGreen))))
            : slipWord(w(fresh ? 'paperHang' : 'paperSave'), _hang, main: true),
        slipWord(w('doorLater'), () => widget.onDone(null)),
      ]),
    ]);
  }
}
