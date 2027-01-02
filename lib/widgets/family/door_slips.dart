import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../data/family/doors.dart';
import '../../data/family/family.dart';
import '../../l10n/app_localizations.dart';
import '../../logic/door_link.dart';
import '../../providers/door_provider.dart';
import '../../services/notification_service.dart';
import '../../theme/app_palette.dart';
import 'door_parts.dart';

/// Says one line at the foot of the page.
void sayBelow(BuildContext context, String says, {String? undo, VoidCallback? onUndo}) => ScaffoldMessenger.maybeOf(context)
  ?..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(
    content: Text(says),
    duration: Duration(seconds: undo == null ? 4 : 7),
    persist: false,
    action: undo == null ? null : SnackBarAction(label: undo, onPressed: onUndo!),
  ));

/// A link into a circle, made as the slip opens: to send, or for the phone
/// next to you to photograph. Where the server can't make links yet, the code
/// that was there before is sent.
class InviteSlip extends ConsumerStatefulWidget {
  final FamilyGroup circle;
  final bool iKeep;
  final String keeper; // who opens the door, when it isn't me
  final String? title;
  final VoidCallback? onClose;
  const InviteSlip({super.key, required this.circle, required this.iKeep, this.keeper = '', this.title, this.onClose});

  @override
  ConsumerState<InviteSlip> createState() => _InviteSlipState();
}

class _InviteSlipState extends ConsumerState<InviteSlip> {
  DoorInvite? _one, _group;
  bool _many = false, _old = false;
  String? _wrong;

  @override
  void initState() {
    super.initState();
    _make();
  }

  Future<void> _make() async {
    final many = _many;
    if ((many ? _group : _one) != null) return;
    setState(() => _wrong = null);
    try {
      DoorInvite made;
      try {
        made = await ref.read(doorsBackendProvider).link(widget.circle.id, many: many);
      } on NotThereYet {
        made = DoorInvite(await ref.read(familyBackendProvider).makeInvite(widget.circle.id));
        _old = true;
      }
      if (mounted) setState(() => many ? _group = made : _one = made);
    } catch (e) {
      if (mounted) setState(() => _wrong = '$e'.contains('too many') ? 'inviteTooMany' : 'inviteFailed');
    }
  }

  bool get _gathering => widget.circle.kind == 'club' || widget.circle.kind == 'mosque';

  @override
  Widget build(BuildContext context) {
    final w = DoorWords.of(context, ref), l10n = w.l10n, made = _many ? _group : _one;
    // a link needs an address on the web; without one it is the code, to type
    final asCode = _old || inviteHost.isEmpty;
    final message = made == null
        ? ''
        : asCode
            ? l10n.fmt(_gathering ? 'inviteMessageGathering' : 'inviteMessage', {'name': widget.circle.name, 'code': made.code})
            : w(_gathering ? 'linkMessageGathering' : 'linkMessage', {'name': widget.circle.name, 'link': doorLink(made.code)});
    final says = _many ? w('linkLineMany', {'n': w.n(made?.seats ?? 10)}) : (widget.iKeep ? w('linkLine') : w('linkLineMember', {'keeper': widget.keeper}));
    return Slip(
      head: widget.title ?? w(widget.circle.kind == 'family' ? 'linkTitle' : 'inviteTitle'),
      says: says,
      onClose: widget.onClose ?? () => Navigator.maybePop(context),
      middle: Padding(
        padding: const EdgeInsets.only(top: 10, bottom: 2),
        child: SizedBox(
          height: asCode && made != null ? 64 : 152,
          child: Center(
            child: _wrong != null
                ? Text(l10n.get(_wrong!), textAlign: TextAlign.center, style: context.text.bodyMedium?.copyWith(color: slipRed, height: 1.5))
                : made == null
                    ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: slipGreen))
                    : asCode
                        ? Directionality(textDirection: TextDirection.ltr, child: FittedBox(child: Text(made.code, style: context.text.titleLarge?.copyWith(color: slipInk, fontWeight: FontWeight.w800, letterSpacing: 2))))
                        : InkQr(doorLink(made.code), size: 148),
          ),
        ),
      ),
      doing: [
        if (made != null)
          slipWord(w(asCode ? 'inviteSend' : 'linkSend'), () {
            HapticFeedback.lightImpact();
            unawaited(SharePlus.instance.share(ShareParams(text: message)));
            // so that a knock can be told
            unawaited(NotificationService.requestPermission().catchError((Object _) => false));
          }, main: true),
        if (made != null && asCode)
          slipWord(w('inviteCopy'), () {
            Clipboard.setData(ClipboardData(text: message));
            sayBelow(context, w('inviteCopied'));
          }),
        if (_wrong != null) slipWord(l10n.get('refresh'), _make, main: true),
        if (!_old && !_gathering && (made != null))
          slipWord(w(_many ? 'linkOne' : 'linkMany'), () {
            setState(() => _many = !_many);
            _make();
          }),
        if (!_old && made != null)
          slipWord(w('linkClose'), () async {
            final messenger = ScaffoldMessenger.maybeOf(context), done = w('linkClosed'), not = w('notNow');
            try {
              await ref.read(doorsBackendProvider).closeLinks(widget.circle.id);
              messenger?.showSnackBar(SnackBar(content: Text(done)));
              if (mounted) (widget.onClose ?? () => Navigator.maybePop(context))();
            } catch (_) {
              messenger?.showSnackBar(SnackBar(content: Text(not)));
            }
          }, small: true, color: const Color(0xFF7A5A4A)),
      ],
    );
  }
}

