import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:share_plus/share_plus.dart';

import '../../data/docs/expenses.dart' show expensesProvider;
import '../../data/docs/gamiya.dart';
import '../../data/family/family.dart' show familyProvider, friendsProvider;
import '../../l10n/app_localizations.dart';
import '../../logic/prayer_schedule.dart' show timeProvider;
import '../../providers/app_providers.dart';
import '../../providers/companion_provider.dart';
import '../../services/paper_sounds.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import '../companion/coach_moment.dart' show bigTitle;
import '../illustrations/base.dart';
import '../illustrations/crayon_canvas.dart';
import '../illustrations/room.dart' show OnTable, drawShare;
import '../journal/decor.dart';
import '../journal/sketch.dart';
import '../revelation/mint_note.dart' show noteHand, noteAct, notePencil, noteNavy, NoteDashes;
import '../room/notebook.dart' show InkWord, NotebookInk;
import '../ui/motion.dart';
import '../ui/undo.dart';
import 'house_jar.dart' show paperCreases;

const gamiyaColor = Color(0xFFC79A56);

/// What a whole share starts at, until they write their own.
const _share = {GamiyaEvery.month: 1000, GamiyaEvery.week: 100, GamiyaEvery.day: 10};
const _green = Color(0xFF6BAA8A), _honey = Color(0xFFE9A93C), _rose = Color(0xFFD98A86);

/// Which page of the gam'iya is open.
enum GamiyaPageOf { book, basics, people, order, draw, arrange, swap, hard }

/// The open page, and the book being put together before it is saved.
@immutable
class GamiyaView {
  final GamiyaPageOf page;
  final String? id; // the book that is open, among several
  final Gamiya? draft;
  final int drawn; // papers out of the bowl so far
  const GamiyaView({this.page = GamiyaPageOf.book, this.id, this.draft, this.drawn = 0});
  GamiyaView go(GamiyaPageOf page, {Gamiya? draft, int? drawn}) => GamiyaView(page: page, id: id, draft: draft ?? this.draft, drawn: drawn ?? this.drawn);
}

final gamiyaViewProvider = StateProvider<GamiyaView>((ref) {
  ref.watch(currentUserIdProvider);
  return const GamiyaView();
});

/// What lies on the low table meanwhile.
OnTable gamiyaTable(GamiyaView v, GamiyaDoc doc) => v.page == GamiyaPageOf.draw ? OnTable.bowl : (doc.all.isEmpty && v.draft == null ? OnTable.shut : OnTable.open);

/// The one that is open, or the first.
Gamiya? gamiyaOpen(GamiyaView v, GamiyaDoc doc) => doc.all.where((g) => g.id == v.id).firstOrNull ?? doc.all.firstOrNull;

/// A share, as a loaf cut up.
class Loaf extends StatelessWidget {
  final int quarters;
  final double size;
  const Loaf(this.quarters, {super.key, this.size = 20});
  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(size), painter: _LoafPainter(quarters / 4));
}

class _LoafPainter extends CustomPainter {
  final double share;
  const _LoafPainter(this.share);
  @override
  void paint(Canvas canvas, Size s) => drawShare(CrayonCanvas(canvas, paper: const Color(0xFFFFF8E6), ink: const Color(0xFF3B2A22), hand: 0), s.center(Offset.zero), s.width / 2 - 1.5, share);
  @override
  bool shouldRepaint(_LoafPainter old) => old.share != share;
}

/// A leaf of the account book: its own paper, its rules and the red double
/// line by the months.
class _LeafPainter extends CustomPainter {
  final double head, row, months;
  final bool rtl;
  const _LeafPainter(this.head, this.row, this.months, this.rtl);

  @override
  void paint(Canvas canvas, Size s) {
    final r = math.Random(5), edge = Path()..moveTo(0, 2);
    edge.lineTo(s.width, 0);
    edge.lineTo(s.width, s.height);
    for (double x = s.width; x > 0; x -= 7) {
      edge.lineTo(x, s.height - 1 - r.nextDouble() * 3);
    }
    edge.close();
    canvas
      ..drawShadow(edge, const Color(0x883A2A1A), 2.5, false)
      ..drawPath(edge, Paint()..color = const Color(0xFFF6EBCB))
      ..save()
      ..clipPath(edge);
    final rule = Paint()
      ..color = const Color(0x667FA79B)
      ..strokeWidth = 1;
    for (var y = head; y < s.height - 6; y += row) {
      canvas.drawLine(Offset(0, y), Offset(s.width, y + 0.6), rule);
    }
    final by = rtl ? s.width - months : months;
    final red = Paint()
      ..color = const Color(0x99C0574B)
      ..strokeWidth = 1.1;
    canvas
      ..drawLine(Offset(0, head), Offset(s.width, head), red)
      ..drawLine(Offset(0, head + 2.6), Offset(s.width, head + 2.6), red)
      ..drawLine(Offset(by, head), Offset(by, s.height), red)
      ..restore()
      ..drawPath(edge, Paint()
        ..color = const Color(0x66735A34)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1);
  }

  @override
  bool shouldRepaint(_LeafPainter old) => old.head != head || old.row != row || old.months != months || old.rtl != rtl;
}

