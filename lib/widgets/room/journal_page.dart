import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../data/docs/journal.dart';
import '../../data/docs/synced_doc.dart' show dayKey;
import '../../l10n/app_localizations.dart';
import '../../logic/ink.dart';
import '../../logic/prayer_schedule.dart' show timeProvider;
import '../../providers/app_providers.dart';
import '../../providers/companion_provider.dart';
import '../../services/paper_sounds.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import '../dashboard/hero_header.dart' show formatGregorian, formatHijri;
import '../doodles/ink_paper.dart';
import '../illustrations/base.dart';
import '../ui/crayon.dart';
import '../ui/motion.dart';
import '../ui/undo.dart';
import 'notebook.dart';
import 'page_marks.dart';

/// The day the journal is open on.
final journalDayProvider = StateProvider<DateTime>((ref) => DateUtils.dateOnly(ref.watch(currentDateProvider)));

/// What is being written in the journal now, by hand or typed; null while it's
/// only read. It is kept as it's written, so closing it loses nothing.
typedef JournalWriting = ({String day, JournalPiece piece, bool byHand});
final journalWritingProvider = StateProvider<JournalWriting?>((ref) => null);

/// How far apart the notebook's lines are.
const _rule = 36.0;

const _navy = Color(0xFF2A3350), _inks = [_navy, Color(0xFFC2485A), Color(0xFF3A79AE), Color(0xFF7A4E32)];

/// Dark ink can't be seen on dark paper, so there it's the light one.
List<InkStroke> _on(bool dark, Color light, List<InkStroke> strokes) =>
    !dark ? strokes : [for (final s in strokes) s.color == _navy ? InkStroke(s.tool, light, s.width, s.points) : s];
List<InkStroke> _off(Color light, List<InkStroke> strokes) => [for (final s in strokes) s.color == light ? InkStroke(s.tool, _navy, s.width, s.points) : s];

/// The journal, on the notebook's page: the long writing of a day, typed or in
/// the user's own hand, and the way to the days before.
class JournalPage extends ConsumerStatefulWidget {
  /// Below the page, for the phone's own bar.
  final double below;
  const JournalPage({super.key, this.below = 0});

  @override
  ConsumerState<JournalPage> createState() => _JournalPageState();
}

class _JournalPageState extends ConsumerState<JournalPage> {
  bool _all = false; // every page, rather than one day's
  final _written = GlobalKey(); // on the piece that was just written
  String? _last;

