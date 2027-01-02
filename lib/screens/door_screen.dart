import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/family/doors.dart';
import '../data/family/family.dart';
import '../logic/ambience.dart';
import '../models/user_role.dart';
import '../providers/app_providers.dart' show userRoleProvider;
import '../providers/companion_provider.dart';
import '../providers/door_provider.dart';
import '../services/notification_service.dart';
import '../widgets/family/door_parts.dart';
import '../widgets/family/door_slips.dart';
import '../widgets/family/family_widgets.dart' show familyAvatars;
import '../widgets/journal/doodle_icons.dart' show EmojiGlyph;
import '../widgets/illustrations/room.dart';
import 'hara_screen.dart';

/// In front of the door an invite leads to: who waits behind it, and one thing
/// to do, knock. Nothing of who is inside is known here.
class DoorScreen extends ConsumerStatefulWidget {
  final String code;
  const DoorScreen(this.code, {super.key});

  static Future<void> open(BuildContext context, String code) => Navigator.of(context).push(PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 420),
        pageBuilder: (_, __, ___) => DoorScreen(code),
        transitionsBuilder: (_, a, __, child) => FadeTransition(opacity: CurvedAnimation(parent: a, curve: Curves.easeOut), child: child),
      ));

  @override
  ConsumerState<DoorScreen> createState() => _DoorScreenState();
}