/// Whoever knocks: open, leave them waiting, or say they aren't known.
class KnockSlip extends ConsumerStatefulWidget {
  final Knock knock;
  final VoidCallback onShut;
  final void Function(JoinRequest who)? onCameIn;
  const KnockSlip({super.key, required this.knock, required this.onShut, this.onCameIn});

  @override
  ConsumerState<KnockSlip> createState() => _KnockSlipState();
}

class _KnockSlipState extends ConsumerState<KnockSlip> {
  bool _busy = false;

  Future<void> _open() async {
    if (_busy) return;
    setState(() => _busy = true);
    HapticFeedback.mediumImpact();
    final w = DoorWords.read(context, ref), messenger = ScaffoldMessenger.maybeOf(context);
    final wrong = await answerKnock(ref, widget.knock, true);
    if (wrong != null) {
      messenger?.showSnackBar(SnackBar(content: Text(wrong.contains('full') ? w('doorFull') : w('notNow'))));
      if (mounted) setState(() => _busy = false);
      return;
    }
    widget.onShut();
    widget.onCameIn?.call(widget.knock.who);
  }

  /// They can't knock here again, unless this is taken back. Without the
  /// server's step it is only a no.
  Future<void> _unknown() async {
    if (_busy) return;
    setState(() => _busy = true);
    final w = DoorWords.read(context, ref), messenger = ScaffoldMessenger.maybeOf(context), k = widget.knock;
    final doors = ref.read(doorsBackendProvider), undo = w.l10n.get('undo');
    try {
      await doors.keepOut(k.circle.id, k.who.userId);
      messenger?.showSnackBar(SnackBar(
        content: Text(w.about('knockWhoDone', k.who.avatar, {'name': k.who.name})),
        duration: const Duration(seconds: 7),
        persist: false,
        action: SnackBarAction(label: undo, onPressed: () => doors.letBack(k.circle.id, k.who.userId)),
      ));
    } on NotThereYet {
      await answerKnock(ref, k, false);
    } catch (_) {
      messenger?.showSnackBar(SnackBar(content: Text(w('notNow'))));
      if (mounted) setState(() => _busy = false);
      return;
    }
    if (mounted) lookAtTheDoors(ref);
    widget.onShut();
  }

  @override
  Widget build(BuildContext context) {
    final w = DoorWords.of(context, ref), k = widget.knock, a = k.who.avatar;
    return Slip(
      head: k.circle.kind == 'family' ? w('knockAt', {'name': k.who.name}) : w('knockAtOf', {'name': k.who.name, 'circle': k.circle.name}),
      says: k.mine ? w.about('knockMine', a) : (k.by == null ? w.about('knockPlain', a) : w.about('knockTheirs', a, {'by': k.by!})),
      doing: [
        slipWord(w.about('knockOpen', a), _open, main: true),
        slipWord(w('knockLater'), widget.onShut),
        slipWord(w.about('knockWho', a), _unknown, color: slipRed),
      ],
    );
  }
}