  /// Closed, what was written comes into sight.
  void _closed(JournalWriting? was, JournalWriting? now) {
    if (was == null || now != null) return;
    setState(() => _last = was.piece.id);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final at = _written.currentContext;
      if (at != null && at.mounted) Scrollable.ensureVisible(at, duration: AppMotion.medium, curve: AppMotion.emphasized);
    });
  }

  void _to(DateTime day) {
    final now = DateUtils.dateOnly(ref.read(timeProvider));
    if (day.isAfter(now)) return;
    HapticFeedback.selectionClick();
    PaperSounds.play(PaperSound.page);
    setState(() => _all = false);
    ref.read(journalDayProvider.notifier).state = day;
  }

  void _write(bool byHand, [JournalPiece? piece]) {
    HapticFeedback.lightImpact();
    PaperSounds.play(PaperSound.check);
    final now = DateTime.now(), day = ref.read(journalDayProvider), clock = ref.read(timeProvider);
    // on an earlier day's page, after what is there
    final last = ref.read(journalProvider.notifier).on(dayKey(day)).lastOrNull?.at;
    var at = DateUtils.isSameDay(day, clock) ? clock : DateTime(day.year, day.month, day.day, clock.hour, clock.minute);
    if (last != null && !at.isAfter(last)) at = last.add(const Duration(milliseconds: 1));
    ref.read(journalWritingProvider.notifier).state = (day: dayKey(day), piece: piece ?? JournalPiece(id: 'j${now.microsecondsSinceEpoch}', at: at, edited: now), byHand: byHand);
  }

  void _rub(String day, JournalPiece piece) {
    PaperSounds.play(PaperSound.crinkle);
    final journal = ref.read(journalProvider.notifier)..remove(day, piece.id);
    offerUndo(ScaffoldMessenger.of(context), AppLocalizations.of(context), AppLocalizations.of(context).get('journalRubbed'),
        () => journal.put(day, JournalPiece(id: piece.id, at: piece.at, edited: DateTime.now(), text: piece.text, ink: piece.ink)));
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<JournalWriting?>(journalWritingProvider, _closed);
    final writing = ref.watch(journalWritingProvider);
    if (writing != null) {
      final key = ValueKey(writing.piece.id);
      return writing.byHand ? _ByHand(writing, key: key, below: widget.below) : _Typed(writing, key: key, below: widget.below);
    }
    final l10n = AppLocalizations.of(context), her = ref.watch(speaksToHerProvider), pages = ref.watch(journalProvider);
    final day = ref.watch(journalDayProvider), today = DateUtils.dateOnly(ref.watch(timeProvider));
    if (_all) return _Pages(pages, below: widget.below, onDay: _to, onBack: () => setState(() => _all = false));
    final key = dayKey(day), pieces = pages[key]?.pieces ?? const <JournalPiece>[], rtl = Directionality.of(context) == TextDirection.rtl;
    void turn(int days) => _to(DateTime(day.year, day.month, day.day + days));
    return GestureDetector(
      onHorizontalDragEnd: (d) {
        final v = (d.primaryVelocity ?? 0) * (rtl ? 1 : -1);
        if (v.abs() > 220) turn(v > 0 ? 1 : -1);
      },
      behavior: HitTestBehavior.opaque,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _Top(day: day, last: !day.isBefore(today), onTurn: turn, onAll: pages.values.any((p) => p.pieces.isNotEmpty) ? () => setState(() => _all = true) : null),
        Expanded(
          // all of it is built, so any piece can be brought into sight
          child: SingleChildScrollView(key: ValueKey(key), padding: const EdgeInsets.only(bottom: 12), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (pieces.isEmpty) Handwritten(l10n.get(day == today ? 'journalEmpty' : 'journalEmptyPast', her: her), key: ValueKey('empty$key'), color: context.coachInk, size: 23, writes: day == today),
            for (final p in pieces) KeyedSubtree(key: p.id == _last ? _written : ValueKey(p.id), child: _Piece(p, onOpen: () => _write(p.ink.isNotEmpty, p), onRub: () => _rub(key, p))),
            const SizedBox(height: 14),
            const _Kept(),
          ])),
        ),
        Padding(
          padding: EdgeInsets.only(bottom: widget.below + 4),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Row(children: [
              _Way(mark: _PenMark(_navyOn(context), size: const Size(30, 40)), label: l10n.get('journalByHand'), patch: const Color(0xFFE9A93C), onTap: () => _write(true)),
              const SizedBox(width: 14),
              _Way(mark: const _KeysMark(), label: l10n.get('journalTyped'), patch: const Color(0xFF6BAA8A), onTap: () => _write(false)),
            ]),
          ),
        ),
      ]),
    );
  }
}

Color _navyOn(BuildContext context) => context.isDark ? context.myInk : _navy;

/// One of the two ways to write.
class _Way extends StatelessWidget {
  final Widget mark;
  final String label;
  final Color patch;
  final VoidCallback onTap;
  const _Way({required this.mark, required this.label, required this.patch, required this.onTap});

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        ExcludeSemantics(child: GestureDetector(onTap: onTap, child: mark)),
        InkWord(label, on: true, patch: patch, onTap: onTap),
      ]);
}