class _DoorScreenState extends ConsumerState<DoorScreen> {
  DoorView? _view;
  bool _blind = false; // the server can't say who waits: knocking still works
  bool _offline = false, _busy = false, _naming = false;
  JoinStatus? _said;
  late final TextEditingController _name;
  late String _avatar;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: ref.read(companionPrefsProvider).name.trim());
    _avatar = ref.read(userRoleProvider) == UserRole.adultFemale ? '🧕' : '🧔';
    _look();
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  bool get _child => ref.read(userRoleProvider) == UserRole.child;

  Future<void> _look() async {
    if (_child) return;
    setState(() => _offline = false);
    try {
      final v = await ref.read(doorsBackendProvider).peek(widget.code);
      if (!mounted) return;
      ref.read(waitingInviteProvider.notifier).drop(); // they are at its door
      setState(() => _view = v);
    } on NotThereYet {
      if (!mounted) return;
      ref.read(waitingInviteProvider.notifier).drop();
      setState(() => _blind = true);
    } catch (_) {
      if (mounted) setState(() => _offline = true);
    }
  }

  Future<void> _knock() async {
    if (_busy) return;
    if (_name.text.trim().isEmpty) return setState(() => _naming = true);
    setState(() => _busy = true);
    HapticFeedback.mediumImpact();
    JoinAnswer? a;
    try {
      a = await ref.read(familyBackendProvider).ask(widget.code, _name.text.trim(), _avatar);
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _busy = false;
      _said = a?.status;
      _offline = a == null;
    });
    if (a?.ok ?? false) {
      lookAtTheDoors(ref);
      unawaited(NotificationService.requestPermission().catchError((Object _) => false)); // to tell them it opened
    } else if (a?.status == JoinStatus.rules) {
      _rules();
    }
  }

  /// A gathering's door, from whoever hasn't been out to the square yet.
  Future<void> _rules() async {
    final agreed = await HaraScreen.askRules(context);
    if (!mounted || !agreed) return;
    setState(() => _said = null);
    await _look();
  }

  void _shut() {
    ref.read(waitingInviteProvider.notifier).drop(); // the link is still in their messages
    Navigator.maybePop(context);
  }

  @override
  Widget build(BuildContext context) {
    final w = DoorWords.of(context, ref), night = ref.watch(ambienceProvider).light.stars, v = _view;
    return SceneOver(
      needs: 622,
      least: 760,
      painter: (size) => FrontDoorPainter(night: night),
      things: (shift) => [
        Positioned(left: 40, right: 40, top: 250 - 36.0, height: 72, child: Center(child: WallSign(v != null && v.found ? v.name : w('doorSign')))),
      ],
      slip: AnimatedSwitcher(duration: const Duration(milliseconds: 260), child: KeyedSubtree(key: ValueKey((_said, v?.status, _blind, _offline)), child: _slip(w, v))),
    );
  }

  Widget _slip(DoorWords w, DoorView? v) {
    if (_child) return Slip(head: w('doorChild'), says: w('doorChildLine'), doing: [slipWord(w('doorOk'), _shut, main: true)]);
    if (_offline && v == null && !_blind) return Slip(head: w('doorHeadPlain'), says: w('doorOffline'), doing: [slipWord(w.l10n.get('refresh'), _look, main: true), slipWord(w('doorLater'), _shut)]);
    if (v == null && !_blind) return const Slip(middle: SizedBox(height: 96, child: Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: slipGreen)))));

    final g = v?.gathering, close = [slipWord(w('doorOk'), _shut, main: true)];
    final status = switch (_said) {
      JoinStatus.asked => DoorStatus.waiting,
      JoinStatus.already => DoorStatus.already,
      JoinStatus.full => DoorStatus.full,
      JoinStatus.held => DoorStatus.held,
      JoinStatus.otherSide => DoorStatus.otherSide,
      JoinStatus.tooMany => DoorStatus.tooMany,
      JoinStatus.busy => DoorStatus.busy,
      JoinStatus.notFound || JoinStatus.oldCode => DoorStatus.notFound,
      _ => v?.status ?? DoorStatus.open,
    };
    switch (status) {
      case DoorStatus.waiting:
        return Slip(head: w('doorWait'), says: w('doorWaitLine'), doing: close);
      case DoorStatus.already:
        return Slip(head: w('doorIn'), says: w('doorInLine'), doing: [
          slipWord(w('doorGoIn'), () {
            Navigator.of(context).pop();
            if (g != null) HaraScreen.open(context);
          }, main: true)
        ]);
      case DoorStatus.full:
        return Slip(head: w('doorFull'), says: w('doorFullLine'), doing: close);
      case DoorStatus.otherSide:
        return Slip(head: w('doorOther'), says: g == null ? null : w('doorOther_${g.side}'), doing: close);
      case DoorStatus.held:
        return Slip(head: w('doorHeld'), says: w('doorHeldLine'), doing: close);
      case DoorStatus.tooMany:
        return Slip(head: w('doorGone'), says: w('joinTooMany'), doing: [slipWord(w('doorOk'), _shut, main: true)]);
      case DoorStatus.busy:
        return Slip(head: w('doorHeadPlain'), says: w('joinBusy'), doing: [slipWord(w('doorOk'), _shut, main: true)]);
      case DoorStatus.notFound:
        return Slip(head: w('doorGone'), says: _said == JoinStatus.oldCode ? w('joinOldCode') : w('doorGoneLine'), doing: close);
      case DoorStatus.open || DoorStatus.rules:
    }

    final kind = g != null ? 'gathering' : (v?.kind == 'friends' ? 'friends' : 'family');
    final rules = status == DoorStatus.rules;
    return Slip(
      head: v == null || v.by.isEmpty && g == null ? w('doorHeadPlain') : w('doorHead_$kind', {'by': v.by}),
      says: g != null ? (g.about.isEmpty ? null : g.about) : w(v == null ? 'doorLinePlain' : 'doorLine_$kind'),
      middle: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (g != null) ...[
          SlipLine(Icons.schedule_rounded, w.when(g)),
          SlipLine(Icons.place_outlined, g.place),
          Padding(padding: const EdgeInsets.only(top: 6, bottom: 4), child: PlacesRow(v!.sitting, of: g.places)),
          Text(w('doorPlaces', {'n': w.n(v.sitting), 'left': w.n(g.places - v.sitting)}), style: Theme.of(context).textTheme.bodySmall?.copyWith(color: slipSoft, height: 1.5)),
        ],
        if (!rules)
          _naming
              ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  SlipField(_name, label: w('doorName'), autofocus: true, onDone: (_) => setState(() => _naming = _name.text.trim().isEmpty)),
                  const SizedBox(height: 6),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(children: [
                      for (final a in familyAvatars)
                        Semantics(
                          button: true,
                          selected: a == _avatar,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => setState(() => _avatar = a),
                            child: Container(
                              width: 46,
                              height: 46,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(shape: BoxShape.circle, color: a == _avatar ? const Color(0x446BAA8A) : null),
                              child: EmojiGlyph(a, size: 26),
                            ),
                          ),
                        ),
                    ]),
                  ),
                ])
              : SlipLine(Icons.person_outline_rounded, _name.text.trim().isEmpty ? w('doorAsNone') : w('doorAs', {'name': _name.text.trim()}),
                  end: slipWord(w(_name.text.trim().isEmpty ? 'doorName' : 'doorChange'), () => setState(() => _naming = true), small: true)),
        if (_offline) Text(w('notNow'), textAlign: TextAlign.center, style: const TextStyle(color: slipRed, height: 1.5)),
      ]),
      doing: [
        rules ? slipWord(w('doorRules'), _rules, main: true) : slipWord(w('doorKnock'), _knock, main: true),
        slipWord(w('doorLater'), _shut),
        if (g != null)
          slipWord(w('doorReport'), () => showSlip<void>(context, (_) => ReportSlip(send: (why, note) => ref.read(doorsBackendProvider).reportPaper(widget.code, why, note))), small: true, color: const Color(0xFF7A5A4A)),
      ],
    );
  }
}