class _NowPainter extends CustomPainter {
  const _NowPainter();
  @override
  void paint(Canvas canvas, Size s) {
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 11;
    canvas.saveLayer(Offset.zero & s, Paint()..color = const Color(0xFF000000).withValues(alpha: 0.32));
    p.color = const Color(0xFFE9A93C);
    for (final (i, y) in const [0.28, 0.5, 0.74].indexed) {
      canvas.drawPath(
          Path()
            ..moveTo(s.width - 10 - i * 2, s.height * y)
            ..quadraticBezierTo(s.width / 2, s.height * y - 2, 10.0 + (i.isOdd ? 5 : 0), s.height * y + 1),
          p);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_NowPainter old) => false;
}

class _Struck extends CustomPainter {
  const _Struck();
  @override
  void paint(Canvas canvas, Size s) => canvas.drawPath(
      Path()
        ..moveTo(s.width + 3, s.height * 0.52)
        ..quadraticBezierTo(s.width / 2, s.height * 0.62, -3, s.height * 0.5),
      strokeP(const Color(0xCCB8564B), 1.8));
  @override
  bool shouldRepaint(_Struck old) => false;
}


/// Words and dates of the book, in the reader's language.
class _Words {
  final AppLocalizations l10n;
  final String lang;
  final bool her;
  const _Words(this.l10n, this.lang, this.her);
  String get(String k) => l10n.get(k, her: her);
  String fmt(String k, Map<String, Object> m) => l10n.fmt(k, m, her: her);
  String month(DateTime d) => DateFormat.MMMM(lang).format(d);
  String day(DateTime d) => lang == 'ar' ? '${d.day} ${month(d)}' : '${month(d)} ${d.day}';

  /// When turn [i] of [g] is: its month, its date, or the day's name where the
  /// days don't come round twice.
  String when(Gamiya g, int i) => switch (g.every) {
        GamiyaEvery.month => month(g.month(i)),
        GamiyaEvery.day when g.months <= 7 => DateFormat.EEEE(lang).format(g.month(i)),
        _ => day(g.month(i)),
      };

  /// The words that speak of a month, for a book by the week or by the day.
  String per(Gamiya g, String k) => g.every == GamiyaEvery.month ? k : '${k}_${g.every.name}';
  String money(num n, String unit) => '${n == n.roundToDouble() ? n.round() : n.toStringAsFixed(2).replaceFirst(RegExp(r'0$'), '')} $unit'.trim();
  String names(Iterable<GamiyaSeat> s) => s.map((x) => x.name).join(l10n.isRtl ? '، ' : ', ');
}

/// The leaf of the account book: a line for each month.
class GamiyaLeaf extends StatelessWidget {
  final Gamiya g;
  final int now; // this month, from 0
  final String title, side;
  final String Function(int) month;
  final String thisMonth, yours;
  final Set<int> marked; // while months are being put in order
  final ValueChanged<int>? onRow;
  final bool Function(int i)? ticks; // whether that line can be touched
  final String Function(int i)? says; // what it is, for a screen reader
  const GamiyaLeaf(this.g, {super.key, required this.now, required this.title, required this.side, required this.month, required this.thisMonth, required this.yours, this.marked = const {}, this.onRow, this.ticks, this.says});

  @override
  Widget build(BuildContext context) {
    final k = MediaQuery.textScalerOf(context).scale(10) / 10, row = math.max(44.0, 30.0 * k), head = math.max(48.0, 34.0 * k), months = (76.0 * math.max(1.0, k * 0.9)).clamp(76.0, 120.0);
    Widget name(GamiyaSeat s, Color color) => Row(mainAxisSize: MainAxisSize.min, children: [
          Loaf(s.quarters, size: 17),
          const SizedBox(width: 4),
          Text(s.name, style: noteHand(context, size: 19, color: color)),
        ]);
    Widget line(int i) {
      final who = g.turn(i), past = g.isHanded(i), here = i == now, mine = who.any((s) => s.me), struck = g.struck(i);
      final end = past
          ? Icon(Icons.check_rounded, size: 19, color: const Color(0xFF4F8F6E).withValues(alpha: 0.9))
          : here
              ? Text(mine ? yours : thisMonth, style: noteHand(context, size: 15, color: mine ? const Color(0xFF1E6B57) : const Color(0xFF8A5A12)))
              : mine && i > now
                  ? Text(yours, style: noteHand(context, size: 15, color: const Color(0xFF1E6B57)))
                  : null;
      final body = SizedBox(
        height: row,
        child: CustomPaint(
          painter: here && marked.isEmpty || marked.contains(i) ? const _NowPainter() : null,
          child: Row(children: [
            SizedBox(
              width: months,
              child: Padding(
                padding: const EdgeInsetsDirectional.only(start: 12, end: 4),
                child: FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: Text(month(i), style: noteHand(context, size: 18, color: here ? noteNavy : notePencil))),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  for (final s in struck) ...[
                    CustomPaint(foregroundPainter: const _Struck(), child: Text(s.name, style: noteHand(context, size: 17, color: notePencil.withValues(alpha: 0.6)))),
                    const SizedBox(width: 10),
                  ],
                  for (final (n, s) in who.indexed) ...[
                    if (n > 0) const SizedBox(width: 11),
                    name(s, past ? notePencil.withValues(alpha: 0.85) : s.moved ? const Color(0xFF1E6B57) : noteNavy),
                  ],
                ]),
              ),
            ),
            if (end != null) Padding(padding: const EdgeInsetsDirectional.only(start: 6, end: 12), child: end),
          ]),
        ),
      );
      final can = onRow != null && (ticks?.call(i) ?? true);
      return Semantics(
        button: can,
        checked: can && marked.isEmpty && ticks != null ? past : null,
        selected: marked.contains(i) ? true : null,
        label: '${month(i)}: ${who.map((s) => s.name).join(' ')}${says == null ? '' : ' ${says!(i)}'}',
        excludeSemantics: true,
        onTap: can ? () => onRow!(i) : null,
        child: can ? GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => onRow!(i), child: body) : body,
      );
    }

    return CustomPaint(
      painter: _LeafPainter(head, row, months, Directionality.of(context) == TextDirection.rtl),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          height: head,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(children: [
              Expanded(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: noteHand(context, size: 23, color: noteNavy))),
              const SizedBox(width: 8),
              Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text(side, style: noteHand(context, size: 15)))),
            ]),
          ),
        ),
        for (var i = 0; i < g.months; i++) line(i),
        const SizedBox(height: 10),
      ]),
    );
  }
}

/// The gam'iya's pages in the notebook: starting one, its book, changing
/// turns, and a word when someone needs a few days.
class GamiyaPage extends ConsumerStatefulWidget {
  const GamiyaPage({super.key});