/// The page's day, the ones beside it, and the way to all of them.
class _Top extends ConsumerWidget {
  final DateTime day;
  final bool last;
  final ValueChanged<int> onTurn;
  final VoidCallback? onAll;
  const _Top({required this.day, required this.last, required this.onTurn, required this.onAll});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context), lang = ref.watch(localeProvider).languageCode;
    return Row(children: [
      _Touch(label: l10n.get('journalBefore'), onTap: () => onTurn(-1), child: _Arrow(forward: false, color: context.myInk)),
      Expanded(
        child: Column(children: [
          FittedBox(fit: BoxFit.scaleDown, child: Text(formatGregorian(day, lang), style: context.text.titleLarge?.copyWith(color: context.myInk, height: 1.25))),
          FittedBox(fit: BoxFit.scaleDown, child: Text(formatHijri(day, lang), style: context.text.labelMedium?.copyWith(color: context.pencil, height: 1.3))),
        ]),
      ),
      Opacity(opacity: last ? 0.25 : 1, child: _Touch(label: l10n.get('journalAfter'), onTap: last ? null : () => onTurn(1), child: _Arrow(forward: true, color: context.myInk))),
      if (onAll case final all?) InkWord(l10n.get('journalAll'), small: true, patch: const Color(0xFF9A8FCB), onTap: all),
    ]);
  }
}

class _Touch extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final Widget child;
  final bool? on;
  const _Touch({required this.label, required this.onTap, required this.child, this.on});

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        enabled: onTap != null,
        selected: on,
        label: label,
        excludeSemantics: true,
        child: TapScale(onTap: onTap, child: SizedBox(width: 46, height: 46, child: Center(child: child))),
      );
}

/// Something written, as it was written. A tap goes on with it.
class _Piece extends ConsumerStatefulWidget {
  final JournalPiece piece;
  final VoidCallback onOpen, onRub;
  const _Piece(this.piece, {required this.onOpen, required this.onRub});

  @override
  ConsumerState<_Piece> createState() => _PieceState();
}

class _PieceState extends ConsumerState<_Piece> {
  late List<InkStroke> _ink = Strokes.read(widget.piece.ink);

  @override
  void didUpdateWidget(_Piece old) {
    super.didUpdateWidget(old);
    if (old.piece.ink != widget.piece.ink) _ink = Strokes.read(widget.piece.ink);
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.piece, l10n = AppLocalizations.of(context), lang = ref.watch(localeProvider).languageCode;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Text(DateFormat('h:mm a', lang).format(p.at), style: context.text.labelMedium?.copyWith(color: context.pencil)),
        const Spacer(),
        _Touch(label: l10n.get('talkRub'), onTap: widget.onRub, child: PageMark.eraser()),
      ]),
      Semantics(
        button: true,
        hint: l10n.get('journalGoOn'),
        label: p.ink.isEmpty ? null : l10n.get('journalByHand'),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onOpen,
          child: p.ink.isEmpty ? Handwritten(p.text.trim(), color: context.myInk, size: 25) : InkPicture(_on(context.isDark, context.myInk, _ink)),
        ),
      ),
      const SizedBox(height: 10),
    ]);
  }
}

/// Where the journal is kept, and the choice of a copy in the account.
class _Kept extends ConsumerStatefulWidget {
  const _Kept();

  @override
  ConsumerState<_Kept> createState() => _KeptState();
}

class _KeptState extends ConsumerState<_Kept> {
  bool _busy = false;

  Future<void> _choose(bool on) async {
    final messenger = ScaffoldMessenger.of(context), l10n = AppLocalizations.of(context);
    setState(() => _busy = true);
    final done = await ref.read(journalProvider.notifier).keepCopy(on);
    if (!done) messenger.showSnackBar(SnackBar(content: Text(l10n.get(on ? 'journalCopyLater' : 'journalCopyStays'))));
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context), account = ref.watch(journalRemoteProvider) != null, copied = account && (ref.watch(journalCopiedProvider).valueOrNull ?? false);
    return Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 6, children: [
      Text(l10n.get(copied ? 'journalCopied' : 'journalHere'), style: context.text.bodyMedium?.copyWith(color: context.pencil, height: 1.4)),
      if (account && !_busy)
        InkWord(l10n.get(copied ? 'journalUncopy' : 'journalCopy', her: ref.watch(speaksToHerProvider)), small: true, color: context.pencil, patch: context.pencil.withValues(alpha: 0.5), onTap: () => _choose(!copied)),
    ]);
  }
}