/// What happened, to whoever reads the reports. About a person, or about the
/// paper someone stands in front of.
class ReportSlip extends ConsumerStatefulWidget {
  final String? name;
  final Future<void> Function(String why, String note) send;
  final Widget? after; // one more thing that can be done, once it has arrived
  const ReportSlip({super.key, this.name, required this.send, this.after});

  @override
  ConsumerState<ReportSlip> createState() => _ReportSlipState();
}

class _ReportSlipState extends ConsumerState<ReportSlip> {
  final _note = TextEditingController();
  String? _why;
  bool _busy = false, _sent = false, _wrong = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _go() async {
    if (_why == null || _busy) return;
    setState(() => _busy = true);
    try {
      await widget.send(_why!, _note.text.trim());
      if (mounted) setState(() => _sent = true);
    } catch (_) {
      if (mounted) setState(() => _wrong = true);
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final w = DoorWords.of(context, ref);
    void shut() => Navigator.maybePop(context);
    if (_sent) return Slip(head: w('reportDone'), says: w('reportDoneLine'), onClose: shut, doing: [if (widget.after != null) widget.after!, slipWord(w('doorOk'), shut)]);
    return Slip(
      head: widget.name ?? w('reportHeadPaper'),
      says: widget.name == null ? null : w('reportHead'),
      onClose: shut,
      middle: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const SizedBox(height: 6),
        Wrap(spacing: 2, runSpacing: 2, children: [for (final r in const ['words', 'harm', 'money', 'child', 'other']) SlipPick(w('report_$r'), on: _why == r, onTap: () => setState(() => _why = r))]),
        if (_why != null) SlipField(_note, label: w('reportNote'), max: 300),
        if (_wrong) Padding(padding: const EdgeInsets.only(top: 8), child: Text(w('notNow'), style: context.text.bodyMedium?.copyWith(color: slipRed))),
      ]),
      doing: [if (_why != null) slipWord(w('reportSend'), _go, main: true, color: slipRed)],
    );
  }
}

/// A knock, told at the top of whatever page is open. It goes by itself.
class KnockNote extends ConsumerWidget {
  final Knock knock;
  final VoidCallback onSee, onShut;
  const KnockNote({super.key, required this.knock, required this.onSee, required this.onShut});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final w = DoorWords.of(context, ref), name = knock.who.name;
    return Semantics(
      liveRegion: true,
      child: Slip(
        head: knock.circle.kind == 'family' ? w('knockAt', {'name': name}) : w('knockAtOf', {'name': name, 'circle': knock.circle.name}),
        doing: [slipWord(w('knockSee'), onSee, main: true), slipWord(w('knockLater'), onShut)],
      ),
    );
  }
}

/// Those who can't knock at a circle's door, each with the way back.
class KeptOutSlip extends ConsumerStatefulWidget {
  final String circle;
  const KeptOutSlip(this.circle, {super.key});
  @override
  ConsumerState<KeptOutSlip> createState() => _KeptOutSlipState();
}

class _KeptOutSlipState extends ConsumerState<KeptOutSlip> {
  late Future<List<Hidden>> _all = ref.read(doorsBackendProvider).keptOut(widget.circle);

  @override
  Widget build(BuildContext context) {
    final w = DoorWords.of(context, ref);
    return FutureBuilder(
      future: _all,
      builder: (context, snap) => Slip(
        head: w('keptOutTitle'),
        onClose: () => Navigator.maybePop(context),
        middle: Column(children: [
          for (final h in snap.data ?? const <Hidden>[])
            SlipLine(Icons.person_off_outlined, h.name,
                end: slipWord(w('letBack'), () async {
                  await ref.read(doorsBackendProvider).letBack(widget.circle, h.id).catchError((Object _) {});
                  if (!mounted) return;
                  ref.invalidate(keptOutProvider(widget.circle));
                  setState(() => _all = ref.read(doorsBackendProvider).keptOut(widget.circle));
                }, small: true)),
        ]),
      ),
    );
  }
}

/// Who can't knock at this circle's door. Empty where the server can't say.
final keptOutProvider = FutureProvider.autoDispose.family<List<Hidden>, String>((ref, circle) => ref.watch(doorsBackendProvider).keptOut(circle).catchError((Object _) => <Hidden>[]));

/// The word to close what is open, for a slip that stands alone.
Widget shutWord(BuildContext context) => slipWord(AppLocalizations.of(context).get('doorOk'), () => Navigator.maybePop(context));
