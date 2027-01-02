import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;
import 'package:url_launcher/url_launcher.dart';

import '../l10n/app_localizations.dart';
import '../providers/companion_provider.dart';
import '../services/assistant_hub.dart';
import '../services/assistant_invites.dart';
import '../services/assistant_links.dart';
import '../theme/app_palette.dart';
import '../widgets/companion/coach_moment.dart';
import '../widgets/illustrations/base.dart';
import '../widgets/illustrations/coach_scenes.dart';
import '../widgets/illustrations/guest_icons.dart';
import '../widgets/illustrations/habit_icons.dart' show glassPainter;
import '../widgets/illustrations/light_icons.dart' show lanternPainter;
import '../widgets/illustrations/scenes.dart' show walletPainter;
import '../widgets/journal/cover.dart';
import '../widgets/journal/decor.dart';
import '../widgets/journal/doodle_icons.dart';
import '../widgets/journal/paper.dart';
import '../widgets/journal/sketch.dart';
import '../widgets/room/notebook.dart' show InkWord;
import '../widgets/sky/page_air.dart';
import '../widgets/ui/motion.dart';
import '../widgets/ui/paper_button.dart';

enum _Who { claude, muse, instinct, other }

/// Where the page is: who is in, choosing one, its message, waiting for it,
/// it's at the door, or a key for its own safe box.
enum _At { list, choose, letter, waiting, knock, key }

const _ruqaa = 'Aref Ruqaa', _hand = 'Kalam';
const _green = Color(0xFF2E6E50), _gold = Color(0xFFE9A93C);

final _pictures = <AssistantPart, IlloPainterFn>{
  AssistantPart.worship: lanternPainter(const Color(0xFFF2B84B)),
  AssistantPart.tasks: listPainter,
  AssistantPart.body: glassPainter,
  AssistantPart.money: walletPainter,
};

/// Letting AI assistants in: one message for any of them, who is in now, what
/// each may see, and closing one with a tap.
class AssistantsScreen extends ConsumerStatefulWidget {
  const AssistantsScreen({super.key});

  static Future<void> open(BuildContext context) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const AssistantsScreen()));

  @override
  ConsumerState<AssistantsScreen> createState() => _AssistantsScreenState();
}

class _AssistantsScreenState extends ConsumerState<AssistantsScreen> with WidgetsBindingObserver {
  /// Null until what's there is known: someone at the door comes first, then
  /// who is in, then choosing the first one.
  _At? _at;
  _Who _who = _Who.claude;
  final _otherName = TextEditingController();

  /// Nothing is open until the person opens it.
  final _parts = <AssistantPart>{};
  bool _send = false;
  bool _busy = false;

  AssistantInvite? _invite;
  String? _code; // of [_invite], known only since it was made here
  String? _key;
  bool? _arabic; // the message's language, the app's own until changed
  final _closed = <AssistantGrant>[]; // closed on this page, to bring back
  final _order = <String>[]; // so one that is closed stays where it was
  Timer? _look;