/// Every day that has writing, the latest first.
class _Pages extends ConsumerWidget {
  final Map<String, JournalDay> pages;
  final double below;
  final ValueChanged<DateTime> onDay;
  final VoidCallback onBack;
  const _Pages(this.pages, {required this.below, required this.onDay, required this.onBack});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context), lang = ref.watch(localeProvider).languageCode;
    final days = [for (final e in pages.entries) if (e.value.pieces.isNotEmpty) e.key]..sort((a, b) => b.compareTo(a));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(child: Text(l10n.get('journalAll'), style: context.text.titleLarge?.copyWith(color: context.myInk, height: 1.25))),
        InkWord(l10n.get('journalClose'), small: true, patch: const Color(0xFF9A8FCB), onTap: onBack),
      ]),
      Expanded(
        child: ListView.builder(
          padding: EdgeInsets.only(bottom: 16 + below),
          itemCount: days.length,
          itemBuilder: (context, i) {
            final day = DateTime.parse(days[i]), first = pages[days[i]]!.pieces.first, month = i == 0 || days[i - 1].substring(0, 7) != days[i].substring(0, 7);
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (month) Padding(padding: const EdgeInsets.only(top: 10, bottom: 2), child: Text(DateFormat('MMMM y', lang).format(day), style: context.text.labelLarge?.copyWith(color: context.pencil))),
              Semantics(
                button: true,
                child: TapScale(
                  onTap: () => onDay(day),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 56),
                    child: Row(children: [
                      SizedBox(
                        width: 58,
                        child: Column(children: [
                          Text(DateFormat('d', lang).format(day), style: context.text.titleLarge?.copyWith(color: context.myInk, height: 1.1)),
                          FittedBox(fit: BoxFit.scaleDown, child: Text(DateFormat('EEEE', lang).format(day), style: context.text.labelSmall?.copyWith(color: context.pencil))),
                        ]),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: first.ink.isEmpty
                            ? Text(first.text.trim().split('\n').first, maxLines: 1, overflow: TextOverflow.ellipsis, style: _hand(first.text, context.myInk, 22))
                            : ClipRect(child: Align(alignment: AlignmentDirectional.centerStart, child: SizedBox(width: 190, child: InkPicture(_on(context.isDark, context.myInk, Strokes.read(first.ink)), height: 50)))),
                      ),
                    ]),
                  ),
                ),
              ),
            ]);
          },
        ),
      ),
    ]);
  }
}

TextStyle _hand(String text, Color color, double size) {
  final rtl = RegExp(r'[\u0600-\u06FF]').hasMatch(text);
  return TextStyle(fontFamily: rtl ? 'Aref Ruqaa' : 'Caveat', fontFamilyFallback: const ['Aref Ruqaa', 'Caveat', 'Marhey'], fontSize: size, color: color, height: 1.36);
}

// ------------------------------------------------------------------- writing

/// Keeps what is written a moment after it changes, and when it's closed.
mixin _Keeps<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  JournalWriting get writing;
  JournalPiece? get now; // what has been written; null when nothing changed
  late final _journal = ref.read(journalProvider.notifier);
  late final _open = ref.read(journalWritingProvider.notifier);
  Timer? _wait;

  void changed() {
    _wait?.cancel();
    _wait = Timer(const Duration(milliseconds: 500), _keep);
  }

  void _keep() {
    _wait?.cancel();
    _wait = null;
    final piece = now;
    if (piece == null || !_journal.mounted) return;
    if (!piece.isEmpty) return _journal.put(writing.day, piece);
    if (_journal.on(writing.day).any((p) => p.id == piece.id)) _journal.remove(writing.day, piece.id);
  }

  /// Going to the background may be the last the app hears.
  late final AppLifecycleListener _life = AppLifecycleListener(onHide: _keep);

  @override
  void initState() {
    super.initState();
    _journal;
    _open;
    _life;
  }

  void done() {
    HapticFeedback.lightImpact();
    PaperSounds.play(PaperSound.check);
    _keep();
    _open.state = null;
  }

  @override
  void dispose() {
    _life.dispose();
    if (_wait != null) {
      _wait!.cancel();
      scheduleMicrotask(_keep); // not while the page is being taken apart
    }
    super.dispose();
  }
}