  @override
  ConsumerState<GamiyaPage> createState() => _GamiyaPageState();
}

class _GamiyaPageState extends ConsumerState<GamiyaPage> {
  late _Words w;
  int? _picked; // the month touched first, while putting them in order
  String? _a, _b; // whose turns would change
  String? _who; // who needs a few days
  bool _talk = false;
  DateTime? _to;
  final _name = TextEditingController();

  GamiyaNotifier get _book => ref.read(gamiyaProvider.notifier);
  void _go(GamiyaPageOf page, {Gamiya? draft, int? drawn}) {
    HapticFeedback.selectionClick();
    final v = ref.read(gamiyaViewProvider.notifier);
    setState(() => _picked = _a = _b = _who = _to = null);
    _talk = false;
    v.state = v.state.go(page, draft: draft, drawn: drawn);
  }

  void _draft(Gamiya g) => ref.read(gamiyaViewProvider.notifier).update((v) => v.go(v.page, draft: g));
  void _close() => ref.read(gamiyaViewProvider.notifier).update((v) => GamiyaView(id: v.id));

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  String get _me {
    final n = ref.read(companionPrefsProvider).name.trim();
    return n.isEmpty ? w.get('gmMe') : n;
  }

  String _newId(String of) => '$of${DateTime.now().microsecondsSinceEpoch}';

  void _start() {
    final now = ref.read(timeProvider), me = GamiyaSeat(id: _newId('s'), name: _me, me: true);
    _go(GamiyaPageOf.basics, draft: Gamiya(id: _newId('g'), name: w.get('gmName_family'), share: _share[GamiyaEvery.month]!, unit: w.get('gmUnit_${ref.read(expensesProvider).currency}'), start: DateTime(now.year, now.month), keeper: me.id, seats: [me]));
  }

  Future<void> _send(String text) => SharePlus.instance.share(ShareParams(text: text));