  AssistantInvites get _invites => ref.read(assistantInvitesProvider);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _begin();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _look?.cancel();
    _otherName.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Back from the assistant's app: it may have knocked meanwhile.
    if (state == AppLifecycleState.resumed) {
      _watch();
      _peek();
    } else {
      _look?.cancel();
    }
  }

  Future<void> _begin() async {
    final hub = ref.read(assistantHubProvider), links = ref.read(assistantLinksProvider);
    Future<T> or<T>(Future<T> f, T none) => f.catchError((Object _) => none);
    final (invite, grants, old) = await (
      or(_invites.latest(), null),
      or(hub.grants(), const <AssistantGrant>[]),
      or(links.all(), const <AssistantLink>[]),
    ).wait;
    if (!mounted) return;
    final coming = invite != null && !invite.lateAt(DateTime.now());
    setState(() {
      _invite = coming ? invite : null;
      _at = coming ? (invite.knocked ? _At.knock : _At.waiting) : (grants.isEmpty && old.isEmpty ? _At.choose : _At.list);
    });
    _watch();
  }

  /// Looks every few seconds while a message is out and the page is open.
  void _watch() {
    _look?.cancel();
    if (_at == _At.letter || _at == _At.waiting) _look = Timer.periodic(const Duration(seconds: 4), (_) => _peek());
  }

  Future<void> _peek() async {
    final was = _invite;
    if (was == null || (_at != _At.letter && _at != _At.waiting)) return;
    final now = await _invites.latest().catchError((Object _) => null);
    if (!mounted || now?.id != _invite?.id || now == null || (_at != _At.letter && _at != _At.waiting)) return;
    if (now.knocked) {
      HapticFeedback.mediumImpact();
      _go(_At.knock, invite: now);
    } else if (was.lateAt(DateTime.now())) {
      setState(() {}); // the code ran out while looking at it
    }
  }

  void _go(_At at, {AssistantInvite? invite}) {
    setState(() {
      _at = at;
      if (invite != null) _invite = invite;
    });
    _watch();
  }

  void _say(String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  /// Runs [act], and says so in plain words if it fails.
  Future<void> _try(Future<void> Function() act) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await act();
    } catch (e) {
      // Not the error itself: it could carry a code or a key.
      debugPrint('Assistants: ${e.runtimeType}');
      if (mounted) {
        _say(AppLocalizations.of(context).get(e is PostgrestException && e.message == 'too many assistants' ? 'guestTooMany' : 'aiLinkFailed', her: ref.read(speaksToHerProvider)));
      }
    }
    if (mounted) setState(() => _busy = false);
  }

  String _name(AppLocalizations l10n) => switch (_who) {
        _Who.claude => 'Claude',
        _Who.muse => 'Muse',
        _Who.instinct => 'Instinct',
        _Who.other => _otherName.text.trim().isEmpty ? l10n.get('guestSomeone') : _otherName.text.trim(),
      };

  Future<void> _write({AssistantInvite? like}) async {
    final l10n = AppLocalizations.of(context);
    if (like == null && _parts.isEmpty) return _say(l10n.get('aiLinkPickFirst', her: ref.read(speaksToHerProvider)));
    await _try(() async {
      if (_invite case final old? when !old.knocked) await _invites.drop(old.id);
      final (it, code) = await _invites.make(like?.name ?? _name(l10n), like?.parts ?? _parts, canSend: like?.canSend ?? _send);
      if (!mounted) return;
      _code = code;
      _go(_At.letter, invite: it);
    });
  }

  String _message(AppLocalizations l10n) => assistantMessage(_code!, arabic: _arabic ?? l10n.isRtl).join('\n');

  Future<void> _share(AppLocalizations l10n) async {
    final sent = await SharePlus.instance.share(ShareParams(text: _message(l10n))).catchError((Object _) => ShareResult.unavailable);
    if (mounted && _at == _At.letter && sent.status != ShareResultStatus.dismissed) _go(_At.waiting);
  }

  Future<void> _copy(String text, AppLocalizations l10n) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) _say(l10n.get('aiLinkCopied'));
  }

  Future<void> _letIn() => _try(() async {
        await _invites.open(_invite!);
        if (!mounted) return;
        HapticFeedback.lightImpact();
        _finished();
      });

  void _finished() {
    ref.invalidate(assistantGrantsProvider);
    ref.invalidate(latestInviteProvider);
    _invite = null;
    _code = _key = null;
    _parts.clear();
    _send = false;
    _go(_At.list);
  }

  /// Drops the invite and goes back to choosing, with what was chosen kept.
  Future<void> _dropInvite() => _try(() async {
        await _invites.drop(_invite!.id);
        if (!mounted) return;
        ref.invalidate(latestInviteProvider);
        _invite = null;
        _code = null;
        _go(_At.choose);
      });

  Future<void> _close(AssistantGrant g) => _try(() async {
        await ref.read(assistantHubProvider).remove(g.clientId);
        ref.invalidate(assistantGrantsProvider);
        if (mounted) setState(() => _closed.add(g));
      });

  Future<void> _bringBack(AssistantGrant g) => _try(() async {
        await ref.read(assistantHubProvider).bringBack(g);
        ref.invalidate(assistantGrantsProvider);
        if (mounted) setState(() => _closed.remove(g));
      });

  Future<void> _change(AssistantGrant g) => _try(() async {
        await ref.read(assistantHubProvider).change(g);
        HapticFeedback.selectionClick();
        ref.invalidate(assistantGrantsProvider);
        await ref.read(assistantGrantsProvider.future);
      });

  Future<void> _closeLink(AssistantLink link) async {
    final l10n = AppLocalizations.of(context), her = ref.read(speaksToHerProvider);
    final sure = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(l10n.fmt('aiLinkCloseAsk', {'who': link.label}, her: her)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(l10n.get('cancel'))),
          TextButton(onPressed: () => Navigator.pop(c, true), child: Text(l10n.get('aiLinkClose', her: her))),
        ],
      ),
    );
    if (sure != true) return;
    await _try(() async {
      await ref.read(assistantLinksProvider).close(link.id);
      ref.invalidate(openAssistantLinksProvider);
    });
  }

  /// One step back inside the page, or out of it.
  void _back() {
    switch (_at) {
      case _At.letter:
        _dropInvite();
      case _At.key when _key == null:
        _go(_At.waiting);
      case _At.key:
        _finished();
      case _At.choose when _someoneIsIn:
        _go(_At.list);
      default:
        Navigator.of(context).pop();
    }
  }

  bool get _someoneIsIn =>
      (ref.read(assistantGrantsProvider).valueOrNull ?? const []).isNotEmpty || (ref.read(openAssistantLinksProvider).valueOrNull ?? const []).isNotEmpty;

  bool get _leaves => !(_at == _At.letter || _at == _At.key || (_at == _At.choose && _someoneIsIn));

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context), p = context.palette, her = ref.watch(speaksToHerProvider);
    // kept warm, so going back to the list shows it at once
    ref.watch(assistantGrantsProvider);
    ref.watch(openAssistantLinksProvider);
    return PopScope(
      canPop: _leaves,
      onPopInvokedWithResult: (did, _) => did ? null : _back(),
      child: Scaffold(
        backgroundColor: p.paper,
        body: Airy(
          child: PaperBackground(
            child: SafeArea(
              child: ListView(
                key: ValueKey(_at),
                padding: const EdgeInsetsDirectional.fromSTEB(50, 10, 26, 30),
                children: [
                  Align(alignment: AlignmentDirectional.centerStart, child: TextButton(onPressed: _back, child: Text(l10n.get('back')))),
                  ...switch (_at) {
                    null => const [],
                    _At.list => _list(l10n, her),
                    _At.choose => _choose(l10n, her),
                    _At.letter => _letter(l10n, her),
                    _At.waiting => _waiting(l10n, her),
                    _At.knock => _knock(l10n, her),
                    _At.key => _keyPage(l10n, her),
                  },
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- pieces

  TextStyle? get _quiet => context.text.bodyMedium?.copyWith(color: context.palette.muted, height: 1.5);

  Widget _title(String s) => Semantics(
        header: true,
        child: Text(s, textAlign: TextAlign.center, style: TextStyle(fontFamily: _ruqaa, fontSize: 30, color: context.palette.ink, height: 1.35, fontWeight: FontWeight.w700)),
      );

  Widget _ask(String s) => Text(s, style: TextStyle(fontFamily: _ruqaa, fontSize: 23, color: context.isDark ? const Color(0xFF7FC4A2) : _green, height: 1.4));

  Widget _word(String s, VoidCallback onTap, {bool on = false}) => InkWord(s, on: on, patch: on ? null : context.palette.ruled, color: context.palette.ink, onTap: onTap);

  /// A drawn thing, in colour while it's open and in pencil while it's shut.
  Widget _thing(IlloPainterFn painter, double size, {bool open = true, bool lit = false}) {
    final w = Illustration(painter: painter, color: context.palette.pen, size: size, done: lit && open);
    if (open) return w;
    return Opacity(
      opacity: 0.42,
      child: ColorFiltered(
        colorFilter: const ColorFilter.matrix([0.33, 0.5, 0.17, 0, 20, 0.33, 0.5, 0.17, 0, 16, 0.33, 0.5, 0.17, 0, 8, 0, 0, 0, 1, 0]),
        child: w,
      ),
    );
  }

  Widget _toggle({required String label, required bool on, required VoidCallback onTap, required Widget child}) => Semantics(
        button: true,
        toggled: on,
        label: label,
        excludeSemantics: true,
        child: TapScale(onTap: onTap, child: child),
      );

  // --------------------------------------------------------------- choosing

  List<Widget> _choose(AppLocalizations l10n, bool her) {
    final p = context.palette, claude = _who == _Who.claude;
    return [
      const Center(child: CoachPicture(CoachScene.door, size: 158)),
      const SizedBox(height: 4),
      _title(l10n.get('guestTitle', her: her)),
      const SizedBox(height: 16),
      _ask(l10n.get('guestWho')),
      const SizedBox(height: 4),
      Wrap(spacing: 8, runSpacing: 6, children: [
        for (final w in _Who.values)
          _word(switch (w) { _Who.claude => 'Claude', _Who.muse => 'Muse', _Who.instinct => 'Instinct', _Who.other => l10n.get('guestOther') }, () => setState(() => _who = w), on: _who == w),
      ]),
      if (_who == _Who.other)
        TextField(
          controller: _otherName,
          maxLength: 30,
          textInputAction: TextInputAction.done,
          style: context.text.titleMedium,
          decoration: InputDecoration(hintText: l10n.get('guestOtherName'), counterText: ''),
        ),
      const SizedBox(height: 20),
      if (claude) ...[
        for (var i = 1; i <= 3; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Row(children: [
              CustomPaint(
                painter: _Loop(_gold, i),
                child: SizedBox(width: 38, height: 38, child: Center(child: Text(l10n.isRtl ? '٠١٢٣'[i] : '$i', textScaler: TextScaler.noScaling, style: TextStyle(fontFamily: _ruqaa, fontSize: 21, height: 1.1, color: p.ink)))),
              ),
              const SizedBox(width: 14),
              Expanded(child: Text(l10n.get('guestClaude$i', her: her), style: context.text.titleMedium?.copyWith(color: p.ink, height: 1.4))),
            ]),
          ),
        const SizedBox(height: 18),
        InkButton(
          label: l10n.get('guestOpenClaude', her: her),
          onPressed: () async {
            final went = await launchUrl(claudeInstallLink, mode: LaunchMode.externalApplication).catchError((Object _) => false);
            if (!went && mounted) _say(l10n.get('aiLinkFailed', her: her));
          },
        ),
        const SizedBox(height: 12),
        Text(l10n.get('guestClaudeReady'), textAlign: TextAlign.center, style: _quiet),
      ] else ...[
        _ask(l10n.get('guestSees')),
        const SizedBox(height: 10),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (final part in AssistantPart.values)
            Expanded(
              child: _toggle(
                label: '${l10n.get('guest_${part.name}')}. ${l10n.get('aiLink_${part.name}Sub')}',
                on: _parts.contains(part),
                onTap: () => setState(() => _parts.contains(part) ? _parts.remove(part) : _parts.add(part)),
                child: Column(children: [
                  Stack(clipBehavior: Clip.none, children: [
                    _thing(_pictures[part]!, 60, open: _parts.contains(part), lit: part == AssistantPart.worship),
                    PositionedDirectional(
                      end: -8,
                      top: -6,
                      child: SketchCheckbox(checked: _parts.contains(part), color: context.isDark ? const Color(0xFF7FC4A2) : _green, boxColor: const Color(0x00000000), seed: part.index + 4),
                    ),
                  ]),
                  const SizedBox(height: 4),
                  Text(l10n.get('guest_${part.name}'), textAlign: TextAlign.center, style: context.text.titleSmall?.copyWith(color: _parts.contains(part) ? p.ink : p.muted, height: 1.2)),
                ]),
              ),
            ),
        ]),
        const SizedBox(height: 24),
        MergeSemantics(
          child: Row(children: [
            _thing(letterPainter, 46, open: _send),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(l10n.get('guestSend'), style: context.text.titleMedium?.copyWith(color: p.ink, height: 1.3)),
                Text(l10n.get('guestSendSub'), style: _quiet),
              ]),
            ),
            Switch(value: _send, onChanged: (v) => setState(() => _send = v)),
          ]),
        ),
        const SizedBox(height: 22),
        InkButton(label: l10n.get('guestWrite', her: her), loading: _busy, onPressed: _write),
        const SizedBox(height: 14),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          _thing(lockPainter, 22),
          const SizedBox(width: 8),
          Flexible(child: Text(l10n.get('guestShut'), style: _quiet)),
        ]),
        const SizedBox(height: 2),
        Text(l10n.get('guestCompany'), textAlign: TextAlign.center, style: _quiet),
      ],
    ];
  }

  // ------------------------------------------------------------ the message

  List<Widget> _letter(AppLocalizations l10n, bool her) {
    final it = _invite!, arabic = _arabic ?? l10n.isRtl;
    if (it.lateAt(DateTime.now())) return _late(l10n, her);
    final m = assistantMessage(_code!, arabic: arabic);
    final words = TextStyle(fontSize: arabic ? 16.5 : 15.5, height: 1.65, color: const Color(0xFF2E2614), fontFamily: arabic ? null : _hand);
    Widget ltr(String s, TextStyle style) => Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Text(s, textDirection: TextDirection.ltr, textAlign: TextAlign.left, style: style.copyWith(fontFamily: _hand)));
    return [
      Center(child: _thing(letterPainter, 84)),
      const SizedBox(height: 2),
      _title(l10n.fmt('guestLetter', {'who': it.name})),
      const SizedBox(height: 18),
      Stack(clipBehavior: Clip.none, children: [
        StickyNote(
          color: const Color(0xFFFFF1CF),
          angle: -0.008,
          edge: NoteEdge.torn,
          padding: const EdgeInsets.fromLTRB(18, 24, 18, 20),
          child: Directionality(
            textDirection: arabic ? TextDirection.rtl : TextDirection.ltr,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(m[0], style: words),
              ltr(m[1], const TextStyle(fontSize: 13.5, height: 1.5, color: Color(0xFF5B4A2A))),
              Text(m[2], style: words),
              ltr(m[3], const TextStyle(fontSize: 14, height: 1.5, color: Color(0xFF8A3B32), fontWeight: FontWeight.w700)),
              Text(m[4], style: words),
            ]),
          ),
        ),
        const Positioned(top: -9, left: 0, right: 0, child: Center(child: WashiTape(color: Color(0xFF8FBFB0), width: 84))),
      ]),
      const SizedBox(height: 14),
      Row(children: [
        Expanded(child: Text(l10n.fmt('guestCode', {'t': TimeOfDay.fromDateTime(it.codeUntil).format(context)}), style: _quiet)),
        InkWord(arabic ? 'English' : 'بالعربي', small: true, patch: context.palette.ruled, color: context.palette.muted, onTap: () => setState(() => _arabic = !arabic)),
      ]),
      const SizedBox(height: 16),
      InkButton(label: l10n.get('guestShare', her: her), onPressed: () => _share(l10n)),
      const SizedBox(height: 8),
      Center(
        child: _word(l10n.get('guestCopy', her: her), () async {
          await _copy(_message(l10n), l10n);
          if (mounted && _at == _At.letter) _go(_At.waiting);
        }),
      ),
    ];
  }

  // --------------------------------------------------------------- the door

  List<Widget> _waiting(AppLocalizations l10n, bool her) {
    final it = _invite!;
    if (it.lateAt(DateTime.now())) return _late(l10n, her);
    return [
      const SizedBox(height: 56),
      Center(child: _thing(shutDoorPainter, 236)),
      const SizedBox(height: 26),
      _title(l10n.fmt('guestWaiting', {'who': it.name})),
      const SizedBox(height: 8),
      Text(l10n.get('guestWaitingSub', her: her), textAlign: TextAlign.center, style: context.text.bodyLarge?.copyWith(color: context.palette.muted, height: 1.7)),
      const SizedBox(height: 44),
      Center(child: _word(l10n.get('guestAgain', her: her), () => _code == null ? _write(like: it) : _go(_At.letter))),
      const SizedBox(height: 6),
      Center(child: _word(l10n.get('guestAsksKey'), () => _go(_At.key))),
    ];
  }

  List<Widget> _late(AppLocalizations l10n, bool her) => [
        const SizedBox(height: 56),
        Center(child: _thing(shutDoorPainter, 236)),
        const SizedBox(height: 26),
        _title(l10n.get('guestLate')),
        const SizedBox(height: 8),
        Text(l10n.get('guestLateSub', her: her), textAlign: TextAlign.center, style: context.text.bodyLarge?.copyWith(color: context.palette.muted, height: 1.7)),
        const SizedBox(height: 36),
        InkButton(label: l10n.get('guestNew'), loading: _busy, onPressed: () => _write(like: _invite)),
      ];

  List<Widget> _knock(AppLocalizations l10n, bool her) {
    final it = _invite!;
    return [
      const SizedBox(height: 30),
      const Center(child: CoachPicture(CoachScene.door, size: 224)),
      const SizedBox(height: 18),
      _title(l10n.fmt('guestKnock', {'who': it.name})),
      const SizedBox(height: 18),
      Text(l10n.get('guestNumber', her: her), textAlign: TextAlign.center, style: context.text.titleMedium?.copyWith(color: context.palette.ink)),
      const SizedBox(height: 10),
      Center(
        child: CustomPaint(
          painter: const _Loop(_gold, 5, 3.4),
          child: SizedBox(
            width: 108,
            height: 92,
            child: Align(
              alignment: const Alignment(0, 0.5),
              child: Text('${it.number ?? ''}', textScaler: TextScaler.noScaling, style: TextStyle(fontFamily: _hand, fontSize: 46, height: 1.25, fontWeight: FontWeight.w700, color: context.palette.ink)),
            ),
          ),
        ),
      ),
      const SizedBox(height: 30),
      InkButton(label: l10n.get('guestOpen', her: her), loading: _busy, onPressed: _letIn),
      const SizedBox(height: 8),
      Center(child: _word(l10n.get('guestNotThem'), _dropInvite)),
    ];
  }

  /// For an assistant with a place of its own for an address or a key.
  List<Widget> _keyPage(AppLocalizations l10n, bool her) {
    final p = context.palette, it = _invite!;
    Widget slip(String label, String value, int seed) => Semantics(
          button: true,
          child: TapScale(
            onTap: () => _copy(value, l10n),
            child: SketchBorder(
              color: p.pen,
              seed: seed,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(label, style: context.text.labelMedium?.copyWith(color: p.muted)),
                    Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, textDirection: TextDirection.ltr, style: context.text.bodyMedium?.copyWith(color: p.ink)),
                  ]),
                ),
                const SizedBox(width: 8),
                Doodle(Icons.copy_rounded, size: 22, color: p.pen),
              ]),
            ),
          ),
        );
    return [
      const SizedBox(height: 20),
      const Center(child: CoachPicture(CoachScene.door, size: 190)),
      const SizedBox(height: 14),
      _title(l10n.fmt('guestKeyTitle', {'who': it.name})),
      const SizedBox(height: 22),
      slip(l10n.get('guestAddress'), assistantAddress, 32),
      const SizedBox(height: 8),
      Text(l10n.get('guestAddressOnly', her: her), style: _quiet),
      const SizedBox(height: 24),
      if (_key case final key?) ...[
        slip(l10n.get('guestKey'), key, 33),
        const SizedBox(height: 8),
        Text(l10n.get('guestKeyOnce', her: her), style: _quiet),
        const SizedBox(height: 26),
        InkButton(label: l10n.get('guestKeyDone'), onPressed: _finished),
      ] else ...[
        InkButton(
          label: l10n.get('guestKeyMake', her: her),
          loading: _busy,
          onPressed: () => _try(() async {
            final key = await _invites.keyFor(it.id);
            if (mounted) setState(() => _key = key);
          }),
        ),
        const SizedBox(height: 10),
        Text(l10n.get('guestKeyWhere', her: her), textAlign: TextAlign.center, style: _quiet),
      ],
    ];
  }

  // -------------------------------------------------------------- who is in

  List<Widget> _list(AppLocalizations l10n, bool her) {
    final grants = ref.watch(assistantGrantsProvider).valueOrNull ?? const <AssistantGrant>[];
    final links = ref.watch(openAssistantLinksProvider).valueOrNull ?? const <AssistantLink>[];
    final reads = ref.watch(assistantReadsProvider).valueOrNull ?? const <AssistantRead>[];
    final gone = {for (final g in _closed) if (!grants.any((x) => x.clientId == g.clientId)) g};
    final all = [...grants, ...gone];
    for (final g in all) {
      if (!_order.contains(g.clientId)) _order.add(g.clientId);
    }
    all.sort((a, b) => _order.indexOf(a.clientId).compareTo(_order.indexOf(b.clientId)));
    return [
      Center(child: CoachPicture(gone.isEmpty ? CoachScene.rest : CoachScene.hello, size: 170)),
      const SizedBox(height: 6),
      _title(l10n.get('guestIn')),
      const SizedBox(height: 20),
      for (final g in all)
        if (gone.contains(g))
          _guest(g.name, l10n.get('guestGone'), faded: true, button: PaperButton(label: l10n.get('guestBack', her: her), color: context.isDark ? const Color(0xFF7FC4A2) : _green, onTap: () => _bringBack(g)))
        else
          _guest(
          g.name,
          _lastSeen(g, reads, l10n),
          button: PaperButton(label: l10n.get('aiLinkClose', her: her), color: _closeInk, onTap: () => _close(g)),
          below: Row(children: [
            for (final part in AssistantPart.values)
              _toggle(
                label: l10n.get('guest_${part.name}'),
                on: g.parts.contains(part),
                onTap: () => _change(g.having(parts: g.parts.contains(part) ? ({...g.parts}..remove(part)) : {...g.parts, part})),
                child: SizedBox(width: 48, height: 48, child: Center(child: _thing(_pictures[part]!, 36, open: g.parts.contains(part), lit: part == AssistantPart.worship))),
              ),
            const Spacer(),
            _toggle(
              label: l10n.get('guestSend'),
              on: g.canSend,
              onTap: () => _change(g.having(canSend: !g.canSend)),
              child: SizedBox(width: 48, height: 48, child: Center(child: _thing(letterPainter, 36, open: g.canSend))),
            ),
          ]),
        ),
      for (final link in links)
        _guest(
          link.label,
          l10n.fmt('aiLinkUntil', {'day': MaterialLocalizations.of(context).formatMediumDate(link.expiresAt)}),
          button: PaperButton(label: l10n.get('aiLinkClose', her: her), color: _closeInk, onTap: () => _closeLink(link)),
          below: Row(children: [
            for (final part in AssistantPart.values)
              Semantics(
                label: link.parts.contains(part) ? l10n.get('guest_${part.name}') : null,
                child: SizedBox(width: 48, height: 48, child: Center(child: _thing(_pictures[part]!, 36, open: link.parts.contains(part), lit: part == AssistantPart.worship))),
              ),
          ]),
        ),
      const SizedBox(height: 4),
      Center(child: _word(l10n.get('guestAnother', her: her), () => _go(_At.choose), on: true)),
      if (grants.isNotEmpty) ...[
        const SizedBox(height: 14),
        Text(l10n.get('guestTapOne', her: her), textAlign: TextAlign.center, style: _quiet),
      ],
    ];
  }

  Color get _closeInk => context.isDark ? const Color(0xFFF0A79B) : const Color(0xFFB0443C);

  Widget _guest(String name, String line, {required Widget button, Widget? below, bool faded = false}) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: SketchBorder(
        color: p.border,
        seed: name.length + 50,
        fill: p.card.withValues(alpha: 0.7),
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            const SizedBox(width: 4),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: _hand, fontFamilyFallback: const [_ruqaa], fontSize: 24, height: 1.3, fontWeight: FontWeight.w700, color: faded ? p.muted : p.ink)),
                Text(line, style: _quiet),
              ]),
            ),
            button,
          ]),
          if (below != null) ...[const SizedBox(height: 6), below],
        ]),
      ),
    );
  }

  /// "Read your days today, 9:35", or that it hasn't read anything yet.
  String _lastSeen(AssistantGrant g, List<AssistantRead> reads, AppLocalizations l10n) {
    final last = [for (final r in reads) if (r.source == g.name) r].firstOrNull;
    final at = last?.at ?? g.lastUsedAt;
    if (at == null) return l10n.get('guestNotYet');
    final now = DateTime.now(), days = DateTime(now.year, now.month, now.day).difference(DateTime(at.year, at.month, at.day)).inHours;
    final when = days <= 0
        ? l10n.fmt('guestToday', {'t': TimeOfDay.fromDateTime(at).format(context)})
        : days <= 25
            ? l10n.get('guestYesterday')
            : MaterialLocalizations.of(context).formatMediumDate(at);
    return l10n.fmt('guestRead_${last?.tool ?? 'days'}', {'when': when});
  }
}

/// A quick pen loop round a number.
class _Loop extends CustomPainter {
  final Color color;
  final int seed;
  final double width;
  const _Loop(this.color, this.seed, [this.width = 2.4]);

  @override
  void paint(Canvas canvas, Size s) {
    canvas.save();
    canvas.translate(s.width / 2, s.height / 2);
    canvas.scale(s.width / s.height, 1);
    canvas.drawPath(Sketch.circle(Offset.zero, s.height / 2 - 3, seed + 2, overshoot: 0.1), Sketch.pen(color, width: width));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Loop old) => old.color != color || old.seed != seed;
}