class _Typed extends ConsumerStatefulWidget {
  final JournalWriting writing;
  final double below;
  const _Typed(this.writing, {super.key, required this.below});

  @override
  ConsumerState<_Typed> createState() => _TypedState();
}

class _TypedState extends ConsumerState<_Typed> with _Keeps {
  late final _text = TextEditingController(text: writing.piece.text);
  String? _last;

  @override
  JournalWriting get writing => widget.writing;

  @override
  JournalPiece? get now => _last == null ? null : JournalPiece(id: writing.piece.id, at: writing.piece.at, edited: DateTime.now(), text: _last!.trimRight());

  @override
  void dispose() {
    super.dispose();
    _text.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context), her = ref.watch(speaksToHerProvider), style = _hand(l10n.isRtl ? 'ا' : 'a', context.myInk, 25);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [const Spacer(), InkWord(l10n.get('journalDone'), on: true, patch: const Color(0xFF6BAA8A), onTap: done)]),
      Expanded(
        child: TextField(
          controller: _text,
          autofocus: true,
          expands: true,
          maxLines: null,
          textAlignVertical: TextAlignVertical.top,
          keyboardType: TextInputType.multiline,
          textCapitalization: TextCapitalization.sentences,
          cursorColor: context.myInk,
          style: style,
          onChanged: (t) {
            _last = t;
            changed();
          },
          decoration: InputDecoration(
            hintText: l10n.get('journalHint', her: her),
            hintStyle: style.copyWith(color: context.pencil.withValues(alpha: 0.85)),
            filled: false,
            isDense: true,
            contentPadding: EdgeInsets.only(bottom: widget.below + 12),
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
          ),
        ),
      ),
    ]);
  }
}

class _ByHand extends ConsumerStatefulWidget {
  final JournalWriting writing;
  final double below;
  const _ByHand(this.writing, {super.key, required this.below});

  @override
  ConsumerState<_ByHand> createState() => _ByHandState();
}

class _ByHandState extends ConsumerState<_ByHand> with _Keeps {
  static const _thin = 6.5, _wide = 24.0;
  final _scroll = ScrollController();
  InkPen? _made;
  InkPen get _pen => _made!;
  late List<InkStroke> _before;
  late Color _light;
  bool _drawn = false;
  Timer? _settle;

  @override
  JournalWriting get writing => widget.writing;