  @override
  Widget build(BuildContext context) {
    w = _Words(AppLocalizations.of(context), ref.watch(localeProvider).languageCode, ref.watch(speaksToHerProvider));
    final v = ref.watch(gamiyaViewProvider), doc = ref.watch(gamiyaProvider), g = gamiyaOpen(v, doc), d = v.draft, now = ref.watch(timeProvider);
    final page = switch (v.page) {
      GamiyaPageOf.basics when d != null => _basics(d, now),
      GamiyaPageOf.people when d != null => _people(d),
      GamiyaPageOf.order when d != null => _order(d),
      GamiyaPageOf.draw when d != null => _draw(d, v.drawn),
      GamiyaPageOf.arrange when d != null => _arrange(d),
      GamiyaPageOf.swap when g != null => _swap(g, now),
      GamiyaPageOf.hard when g != null => _hard(g, now),
      _ => g == null ? _empty() : _month(g, now, doc.all),
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 6, 4, 24),
      child: Column(key: ValueKey((v.page, g?.id)), crossAxisAlignment: CrossAxisAlignment.stretch, children: page),
    );
  }

  // ------------------------------------------------------------- small parts

  Widget _gap(double h) => SizedBox(height: h);
  Widget _plain(String t, {Color? color, TextAlign? align}) => Text(t, textAlign: align, style: context.text.bodyLarge?.copyWith(color: color ?? context.pencil, height: 1.45));
  Widget _title(String t) => Padding(padding: const EdgeInsetsDirectional.only(start: 6, bottom: 4), child: Text(t, style: bigTitle(context, size: 23)));
  Widget _label(String t) => Padding(padding: const EdgeInsetsDirectional.only(start: 6), child: _plain(t));
  Widget _says(String t, {TextAlign? align}) => Padding(padding: const EdgeInsetsDirectional.only(start: 6), child: Text(t, textAlign: align, style: noteHand(context, size: 20, color: context.coachInk)));
  Widget _quiet(String t, VoidCallback onTap, {bool small = false}) => InkWord(t, small: small, color: context.pencil, patch: context.pencil.withValues(alpha: 0.5), onTap: onTap);
  Widget _row(List<Widget> words) => Center(child: Wrap(alignment: WrapAlignment.center, spacing: 22, children: words));

  Widget _check(String label, bool on, VoidCallback onTap, {Widget? trailing, String? note, double size = 21}) => Semantics(
        button: true,
        checked: on,
        label: note == null ? label : '$label. $note',
        excludeSemantics: true,
        child: TapScale(
          scale: 0.98,
          onTap: () {
            HapticFeedback.lightImpact();
            if (!on) PaperSounds.play(PaperSound.check);
            onTap();
          },
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 46),
            child: Row(children: [
              const SizedBox(width: 4),
              SketchCheckbox(checked: on, color: _green, boxColor: context.pencil, size: 22, seed: label.length + label.hashCode % 7),
              const SizedBox(width: 9),
              Flexible(
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: noteHand(context, size: size, color: on ? context.pencil : context.myInk).copyWith(height: 1.25)),
                  if (note != null) Text(note, style: context.text.bodySmall?.copyWith(color: context.pencil)),
                ]),
              ),
              if (trailing != null) ...[const SizedBox(width: 5), trailing],
            ]),
          ),
        ),
      );

  /// A word with an arrow on each side: a month, a day.
  Widget _steps(String label, {required String less, required String more, VoidCallback? onLess, VoidCallback? onMore}) {
    Widget arrow(IconData i, String tip, VoidCallback? go) => IconButton(
          tooltip: tip,
          icon: Icon(i, color: go == null ? context.pencil.withValues(alpha: 0.3) : context.pencil),
          onPressed: go == null
              ? null
              : () {
                  HapticFeedback.selectionClick();
                  go();
                },
        );
    return Row(children: [
      arrow(Icons.chevron_left_rounded, less, onLess),
      Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text(label, style: noteHand(context, size: 22, color: context.myInk)))),
      arrow(Icons.chevron_right_rounded, more, onMore),
    ]);
  }

  InputDecoration _under(String hint) {
    final side = UnderlineInputBorder(borderSide: BorderSide(color: context.palette.ruled));
    return InputDecoration(
      hintText: hint,
      hintStyle: noteHand(context, size: 21, color: context.pencil.withValues(alpha: 0.8)),
      isDense: true,
      filled: false,
      counterText: '',
      contentPadding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
      border: side,
      enabledBorder: side,
    );
  }

  // --------------------------------------------------------------- none yet

  List<Widget> _empty() => [
        _gap(6),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: const [Loaf(4, size: 44), SizedBox(width: 12), Loaf(2, size: 44), SizedBox(width: 12), Loaf(1, size: 44)]),
        _gap(10),
        Text(w.get('gmEmptyTitle'), textAlign: TextAlign.center, style: bigTitle(context, size: 23)),
        _gap(2),
        _plain(w.get('gmEmptyHow'), align: TextAlign.center),
        _gap(6),
        Center(child: _says(w.get('gmOnly'), align: TextAlign.center)),
        _gap(8),
        _row([InkWord(w.get('gmNew'), on: true, patch: _honey, onTap: _start)]),
      ];

  // ------------------------------------------------------------ starting one

  List<Widget> _basics(Gamiya d, DateTime now) {
    final at = d.at(now);
    return [
      _title(w.get('gmNewTitle')),
      _label(w.get('gmAmong')),
      Wrap(spacing: 10, children: [
        for (final a in GamiyaWith.values)
          InkWord(w.get('gmAmong_${a.name}'), on: d.among == a, patch: _green, onTap: () {
            // the name goes with it, unless they wrote their own
            final own = GamiyaWith.values.every((x) => d.name != w.get('gmName_${x.name}'));
            _draft(d.copyWith(among: a, name: own ? d.name : w.get('gmName_${a.name}')));
          }),
      ]),
      _gap(6),
      _label(w.get('gmName')),
      _Field(key: ValueKey('name ${d.among}'), text: d.name, style: noteHand(context, size: 23, color: context.myInk), decoration: _under(w.get('gmName_${d.among.name}')), max: 30, onChanged: (t) => _draft(ref.read(gamiyaViewProvider).draft!.copyWith(name: t))),
      _gap(12),
      _label(w.get('gmEvery')),
      Wrap(spacing: 10, children: [
        for (final e in const [GamiyaEvery.day, GamiyaEvery.week, GamiyaEvery.month])
          InkWord(w.get('gmEvery_${e.name}'), on: d.every == e, patch: _honey, onTap: () {
            if (d.every == e) return;
            HapticFeedback.selectionClick();
            // what a share is goes with it, unless they wrote their own
            _draft(d.copyWith(every: e, start: e == GamiyaEvery.month ? DateTime(now.year, now.month) : DateTime(now.year, now.month, now.day), share: d.share == _share[d.every] ? _share[e] : d.share));
          }),
      ]),
      _gap(6),
      _label(w.get(w.per(d, 'gmShare'))),
      Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Expanded(
          flex: 3,
          child: _Field(key: ValueKey(d.every == GamiyaEvery.month ? 'share' : 'share ${d.every.name}'), text: '${d.share}', number: true, style: noteHand(context, size: 23, color: context.myInk), decoration: _under('${_share[d.every]}'), max: 7, onChanged: (t) => _draft(ref.read(gamiyaViewProvider).draft!.copyWith(share: int.tryParse(t) ?? 0))),
        ),
        const SizedBox(width: 12),
        Expanded(
          flex: 2,
          child: _Field(key: const ValueKey('unit'), text: d.unit, style: noteHand(context, size: 21, color: context.myInk), decoration: _under(w.get('gmUnit')), max: 12, onChanged: (t) => _draft(ref.read(gamiyaViewProvider).draft!.copyWith(unit: t))),
        ),
      ]),
      _gap(12),
      if (d.every != GamiyaEvery.month) ...[
        _label(w.get('gmFirstTurn')),
        _steps('${DateFormat.EEEE(w.lang).format(d.start)} ${w.day(d.start)}',
            less: w.get('gmEarlierDay'),
            more: w.get('gmLaterDay'),
            onLess: at >= (d.every == GamiyaEvery.week ? 20 : 30) ? null : () => _draft(d.copyWith(start: DateTime(d.start.year, d.start.month, d.start.day - 1))),
            onMore: at <= (d.every == GamiyaEvery.week ? -12 : -60) ? null : () => _draft(d.copyWith(start: DateTime(d.start.year, d.start.month, d.start.day + 1)))),
      ] else Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          flex: 3,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _label(w.get('gmFirst')),
            _steps('${w.month(d.start)}${d.start.year == now.year ? '' : ' ${d.start.year}'}',
                less: w.get('gmEarlierMonth'),
                more: w.get('gmLaterMonth'),
                onLess: at >= 24 ? null : () => _draft(d.copyWith(start: DateTime(d.start.year, d.start.month - 1))),
                onMore: at <= -12 ? null : () => _draft(d.copyWith(start: DateTime(d.start.year, d.start.month + 1)))),
          ]),
        ),
        Expanded(
          flex: 2,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _label(w.get('gmDay')),
            _steps('${d.day}', less: w.get('gmEarlierDay'), more: w.get('gmLaterDay'), onLess: d.day <= 1 ? null : () => _draft(d.copyWith(day: d.day - 1)), onMore: d.day >= 28 ? null : () => _draft(d.copyWith(day: d.day + 1))),
          ]),
        ),
      ]),
      if (at > 0) _label(w.get(w.per(d, 'gmPast'))),
      _gap(12),
      _row([
        if (d.share > 0 && d.name.trim().isNotEmpty) InkWord(w.get('gmNext'), on: true, patch: _honey, onTap: () => _go(GamiyaPageOf.people)),
        _quiet(w.get('gmLeave'), _close),
      ]),
    ];
  }

  void _add(Gamiya d, String name) {
    final n = name.trim();
    if (n.isEmpty || d.seats.length >= 40) return;
    HapticFeedback.lightImpact();
    PaperSounds.play(PaperSound.check);
    _name.clear();
    _draft(d.copyWith(seats: [...d.seats, GamiyaSeat(id: _newId('s'), name: n)]));
  }

  List<Widget> _people(Gamiya d) {
    final circle = ref.watch(d.among == GamiyaWith.family ? familyProvider : friendsProvider), there = {for (final s in d.seats) s.name};
    final known = [for (final m in circle.members) if (m.userId != circle.myId && m.name.trim().isNotEmpty && !there.contains(m.name.trim())) m.name.trim()].take(8);
    final missing = (4 - d.quarters % 4) % 4, n = d.months;
    return [
      _title(w.get('gmPeople')),
      _label(w.get('gmPeopleHow')),
      _gap(6),
      for (final s in d.seats)
        Row(children: [
          Semantics(
            button: true,
            label: '${s.name}: ${w.get('gmShare_${s.quarters}')}',
            excludeSemantics: true,
            child: TapScale(
              onTap: () {
                HapticFeedback.selectionClick();
                _draft(d.copyWith(seats: [for (final x in d.seats) x.id == s.id ? x.copyWith(quarters: switch (x.quarters) { 4 => 2, 2 => 1, _ => 4 }) : x]));
              },
              child: SizedBox(width: 50, height: 48, child: Center(child: Loaf(s.quarters, size: 32))),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(child: Text(s.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: noteHand(context, size: 22, color: context.myInk))),
          Text(w.money(d.due(s), ''), style: context.text.bodyLarge?.copyWith(color: context.pencil)),
          IconButton(
            tooltip: '${w.get('talkRub')}: ${s.name}',
            icon: Icon(Icons.close_rounded, size: 20, color: s.me ? Colors.transparent : context.pencil),
            onPressed: s.me ? null : () => _draft(d.copyWith(seats: [for (final x in d.seats) if (x.id != s.id) x], keeper: d.keeper == s.id ? d.mine.first.id : null)),
          ),
        ]),
      Row(children: [
        Expanded(child: TextField(controller: _name, maxLength: 24, textInputAction: TextInputAction.done, onSubmitted: (t) => _add(d, t), onEditingComplete: () {}, style: noteHand(context, size: 22, color: context.myInk), decoration: _under(w.get('gmAdd')))),
        const SizedBox(width: 8),
        InkWord(w.get('gmAddWord'), small: true, patch: _green, onTap: () => _add(d, _name.text)),
      ]),
      if (known.isNotEmpty) Wrap(spacing: 10, children: [for (final k in known) InkWord('+ $k', small: true, patch: _green, onTap: () => _add(d, k))]),
      _gap(8),
      if (d.seats.length > 1) _says(missing > 0 ? w.get(w.per(d, 'gmShort_$missing')) : w.fmt(w.per(d, switch (n) { 1 => 'gmSum1', 2 => 'gmSum2', <= 10 => 'gmSum', _ => 'gmSumMany' }), {'n': n, 'm': w.money(d.share, d.unit).isEmpty ? '' : w.money(d.pot, d.unit)})),
      _gap(8),
      _row([
        if (missing == 0 && n > 1) InkWord(w.get('gmNext'), on: true, patch: _honey, onTap: () => _go(GamiyaPageOf.order)),
        _quiet(w.get('gmPrev'), () => _go(GamiyaPageOf.basics)),
      ]),
    ];
  }

  List<Widget> _order(Gamiya d) => [
        _title(w.get('gmWay')),
        for (final o in GamiyaOrder.values) _check(w.get('gmWay_${o.name}'), d.order == o, () => _draft(d.copyWith(order: o)), note: w.get(o == GamiyaOrder.agree ? w.per(d, 'gmWayHow_agree') : 'gmWayHow_${o.name}')),
        _gap(10),
        _title(w.get('gmKeeper')),
        Wrap(spacing: 10, children: [
          for (final (i, s) in d.seats.indexed)
            if (d.seats.indexWhere((x) => x.name == s.name) == i) InkWord(s.name, small: true, on: d.keeper == s.id, patch: _green, onTap: () => _draft(d.copyWith(keeper: s.id))),
        ]),
        _gap(10),
        _label(w.get('gmDeal')),
        _Field(key: const ValueKey('deal'), text: d.deal, lines: 3, style: noteHand(context, size: 20, color: context.myInk), decoration: _under(w.get('gmDealHint')), max: 200, onChanged: (t) => _draft(ref.read(gamiyaViewProvider).draft!.copyWith(deal: t))),
        _gap(12),
        _says(w.get('gmOnly')),
        _gap(8),
        _row([
          d.order == GamiyaOrder.draw
              ? InkWord(w.get('gmGoDraw'), on: true, patch: _honey, onTap: () {
                  PaperSounds.play(PaperSound.crinkle);
                  _go(GamiyaPageOf.draw, draft: d.copyWith(seats: inTurns(d.seats, chance: math.Random.secure())), drawn: 0);
                })
              : InkWord(w.get('gmGoArrange'), on: true, patch: _honey, onTap: () => _go(GamiyaPageOf.arrange, draft: d.copyWith(seats: inTurns(d.seats)))),
          _quiet(w.get('gmPrev'), () => _go(GamiyaPageOf.people)),
        ]),
      ];

  /// Saves the new book. Months gone by before it was written are taken as settled.
  void _open(Gamiya d) {
    final at = d.at(ref.read(timeProvider)).clamp(0, d.months);
    final g = d.copyWith(
      name: d.name.trim(),
      unit: d.unit.trim(),
      deal: d.deal.trim(),
      paid: {for (var i = 0; i < at; i++) for (final s in d.seats) '$i|${s.id}': true},
      handed: {for (var i = 0; i < at; i++) '$i': true},
    );
    HapticFeedback.mediumImpact();
    PaperSounds.play(PaperSound.page);
    _book.add(g);
    ref.read(gamiyaViewProvider.notifier).state = GamiyaView(id: g.id);
  }

  List<Widget> _draw(Gamiya d, int drawn) {
    final done = drawn >= d.months, who = drawn == 0 ? const <GamiyaSeat>[] : d.turn(drawn - 1), still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    void next() {
      HapticFeedback.lightImpact();
      PaperSounds.play(PaperSound.crinkle);
      ref.read(gamiyaViewProvider.notifier).update((v) => v.go(v.page, drawn: drawn + 1));
    }

    return [
      _title(w.get('gmWay_draw')),
      _gap(8),
      if (drawn == 0)
        _plain(w.get('gmDrawHow'), align: TextAlign.center)
      else
        AnimatedSwitcher(
          duration: still ? Duration.zero : AppMotion.medium,
          child: Center(
            key: ValueKey(drawn),
            child: StickyNote(
              color: const Color(0xFFFBE3A6),
              angle: drawn.isOdd ? -0.02 : 0.015,
              padding: EdgeInsets.zero,
              child: CustomPaint(
                painter: paperCreases,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 210, maxWidth: 280),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Text(w.names(who), textAlign: TextAlign.center, style: noteHand(context, size: 22)),
                      Text(w.when(d, drawn - 1), style: noteHand(context, size: 38, color: noteNavy)),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        ),
      _gap(14),
      if (who.any((s) => s.me)) _says(w.fmt(w.per(d, 'gmYourMonth'), {'m': w.when(d, drawn - 1)}), align: TextAlign.center),
      _plain(done ? w.get('gmAllDrawn') : w.fmt('gmDrawn', {'n': drawn, 'm': d.months}), align: TextAlign.center),
      _gap(8),
      _row([
        if (!done) InkWord(w.get(drawn == 0 ? 'gmDrawFirst' : 'gmDrawNext'), on: true, patch: _honey, onTap: next) else InkWord(w.get('gmReady'), on: true, patch: _honey, onTap: () => _open(d)),
        // once papers are out the order stands: nobody draws again until it suits them
        if (drawn == 0) _quiet(w.get('gmPrev'), () => _go(GamiyaPageOf.order)),
      ]),
    ];
  }

  List<Widget> _arrange(Gamiya d) => [
        _title(w.get('gmArrange')),
        _label(w.get(w.per(d, 'gmArrangeHow'))),
        _gap(8),
        _leaf(d, -99, marked: {if (_picked != null) _picked!}, onRow: (i) {
          HapticFeedback.selectionClick();
          final p = _picked;
          if (p == null) return setState(() => _picked = i);
          setState(() => _picked = null);
          if (p == i) return;
          _draft(d.copyWith(seats: [for (final s in d.seats) s.turn == p ? s.copyWith(turn: i, first: i) : s.turn == i ? s.copyWith(turn: p, first: p) : s]));
        }),
        _gap(12),
        _row([InkWord(w.get('gmReady'), on: true, patch: _honey, onTap: () => _open(d)), _quiet(w.get('gmPrev'), () => _go(GamiyaPageOf.order))]),
      ];

  Widget _leaf(Gamiya g, int now, {Set<int> marked = const {}, ValueChanged<int>? onRow, bool Function(int)? ticks}) =>
      GamiyaLeaf(g, now: now, title: g.name, side: w.fmt('gmShareOf', {'m': w.money(g.share, g.unit)}), month: (i) => w.when(g, i), thisMonth: w.get(w.per(g, 'gmThis')), yours: w.get('gmYours'), marked: marked, onRow: onRow, ticks: ticks, says: ticks == null ? null : (i) => g.isHanded(i) ? w.get('gmHandedShort') : '');

  // --------------------------------------------------------------- its book

  List<Widget> _month(Gamiya g, DateTime now, List<Gamiya> all) {
    final at = g.at(now), on = at >= 0 && at < g.months, l10n = w.l10n;
    final turn = on ? g.turn(at) : const <GamiyaSeat>[], mineNow = turn.any((s) => s.me);
    final wide = MediaQuery.textScalerOf(context).scale(10) <= 12.5;
    // those whose ticks are ours to write: everyone's for the keeper, or only mine
    final seen = g.iKeep ? g.seats : g.mine;
    Widget names(int i, List<GamiyaSeat> who) => LayoutBuilder(
          builder: (context, box) => Wrap(spacing: 8, children: [
            for (final s in who)
              SizedBox(
                width: wide ? (box.maxWidth - 8) / 2 : box.maxWidth,
                child: _check(s.name, g.hasPaid(i, s.id), () => _book.pay(g.id, i, s.id, !g.hasPaid(i, s.id)), trailing: Loaf(s.quarters, size: 15), note: !g.hasPaid(i, s.id) && g.dueOn(i, s.id) != g.dueOn(i) ? w.day(g.dueOn(i, s.id)) : null, size: 20),
              ),
          ]),
        );
    final later = g.mine.any((s) => g.canSwap(s, now).isNotEmpty), two = g.iKeep && g.seats.any((s) => g.canSwap(s, now, any: true).isNotEmpty);
    return [
      if (all.length > 1) Wrap(spacing: 10, children: [for (final x in all) InkWord(x.name, small: true, on: x.id == g.id, patch: _honey, onTap: () => ref.read(gamiyaViewProvider.notifier).state = GamiyaView(id: x.id))]),
      _leaf(g, at, onRow: (i) {
        HapticFeedback.lightImpact();
        if (!g.isHanded(i)) PaperSounds.play(PaperSound.check);
        _book.hand(g.id, i, !g.isHanded(i));
      }, ticks: (i) => i <= at),
      _gap(12),
      if (at < 0) _says(w.fmt('gmBegins', {'d': w.day(g.dueOn(0))})),
      if (g.over) _says(w.get('gmOver')),
      if (on) ...[
        if (mineNow) Padding(padding: const EdgeInsets.only(bottom: 4), child: _says(w.get(w.per(g, 'gmBless')))),
        if (!g.iKeep)
          for (final s in g.mine)
            Row(children: [
              const SizedBox(width: 6),
              Loaf(s.quarters, size: 24),
              const SizedBox(width: 10),
              Expanded(child: Text(g.hasPaid(at, s.id) ? w.get('gmMineDone') : w.fmt(g.every == GamiyaEvery.day && g.dueOn(at, s.id) == g.dueOn(at) ? 'gmMine_day' : 'gmMine', {'d': w.day(g.dueOn(at, s.id))}), style: noteHand(context, size: 20, color: context.myInk))),
              Semantics(
                checked: g.hasPaid(at, s.id),
                child: InkWord(w.get('gmPaid'), small: true, on: g.hasPaid(at, s.id), patch: _green, onTap: () {
                  HapticFeedback.lightImpact();
                  if (!g.hasPaid(at, s.id)) PaperSounds.play(PaperSound.check);
                  _book.pay(g.id, at, s.id, !g.hasPaid(at, s.id));
                }),
              ),
            ])
        else ...[
          _title(w.fmt(w.per(g, 'gmWho'), {'m': w.when(g, at)})),
          names(at, g.seats),
          _gap(4),
          _label(w.fmt(g.every == GamiyaEvery.day ? 'gmCount_day' : 'gmCount', {'n': g.paidCount(at), 'm': g.seats.length, 'd': w.day(g.dueOn(at))})),
        ],
        if (g.iKeep || mineNow) _check(mineNow ? w.get('gmGotMine') : w.fmt('gmGot', {'n': w.names(turn)}), g.isHanded(at), () => _book.hand(g.id, at, !g.isHanded(at))),
      ],
      // a month gone by isn't forgotten while someone's share is still to come
      for (var i = 0; i < math.min(at, g.months); i++)
        if (seen.any((s) => !g.hasPaid(i, s.id))) ...[
          _gap(8),
          _label(w.fmt('gmOld', {'m': w.when(g, i)})),
          names(i, [for (final s in seen) if (!g.hasPaid(i, s.id)) s]),
        ],
      if (g.deal.isNotEmpty) ...[
        _gap(12),
        SketchBorder(
          color: context.pencil,
          seed: 31,
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [_plain(w.get('gmDealt')), Text(g.deal, style: noteHand(context, size: 20, color: context.myInk))]),
        ),
      ],
      _gap(8),
      Wrap(spacing: 14, children: [
        if (two) _quiet(w.get('gmSwapTwo'), () => _go(GamiyaPageOf.swap), small: true) else if (later) _quiet(w.get('gmEarlier'), () => _go(GamiyaPageOf.swap), small: true),
        if (on && (g.iKeep ? g.owing(at).isNotEmpty : g.mine.any((s) => !g.hasPaid(at, s.id)))) _quiet(w.get(g.iKeep ? 'gmHardKeeper' : 'gmHard'), () => _go(GamiyaPageOf.hard), small: true),
        _quiet(w.get('gmSendBook'), () => _send(_asText(g)), small: true),
        _quiet(w.get('gmAnother'), _start, small: true),
        _quiet(w.get('gmRub'), () {
          PaperSounds.play(PaperSound.crinkle);
          offerUndo(ScaffoldMessenger.of(context), l10n, g.name, _book.remove(g.id));
        }, small: true),
      ]),
    ];
  }

  /// The turns as a message, for whoever they choose to send it to.
  String _asText(Gamiya g) => [
        g.name,
        w.fmt('gmShareOf', {'m': w.money(g.share, g.unit)}),
        w.fmt(w.per(g, 'gmDueEach'), {'n': g.every == GamiyaEvery.week ? DateFormat.EEEE(w.lang).format(g.start) : g.day}),
        '',
        for (var i = 0; i < g.months; i++) '${w.when(g, i)}: ${[for (final s in g.turn(i)) s.quarters == 4 ? s.name : '${s.name} (${w.get('gmShare_${s.quarters}')})'].join(w.l10n.isRtl ? '، ' : ', ')}',
      ].join('\n');

  // ---------------------------------------------------------- changing turns

  List<Widget> _swap(Gamiya g, DateTime now) {
    final mine = [for (final s in g.mine) if (g.canSwap(s, now).isNotEmpty) s], any = g.iKeep;
    final from = any ? [for (final s in g.seats) if (g.canSwap(s, now, any: true).isNotEmpty) s] : mine;
    final a = g.seat(_a ?? '') ?? (any ? null : mine.firstOrNull), b = g.seat(_b ?? '');
    String at(GamiyaSeat s, int turn) => w.fmt('gmIn', {'n': s.name, 'm': w.when(g, turn)});
    return [
      _title(w.get(any ? 'gmSwapTwo' : 'gmEarlier')),
      if (any || from.length > 1) ...[
        _label(w.get('gmSwapWho')),
        Wrap(spacing: 10, children: [for (final s in from) InkWord(at(s, s.turn), small: true, on: a?.id == s.id, patch: _honey, onTap: () => setState(() {
          _a = s.id;
          _b = null;
        }))]),
        _gap(6),
      ],
      if (a != null) ...[
        _label(w.get(a.me ? 'gmSwapHow' : 'gmSwapWith')),
        Wrap(spacing: 10, children: [for (final s in g.canSwap(a, now, any: any)) InkWord(at(s, s.turn), small: true, on: b?.id == s.id, patch: _green, onTap: () => setState(() => _b = s.id))]),
      ],
      if (a != null && b != null) ...[
        _gap(12),
        StickyNote(
          color: const Color(0xFFCFE0EC),
          angle: 0.008,
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
          child: SizedBox(
            width: double.infinity,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(w.get('gmSwapIf'), style: noteAct(context, size: 16, strong: false)),
              Text('${at(a, b.turn)}\n${at(b, a.turn)}', style: noteHand(context, size: 23, color: noteNavy)),
            ]),
          ),
        ),
        _gap(10),
        if (a.me) _says(w.get('gmSwapKind')),
        _gap(6),
      ],
      _row([
        if (a != null && b != null) ...[
          if (a.me) InkWord(w.get('gmAsk'), patch: _honey, onTap: () => _send(w.fmt('gmAskMsg', {'b': b.name, 'g': g.name, 'x': w.when(g, b.turn), 'y': w.when(g, a.turn)}))),
          InkWord(w.get('gmAgreed'), on: true, patch: _green, onTap: () {
            HapticFeedback.mediumImpact();
            PaperSounds.play(PaperSound.check);
            final undo = _book.swap(g.id, a.id, b.id);
            offerUndo(ScaffoldMessenger.of(context), w.l10n, w.get('gmSwapped'), undo);
            _close();
          }),
        ],
        _quiet(w.get('gmStay'), _close),
      ]),
    ];
  }

  // --------------------------------------------------------- a few more days

  List<Widget> _hard(Gamiya g, DateTime now) {
    final at = g.at(now).clamp(0, g.months - 1), next = at + 1 < g.months && g.mine.every((s) => g.hasPaid(at, s.id)) && !g.iKeep ? at + 1 : at;
    final from = g.iKeep ? g.owing(at) : [for (final s in g.mine) if (!g.hasPaid(next, s.id)) s];
    final s = g.seat(_who ?? '') ?? (from.length == 1 || !g.iKeep ? from.firstOrNull : null), keeper = g.seat(g.keeper);
    if (from.isEmpty) return [_says(w.get('gmMineDone')), _row([_quiet(w.get('gmPrev'), _close)])];
    final due = g.dueOn(next), today = DateTime(now.year, now.month, now.day), first = due.isAfter(today) ? due : today;
    final to = _to ?? (s != null && g.dueOn(next, s.id).isAfter(first) ? g.dueOn(next, s.id) : DateTime(first.year, first.month, first.day + switch (g.every) { GamiyaEvery.month => 7, GamiyaEvery.week => 3, GamiyaEvery.day => 1 }));
    return [
      _title(g.iKeep || keeper == null ? w.get('gmHardWho') : w.fmt('gmOnlyTo', {'n': keeper.name})),
      if (!g.iKeep) _label(w.get('gmOnlyToHow')),
      if (g.iKeep || from.length > 1) Wrap(spacing: 10, children: [for (final x in from) InkWord(x.name, small: true, on: s?.id == x.id, patch: _rose, onTap: () => setState(() => _who = x.id))]),
      if (!g.iKeep) Wrap(spacing: 10, children: [InkWord(w.get('gmDays'), small: true, on: !_talk, patch: _rose, onTap: () => setState(() => _talk = false)), InkWord(w.get('gmTalk'), small: true, on: _talk, patch: _rose, onTap: () => setState(() => _talk = true))]),
      _gap(6),
      if (s != null && !_talk) ...[
        _label(w.get(g.iKeep ? 'gmHardDayKeeper' : 'gmHardDay')),
        Row(children: [
          Flexible(
            child: _steps(w.day(to), less: w.get('gmEarlierDay'), more: w.get('gmLaterDay'), onLess: to.isAfter(DateTime(first.year, first.month, first.day + 1)) ? () => setState(() => _to = DateTime(to.year, to.month, to.day - 1)) : null, onMore: () => setState(() => _to = DateTime(to.year, to.month, to.day + 1))),
          ),
        ]),
        const Padding(padding: EdgeInsets.symmetric(horizontal: 6), child: NoteDashes()),
      ],
      _gap(8),
      _row([
        if (s != null)
          InkWord(w.get(g.iKeep ? 'gmWrite' : 'gmSend'), on: true, patch: _honey, onTap: () {
            if (!_talk) _book.postpone(g.id, next, s.id, to);
            if (!g.iKeep && keeper != null) _send(_talk ? w.fmt('gmTalkMsg', {'n': keeper.name, 'g': g.name}) : w.fmt('gmHardMsg', {'n': keeper.name, 'g': g.name, 'd': w.day(to)}));
            _close();
          }),
        _quiet(w.get('gmPrev'), _close),
      ]),
    ];
  }
}