  @override
  JournalPiece? get now => _drawn ? JournalPiece(id: writing.piece.id, at: writing.piece.at, edited: DateTime.now(), ink: Strokes.write(_off(_light, _pen.strokes))) : null;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_made != null) return;
    _light = _navyOn(context);
    _before = _on(context.isDark, _light, Strokes.read(writing.piece.ink));
    _made = InkPen(strokes: _before, tool: InkTool.pen, color: _light, width: _thin)..addListener(_changed);
    _before = _pen.strokes;
  }

  void _changed() {
    if (!identical(_before, _pen.strokes)) {
      _before = _pen.strokes;
      _drawn = true;
      changed();
    }
    // a line under way is painted by the paper itself
    if (_pen.live == null && mounted) setState(() {});
  }

  @override
  void dispose() {
    _settle?.cancel();
    super.dispose();
    scheduleMicrotask(_pen.dispose);
    _scroll.dispose();
  }

  void _moved(double dy) {
    if (!_scroll.hasClients) return;
    _scroll.jumpTo((_scroll.offset - dy).clamp(0.0, _scroll.position.maxScrollExtent));
    _settle?.cancel();
    _settle = Timer(const Duration(milliseconds: 160), () => _go(_scroll.offset));
  }

  /// To [to], or as near as leaves the writing on the notebook's lines.
  void _go(double to) {
    if (!mounted || !_scroll.hasClients) return;
    final end = (_scroll.position.maxScrollExtent / _rule).floor() * _rule;
    _scroll.animateTo(((to / _rule).round() * _rule).clamp(0.0, end), duration: AppMotion.medium, curve: AppMotion.emphasized);
  }

  void _hold(InkTool tool, [Color? color]) {
    HapticFeedback.selectionClick();
    _pen.hold(tool: tool, color: color ?? _pen.color, width: tool == InkTool.pen ? _thin : _wide);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context), pen = _pen, inks = [_light, ..._inks.skip(1)];
    final words = [l10n.get('journalInk1'), l10n.get('journalInk2'), l10n.get('journalInk3'), l10n.get('journalInk4')];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Opacity(opacity: pen.canUndo ? 1 : 0.3, child: _Touch(label: l10n.get('undo'), onTap: pen.canUndo ? pen.undo : null, child: _UndoMark(context.myInk))),
        _Touch(label: l10n.get('journalUp'), onTap: () => _go(_scroll.offset - _rule * 3), child: _Arrow(down: false, color: context.myInk)),
        _Touch(label: l10n.get('journalDown'), onTap: () => _go(_scroll.offset + _rule * 3), child: _Arrow(down: true, color: context.myInk)),
        const Spacer(),
        InkWord(l10n.get('journalDone'), on: true, patch: const Color(0xFF6BAA8A), onTap: done),
      ]),
      Expanded(
        child: LayoutBuilder(builder: (context, box) {
          final deep = Strokes.depth(pen.strokes) * box.maxWidth / Strokes.across;
          return Stack(fit: StackFit.expand, children: [
            SingleChildScrollView(
              controller: _scroll,
              physics: const NeverScrollableScrollPhysics(),
              child: InkPaper(pen: pen, height: math.max(box.maxHeight, deep) + box.maxHeight * 0.8, onScroll: _moved, label: l10n.get('journalPaper')),
            ),
            if (pen.isEmpty && pen.live == null)
              IgnorePointer(child: Text(l10n.get('journalFinger', her: ref.watch(speaksToHerProvider)), style: _hand(l10n.isRtl ? 'ا' : 'a', context.pencil.withValues(alpha: 0.85), 23))),
          ]);
        }),
      ),
      Padding(
        padding: EdgeInsets.only(bottom: widget.below + 2),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(children: [
            _Held(on: !pen.rubbing && pen.tool == InkTool.pen, child: _Touch(label: l10n.get('journalPen'), on: !pen.rubbing && pen.tool == InkTool.pen, onTap: () => _hold(InkTool.pen), child: _PenMark(pen.color))),
            _Held(on: !pen.rubbing && pen.tool == InkTool.crayon, child: _Touch(label: l10n.get('journalCrayon'), on: !pen.rubbing && pen.tool == InkTool.crayon, onTap: () => _hold(InkTool.crayon), child: _PenMark(pen.color, crayon: true))),
            _Held(on: pen.rubbing, child: _Touch(label: l10n.get('journalEraser'), on: pen.rubbing, onTap: pen.rub, child: PageMark.eraser())),
            const SizedBox(width: 10),
            for (final (i, c) in inks.indexed) _Touch(label: words[i], on: !pen.rubbing && pen.color == c, onTap: () => _hold(pen.tool, c), child: _Blot(c, on: !pen.rubbing && pen.color == c)),
          ]),
        ),
      ),
    ]);
  }
}

// ------------------------------------------------------------------- drawings

/// A tool; the one in hand is lifted, on a patch of crayon.
class _Held extends StatelessWidget {
  final bool on;
  final Widget child;
  const _Held({required this.on, required this.child});

  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: on ? SwashPainter(const Color(0xFFE9A93C).withValues(alpha: 0.38), seed: 4) : null,
        child: AnimatedSlide(offset: Offset(0, on ? -0.08 : 0.06), duration: AppMotion.fast, child: child),
      );
}