/// A line of writing that keeps its own pen while the page is rebuilt.
class _Field extends StatefulWidget {
  final String text;
  final TextStyle style;
  final InputDecoration decoration;
  final int max, lines;
  final bool number;
  final ValueChanged<String> onChanged;
  const _Field({super.key, required this.text, required this.style, required this.decoration, required this.onChanged, required this.max, this.lines = 1, this.number = false});

  @override
  State<_Field> createState() => _FieldState();
}

class _FieldState extends State<_Field> {
  late final _pen = TextEditingController(text: widget.text);

  @override
  void didUpdateWidget(_Field old) {
    super.didUpdateWidget(old);
    if (widget.text != _pen.text && widget.text != old.text && !widget.number) _pen.text = widget.text;
  }

  @override
  void dispose() {
    _pen.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
        controller: _pen,
        minLines: 1,
        maxLines: widget.lines,
        maxLength: widget.max,
        keyboardType: widget.number ? TextInputType.number : null,
        inputFormatters: [if (widget.number) _Digits()],
        style: widget.style,
        decoration: widget.decoration,
        onChanged: widget.onChanged,
      );
}

/// Digits only, and the Arabic ones written as the same numbers.
class _Digits extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue old, TextEditingValue now) {
    final t = now.text.split('').map((c) {
      final i = '٠١٢٣٤٥٦٧٨٩'.indexOf(c);
      return i >= 0 ? '$i' : c;
    }).join().replaceAll(RegExp('[^0-9]'), '');
    return TextEditingValue(text: t, selection: TextSelection.collapsed(offset: t.length));
  }
}