/// A pen or a crayon standing on its tip, in the colour it writes.
class _PenMark extends StatelessWidget {
  final Color color;
  final bool crayon;
  final Size size;
  const _PenMark(this.color, {this.crayon = false, this.size = const Size(34, 44)});

  @override
  Widget build(BuildContext context) => PageMark(size, now: (color, crayon), (c, s, dark) {
        final w = crayon ? 6.5 : 4.4, wood = crayon ? color : const Color(0xFFF0D2A4);
        c
          ..translate(s.width / 2 - 5, s.height - 5)
          ..rotate(0.32)
          ..drawPath(Path()..addPolygon([Offset(-w, -10), Offset(w, -10), Offset(w, -34), Offset(-w, -34)], true), fillP(color))
          ..drawPath(Path()..addPolygon([Offset(crayon ? -2.5 : 0, 0), Offset(crayon ? 2.5 : 0, 0), Offset(w, -10), Offset(-w, -10)], true), fillP(wood));
        if (crayon) c.drawPath(Path()..addPolygon([Offset(-w, -16), Offset(w, -16), Offset(w, -28), Offset(-w, -28)], true), fillP(const Color(0xFFF6EAD0)));
      });
}

class _KeysMark extends StatelessWidget {
  const _KeysMark();

  @override
  Widget build(BuildContext context) => PageMark(const Size(40, 40), (c, s, dark) {
        c.drawPath(Path()..addRRect(RRect.fromRectAndRadius(const Rect.fromLTRB(3, 10, 37, 32), const Radius.circular(4))), fillP(const Color(0xFFA9CDB6)));
        final key = strokeP(const Color(0xFF3B2A22), 2.4);
        for (var i = 0; i < 4; i++) {
          c.drawLine(Offset(9.0 + i * 7, 17), Offset(10.5 + i * 7, 17), key);
        }
        c.drawLine(const Offset(12, 25.5), const Offset(28, 25), key);
      });
}

class _Blot extends StatelessWidget {
  final Color color;
  final bool on;
  const _Blot(this.color, {required this.on});

  @override
  Widget build(BuildContext context) => PageMark(const Size(36, 36), now: (color, on), (c, s, dark) {
        final o = Offset(s.width / 2, s.height / 2);
        c.drawCircle(o, on ? 13 : 9, fillP(color));
        if (on) c.drawCircle(o, 16.5, strokeP(color, 1.6));
      });
}

class _UndoMark extends StatelessWidget {
  final Color color;
  const _UndoMark(this.color);

  @override
  Widget build(BuildContext context) => PageMark(const Size(32, 32), now: color, (c, s, dark) {
        c
          ..drawPath(
              Path()
                ..moveTo(7, 13)
                ..cubicTo(16, 5, 28, 10, 25, 20)
                ..quadraticBezierTo(23, 27, 13, 26),
              strokeP(color, 2.2))
          ..drawPath(Path()..addPolygon(const [Offset(13, 5), Offset(6, 13), Offset(15, 18)], false), strokeP(color, 2.2));
      });
}

/// To the next page or the one before, or down and up the page.
class _Arrow extends StatelessWidget {
  final bool forward;
  final bool? down;
  final Color color;
  const _Arrow({this.forward = true, this.down, required this.color});

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final turn = down == null ? (forward != rtl ? 0.0 : math.pi) : (down! ? math.pi / 2 : -math.pi / 2);
    return PageMark(const Size(30, 30), now: (turn, color), (c, s, dark) {
      c
        ..translate(s.width / 2, s.height / 2)
        ..rotate(turn)
        ..drawPath(Path()..addPolygon(const [Offset(-4, -8), Offset(5, 0), Offset(-4, 8)], false), strokeP(color, 2.6));
      if (down != null) c.drawLine(const Offset(-11, 0), const Offset(4, 0), strokeP(color, 2.2));
    });
  }
}
