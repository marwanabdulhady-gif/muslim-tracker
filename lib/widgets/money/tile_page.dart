import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/docs/expenses.dart' show expenseCurrencies, money;
import '../../data/docs/synced_doc.dart' show dayKey;
import '../../data/docs/tile.dart';
import '../../data/revelation.dart' show showsUnreviewed;
import '../../l10n/app_localizations.dart';
import '../../l10n/tile_words.dart';
import '../../logic/prayer_schedule.dart' show timeProvider;
import '../../logic/zakat.dart' show typedAmount;
import '../../providers/app_providers.dart' show currentUserIdProvider;
import '../../providers/companion_provider.dart' show speaksToHerProvider;
import '../../services/phone_lock.dart';
import '../../theme/app_palette.dart';
import '../companion/coach_moment.dart' show bigTitle;
import '../illustrations/base.dart' show strokeP;
import '../illustrations/room.dart' show TileThing, TinKindLook;
import '../revelation/mint_note.dart' show noteHand;
import '../room/notebook.dart' show InkWord, NotebookInk;
import '../settings/worship_tools.dart' show ZakatFrom, ZakatSheet;
import '../ui/motion.dart';
import '../ui/undo.dart';
import 'tile_view.dart';

const _honey = Color(0xFFE9A93C), _green = Color(0xFF6BAA8A), _blue = Color(0xFF6F93B0);

/// Asks the phone's lock, for a name touched on the floor above the page.
final tileAskProvider = StateProvider<void Function(Whose?)?>((ref) => null);

/// What is written under the open floor: a tin of one's own and one for the
/// house, behind the phone's own lock, every amount rubbed out until a finger
/// rests on it. It only writes down: it moves nothing and advises nothing.
class TilePage extends ConsumerStatefulWidget {
  const TilePage({super.key});

  @override
  ConsumerState<TilePage> createState() => _TilePageState();
}

class _TilePageState extends ConsumerState<TilePage> {
  late final _view = ref.read(tileViewProvider.notifier);
  late final _askNotifier = ref.read(tileAskProvider.notifier);
  late final _lock = ref.read(phoneLockProvider);
  late final AppLifecycleListener _life;
  late TileWords w;
  Timer? _first;
  bool _asking = false, _said = false, _busy = false, _currencies = false;
  Route<void>? _sheet; // the zakat sheet, while it's over the page
  String? _wrong; // what to put right before it can be kept

  // what is being written
  final _a = TextEditingController(), _b = TextEditingController(), _name = TextEditingController(), _pieces = TextEditingController();
  GoldKind _gold = GoldKind.bangle;
  int _karat = 21;
  String _cur = '';
  final _prices = <String, TextEditingController>{};

  @override
  void initState() {
    super.initState();
    _lock.secret(true);
    _life = AppLifecycleListener(onHide: _hide);
    // once the floor has opened
    _first = Timer(const Duration(milliseconds: 1150), () => _ask());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _askNotifier.state = (whose) => _ask(whose);
    });
  }

  @override
  void dispose() {
    _first?.cancel();
    _life.dispose();
    _lock.secret(false);
    for (final c in [_a, _b, _name, _pieces, ..._prices.values]) {
      c.dispose();
    }
    final view = _view, ask = _askNotifier;
    Future(() {
      if (view.mounted) view.state = const TileView();
      if (ask.mounted) ask.state = null;
    });
    super.dispose();
  }

  /// The app went out of sight: shut, unless it's the lock itself that is over it.
  void _hide() {
    if (_asking || !mounted) return;
    // at once, so that nothing of it is seen on coming back
    if (_sheet case final sheet? when sheet.isActive) sheet.navigator?.removeRoute(sheet);
    _sheet = null;
    _view.state = _view.state.shut;
  }

  Future<void> _ask([Whose? then]) async {
    _first?.cancel();
    if (_asking || !mounted || _view.state.open) return;
    _asking = true;
    final said = await _lock.ask(w('ask'));
    _asking = false;
    if (!mounted) return;
    if (said == LockSaid.no) return setState(() => _said = true);
    HapticFeedback.mediumImpact();
    _said = false;
    final tile = ref.read(tileProvider.notifier), v = _view.state.opened(noLock: said == LockSaid.none);
    // what was being written is still there; otherwise the tin that was touched, or the one in use
    _view.state = v.leaf != TileLeaf.which ? v : _begin(v, then);
    tile.sendCopy();
    if (tile.fresh && await tile.bringBack() && mounted) {
      if (_view.state.leaf == TileLeaf.which) _view.state = _begin(_view.state, then);
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(w('copyBack'))));
    }
  }

  TileView _begin(TileView v, Whose? then) {
    final d = ref.read(tileProvider);
    if (then == null && d.empty) return v.to(TileLeaf.which);
    return v.to(TileLeaf.tin, whose: then ?? (d.mine.empty ? Whose.ours : Whose.mine));
  }

  void _go(TileLeaf leaf, {Whose? whose, TinKind? kind, String? item, TileLeaf? from}) {
    HapticFeedback.selectionClick();
    FocusScope.of(context).unfocus();
    setState(() {
      _wrong = null;
      _currencies = false;
    });
    _view.state = _view.state.to(leaf, whose: whose, kind: kind, item: item, from: from);
  }

  // ------------------------------------------------------------- small parts

  Widget _gap(double h) => SizedBox(height: h);
  Widget _big(String s) => Text(s, textAlign: TextAlign.center, style: bigTitle(context, size: 23));
  Widget _plain(String s) => Text(s, textAlign: TextAlign.center, style: context.text.bodyLarge?.copyWith(color: context.pencil, height: 1.45));
  Widget _hand(String s) => Text(s, textAlign: TextAlign.center, style: noteHand(context, size: 21, color: context.coachInk));
  Widget _soft(String s, VoidCallback onTap, {bool small = false, Key? key}) => InkWord(s, key: key, small: small, color: context.pencil, patch: context.pencil.withValues(alpha: 0.5), onTap: onTap);
  Widget _words(List<Widget> words, {double gap = 20}) => Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, spacing: gap, children: words);
  Widget _pick(String s, bool on, VoidCallback onTap) => InkWord(s, small: true, on: on, color: on ? null : context.pencil, patch: on ? _green : context.pencil.withValues(alpha: 0.5), onTap: () {
        HapticFeedback.selectionClick();
        setState(onTap);
      });

  InputDecoration _under(String hint) {
    const side = UnderlineInputBorder(borderSide: BorderSide(color: Color(0x886F93B0), width: 1.4));
    return InputDecoration(
      hintText: hint,
      hintStyle: context.text.bodyLarge?.copyWith(color: context.pencil.withValues(alpha: 0.65)),
      isDense: true,
      filled: false,
      counterText: '',
      contentPadding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
      border: side,
      enabledBorder: side,
      focusedBorder: const UnderlineInputBorder(borderSide: BorderSide(color: _blue, width: 2.2)),
    );
  }

  /// A line to fill in: what it is, the place to write, and its unit.
  Widget _field(String label, TextEditingController c, {String? unit, String hint = '', bool number = true, VoidCallback? onUnit, ValueChanged<String>? onChanged, Key? key}) => Row(children: [
        Expanded(flex: 5, child: Text(label, style: context.text.bodyLarge?.copyWith(color: context.pencil))),
        const SizedBox(width: 8),
        Expanded(
          flex: unit == null ? 6 : 4,
          child: Semantics(
            label: label,
            child: TextField(
              key: key,
              controller: c,
              maxLength: number ? 14 : 30,
              textAlign: TextAlign.center,
              keyboardType: number ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text,
              // what is written here is nobody's to learn from
              autocorrect: !number,
              enableSuggestions: false,
              enableIMEPersonalizedLearning: false,
              inputFormatters: [if (number) const _Digits()],
              style: number ? context.text.titleLarge?.copyWith(color: context.myInk, fontWeight: FontWeight.w800, height: 1.25) : noteHand(context, size: 20, color: context.myInk).copyWith(height: 1.25),
              decoration: _under(hint),
              onChanged: (t) {
                onChanged?.call(t);
                setState(() => _wrong = null);
              },
            ),
          ),
        ),
        if (unit != null)
          SizedBox(
            width: 68,
            child: onUnit == null
                ? Padding(padding: const EdgeInsetsDirectional.only(start: 8), child: Text(unit, style: context.text.bodyMedium?.copyWith(color: context.pencil)))
                : FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: _soft(unit, onUnit, small: true)),
          ),
      ]);

  Widget _choice(String label, List<Widget> words) => Row(children: [
        Text(label, style: context.text.bodyLarge?.copyWith(color: context.pencil)),
        Expanded(child: Align(alignment: AlignmentDirectional.centerEnd, child: FittedBox(fit: BoxFit.scaleDown, child: Row(mainAxisSize: MainAxisSize.min, children: words)))),
      ]);

  Widget _whose(TileView v) => _words([
        for (final x in Whose.values)
          InkWord(w(x.name), on: v.whose == x, color: v.whose == x ? null : context.pencil, patch: v.whose == x ? (x == Whose.mine ? _honey : _blue) : context.pencil.withValues(alpha: 0.5), onTap: () {
            if (v.whose != x) _go(TileLeaf.tin, whose: x);
          }),
      ]);

  /// An amount: rubbed out, or for as long as the finger rests, itself.
  Widget _amount(String text, bool seen, {bool strong = false, int seed = 3}) => AnimatedSwitcher(
        duration: const Duration(milliseconds: 140),
        layoutBuilder: (now, old) => Stack(alignment: AlignmentDirectional.centerEnd, children: [...old, if (now != null) now]),
        child: seen
            ? ConstrainedBox(
                key: const ValueKey('seen'),
                constraints: const BoxConstraints(maxWidth: 150),
                child: FittedBox(fit: BoxFit.scaleDown, child: Text(text, maxLines: 1, style: (strong ? context.text.titleLarge : context.text.titleMedium)?.copyWith(color: strong ? context.coachInk : context.myInk, fontWeight: FontWeight.w800))),
              )
            : Semantics(key: const ValueKey('hidden'), label: w('hidden'), child: CustomPaint(size: Size(strong ? 92 : 78, 20), painter: _Rubbed(seed))),
      );

  Widget _line({Widget? picture, required String name, required String about, required Widget end, VoidCallback? onTap, Key? key}) {
    final body = Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(children: [
          if (picture != null) ...[picture, const SizedBox(width: 12)],
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: noteHand(context, size: picture == null ? 21 : 20, color: context.myInk).copyWith(height: 1.25)),
              Text(about, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.text.bodyMedium?.copyWith(color: context.pencil, height: 1.3)),
            ]),
          ),
          const SizedBox(width: 8),
          end,
        ]),
      ),
    );
    return onTap == null ? body : Semantics(button: true, key: key, child: TapScale(scale: 0.98, onTap: onTap, child: body));
  }

  String _worth(Map<String, double> sums) => sums.isEmpty ? w('noPrice') : w.sums(sums);

  // ------------------------------------------------------------------- leaves

  List<Widget> _shut() => [
        _gap(8),
        Semantics(
          button: true,
          label: '${w('open')} ${w('openOr')}',
          excludeSemantics: true,
          onTap: _ask,
          child: TapScale(
            onTap: _ask,
            child: Column(children: [
              _big(w('open')),
              _gap(10),
              CustomPaint(size: const Size(74, 86), painter: _Finger(context.coachInk)),
              _gap(6),
              _plain(w(_said ? 'not' : 'openOr')),
            ]),
          ),
        ),
        _gap(12),
        _plain(w('about')),
        _gap(12),
        _hand(w('saying')),
      ];

  List<Widget> _which() => [
        _gap(14),
        _big(w('which')),
        _gap(8),
        _words([
          InkWord(w('mine'), patch: _honey, onTap: () => _go(TileLeaf.tin, whose: Whose.mine)),
          InkWord(w('ours'), patch: _blue, onTap: () => _go(TileLeaf.tin, whose: Whose.ours)),
        ]),
        _gap(8),
        _plain(w('whichAbout')),
        if (_view.state.noLock) ...[_gap(10), _plain(w('noLock'))],
      ];

  /// For as long as the finger rests on what [child] shows.
  Widget _holds(Widget child) => RawGestureDetector(
        behavior: HitTestBehavior.translucent,
        gestures: {
          LongPressGestureRecognizer: GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
            () => LongPressGestureRecognizer(duration: const Duration(milliseconds: 260)),
            (r) => r
              ..onLongPressStart = ((_) => _peek(true))
              ..onLongPressEnd = ((_) => _peek(false))
              ..onLongPressCancel = (() => _peek(false)),
          ),
        },
        child: child,
      );

  void _peek(bool on) {
    if (!mounted || _view.state.peek == on) return;
    if (on) HapticFeedback.lightImpact();
    _view.state = _view.state.peeks(on);
  }

  List<Widget> _tin(TileView v, TileDoc doc, DateTime now) {
    final t = doc.of(v.whose), seen = v.peek, ours = v.whose == Whose.ours;
    if (t.empty) {
      return [
        _whose(v),
        _gap(8),
        _plain(w('emptyMine')),
        _gap(4),
        _words([
          for (final k in TinKind.values)
            Semantics(
              button: true,
              label: w.kind(k),
              excludeSemantics: true,
              child: TapScale(
                onTap: () => _write(k),
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [CustomPaint(size: const Size(67, 56), painter: TileThing(TinKindLook.values[k.index])), Text(w.kind(k), style: noteHand(context, size: 20, color: context.myInk))]),
                ),
              ),
            ),
        ], gap: 14),
        if (ours) ...[_gap(8), _plain(w('oursWaits'))],
        if (!ours) ...[_gap(8), _where(doc)],
      ];
    }
    final asOf = t.asOf;
    return [
      _whose(v),
      _holds(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final k in TinKind.values)
          if (t.of(k) case final items when items.isNotEmpty)
            _line(
              key: ValueKey('kind ${k.name}'),
              picture: CustomPaint(size: const Size(52, 43), painter: TileThing(TinKindLook.values[k.index])),
              name: w.kind(k),
              about: w.line(k, items, seen: seen),
              end: _amount(_worth(t.total(k)), seen, seed: k.index * 2 + 3),
              onTap: () => _go(TileLeaf.kind, kind: k),
            ),
        _gap(3),
        Container(height: 1.2, color: const Color(0x336F6353)),
        _line(
          name: w('all'),
          about: [if (asOf.isNotEmpty) w('asOf', {'d': w.day(asOf, now)}), if (t.unpriced()) w('someNoPrice')].join(w.ar ? '، ' : ', '),
          end: _amount(_worth(t.total()), seen, strong: true, seed: 8),
        ),
      ])),
      _gap(2),
      _words([
        if (!seen) InkWord(w('put'), key: const ValueKey('put'), on: true, patch: _honey, onTap: () => _write(v.kind)),
        // held here too; and for who can't hold, a tap shows it for a while
        _holds(Semantics(
          button: true,
          label: w(seen ? 'letGo' : 'hold'),
          excludeSemantics: true,
          onTap: () => _peek(!_view.state.peek),
          child: IgnorePointer(ignoring: false, child: InkWord(w(seen ? 'letGo' : 'hold'), on: seen, color: seen ? null : context.pencil, patch: seen ? _green : context.pencil.withValues(alpha: 0.5), onTap: () {})),
        )),
      ]),
      if (!seen) ...[
        _words([
          if (t.of(TinKind.gold).isNotEmpty || t.of(TinKind.shares).isNotEmpty) _soft(w('prices'), _openPrices, small: true),
          if (!ours && showsUnreviewed && (t.of(TinKind.cash).isNotEmpty || t.of(TinKind.gold).isNotEmpty)) _soft(w('zakat'), () => _zakat(t), small: true),
          if (ours) _soft(w('lid'), () {
            _name.text = t.label;
            _go(TileLeaf.lid);
          }, small: true),
        ]),
        _gap(4),
        ours ? _plain(w('oursWaits')) : _where(doc),
        if (v.noLock) ...[_gap(6), _plain(w('noLock'))],
      ],
    ];
  }

  /// Where this is written down, and the way to a copy of it.
  Widget _where(TileDoc doc) => ref.watch(currentUserIdProvider) == 'guest'
      ? _plain(w('onPhone'))
      : Center(child: _soft(doc.copy ? w(doc.waits ? 'copyWaits' : 'inAccount') : w('onPhone'), () => _go(TileLeaf.copy), small: true, key: const ValueKey('where')));

  List<Widget> _kind(TileView v, Tin t, DateTime now) {
    final items = t.of(v.kind);
    return [
      _big(w.kind(v.kind)),
      _holds(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final (n, i) in items.indexed)
          _line(
            key: ValueKey('item ${i.id}'),
            name: w.name(i),
            about: [
              if (v.peek && i.kind == TinKind.gold) '${money(i.grams)} ${w('gram')} ${i.karat}',
              if (v.peek && i.kind == TinKind.shares) w.counted('share', i.count),
              if (!v.peek || i.kind == TinKind.cash) w('written', {'d': w.day(i.day, now)}),
            ].join(),
            end: _amount(t.worth(i) == null ? w('noPrice') : w.sum(t.worth(i)!.amount, t.worth(i)!.cur), v.peek, seed: n + 4),
            onTap: () => _write(i.kind, item: i),
          ),
      ])),
      _gap(2),
      _plain(w('list')),
      _gap(4),
      _words([
        InkWord(w('put'), on: true, patch: _honey, onTap: () => _write(v.kind, from: TileLeaf.kind)),
        _soft(w('back'), () => _go(TileLeaf.tin)),
      ]),
    ];
  }

  // ------------------------------------------------------------- writing it in

  static String _typed(double n) => n == 0 ? '' : money(n).replaceAll(',', '');

  void _write(TinKind kind, {TinItem? item, TileLeaf? from}) {
    final t = ref.read(tileProvider).of(_view.state.whose);
    for (final c in [_a, _b, _name, _pieces]) {
      c.clear();
    }
    _gold = item?.gold ?? GoldKind.bangle;
    _karat = item?.karat ?? 21;
    _cur = item == null || item.kind == TinKind.gold ? ref.read(tileCurrencyProvider) : item.cur;
    if (item != null) {
      _name.text = item.name;
      switch (kind) {
        case TinKind.cash:
          _a.text = _typed(item.amount);
        case TinKind.gold:
          _a.text = _typed(item.grams);
          _pieces.text = '${item.pieces}';
        case TinKind.shares:
          _a.text = _typed(item.count);
          _b.text = _typed(item.price);
      }
    }
    if (kind == TinKind.gold) _gramOf(t);
    _go(TileLeaf.put, kind: kind, item: item?.id, from: item != null ? TileLeaf.kind : from);
  }

  void _gramOf(Tin t) {
    final g = t.grams[_karat];
    _b.text = g == null ? '' : _typed(g.price);
    if (g != null) _cur = g.cur;
  }

  /// What is written, or null with [_wrong] saying what is missing.
  (TinItem, GramPrice?)? _read(TileView v, Tin t, DateTime now) {
    final a = typedAmount(_a.text), b = typedAmount(_b.text), p = typedAmount(_pieces.text), was = t.items.where((i) => i.id == v.item).firstOrNull, today = dayKey(now);
    if (a == null || b == null || p == null) {
      _wrong = w('badNumber');
      return null;
    }
    if (a <= 0) {
      _wrong = w(switch (v.kind) { TinKind.cash => 'needAmount', TinKind.gold => 'needWeight', TinKind.shares => 'needCount' });
      return null;
    }
    final samePrice = was != null && was.price == b && was.cur == _cur;
    final item = TinItem(
      id: was?.id ?? TileNotifier.newId(),
      kind: v.kind,
      name: v.kind == TinKind.gold ? '' : _name.text.trim(),
      amount: v.kind == TinKind.cash ? a : 0,
      gold: _gold,
      grams: v.kind == TinKind.gold ? a : 0,
      karat: _karat,
      count: v.kind == TinKind.shares ? a : math.max(1, p),
      price: v.kind == TinKind.shares ? b : 0,
      priced: v.kind == TinKind.shares && b > 0 ? (samePrice ? was.priced : today) : '',
      cur: _cur,
      day: was?.day ?? today,
    );
    final had = t.grams[_karat];
    final gram = v.kind != TinKind.gold || b <= 0 || (had != null && had.price == b && had.cur == _cur) ? null : GramPrice(b, today, _cur);
    return (item, gram);
  }

  void _save(TileView v, Tin t, DateTime now) {
    final r = _read(v, t, now);
    if (r == null) return setState(() {});
    ref.read(tileProvider.notifier).put(v.whose, r.$1, gram: r.$2);
    HapticFeedback.mediumImpact();
    FocusScope.of(context).unfocus();
    _view.state = v.item == null ? v.put(v.kind) : v.to(v.from);
  }

  void _takeOut(TileView v, Tin t) {
    final undo = ref.read(tileProvider.notifier).remove(v.whose, v.item!);
    offerUndo(ScaffoldMessenger.of(context), AppLocalizations.of(context), w('gone'), undo);
    _go(ref.read(tileProvider).of(v.whose).of(v.kind).isEmpty ? TileLeaf.tin : TileLeaf.kind);
  }

  Widget _unit() => _currencies
      ? Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: _words([for (final c in expenseCurrencies) _pick(w.l10n.get('cur_$c'), c == _cur, () {
            _cur = c;
            _currencies = false;
          })], gap: 4),
        )
      : const SizedBox.shrink();

  List<Widget> _put(TileView v, Tin t, DateTime now) {
    final a = typedAmount(_a.text) ?? 0, b = typedAmount(_b.text) ?? 0, cur = w.l10n.get('cur_$_cur'), like = t.gramLike(_karat);
    void units() => setState(() => _currencies = !_currencies);
    return [
      _big(w(v.item == null ? 'what' : 'edit')),
      if (v.item == null)
        _words([
          for (final k in TinKind.values)
            InkWord(w.kind(k), on: v.kind == k, color: v.kind == k ? null : context.pencil, patch: v.kind == k ? _honey : context.pencil.withValues(alpha: 0.5), onTap: () {
              if (v.kind != k) _write(k, from: v.from);
            }),
        ]),
      ...switch (v.kind) {
        TinKind.cash => [
            _field(w('howMuch'), _a, unit: cur, onUnit: units, key: const ValueKey('a')),
            _unit(),
            _field(w('where'), _name, number: false, hint: w('whereHint')),
            _words([for (final p in ['home', 'bank']) _pick(w(p), _name.text == w(p), () => _name.text = w(p))], gap: 6),
          ],
        TinKind.gold => [
            _choice(w('type'), [for (final g in GoldKind.values) _pick(w(g.name), _gold == g, () {
              _gold = g;
              _pound(t);
            })]),
            _choice(w('karat'), [for (final k in goldKarats) _pick('$k', _karat == k, () {
              _karat = k;
              _gramOf(t);
            })]),
            _field(w('pieces'), _pieces, hint: '1', unit: '', key: const ValueKey('pieces'), onChanged: (_) => _pound(t)),
            _field(w('weight'), _a, unit: w('gram'), key: const ValueKey('a')),
            _field(w('gramPrice'), _b, unit: cur, onUnit: units, hint: like == null || t.grams[_karat] != null ? '' : money(like.roundToDouble()), key: const ValueKey('b')),
            _unit(),
          ],
        TinKind.shares => [
            _field(w('company'), _name, number: false, hint: w('companyHint')),
            _field(w('count'), _a, unit: '', key: const ValueKey('a')),
            _field(w('sharePrice'), _b, unit: cur, onUnit: units, key: const ValueKey('b')),
            _unit(),
          ],
      },
      _gap(8),
      if (_wrong != null)
        Text(_wrong!, textAlign: TextAlign.center, style: noteHand(context, size: 20, color: const Color(0xFFB8564B)))
      else if (v.kind != TinKind.cash && a > 0 && b > 0)
        _hand(w('worth', {'m': w.sum((a * b * 100).roundToDouble() / 100, _cur)})),
      _gap(2),
      _words([
        InkWord(w(v.item == null ? 'save' : 'keep'), key: const ValueKey('save'), on: true, patch: _honey, onTap: () => _save(v, t, now)),
        if (v.item != null) _soft(w('takeOut'), () => _takeOut(v, t)),
        _soft(w('back'), () => _go(v.from), small: true),
      ]),
    ];
  }

  /// A gold pound is always eight grams of 21: they needn't know it.
  void _pound(Tin t) {
    if (_gold != GoldKind.guinea) return;
    if (_karat != 21) {
      _karat = 21;
      _gramOf(t);
    }
    final n = typedAmount(_pieces.text) ?? 1;
    _a.text = _typed(8 * (n < 1 ? 1 : n));
  }

  // ---------------------------------------------------------------- the prices

  void _openPrices() {
    final t = ref.read(tileProvider).of(_view.state.whose);
    for (final c in _prices.values) {
      c.dispose();
    }
    _prices
      ..clear()
      ..addAll({
        for (final k in goldKarats)
          if (t.of(TinKind.gold).any((i) => i.karat == k)) 'g$k': TextEditingController(text: _typed(t.grams[k]?.price ?? 0)),
        for (final i in t.of(TinKind.shares)) i.id: TextEditingController(text: _typed(i.price)),
      });
    _go(TileLeaf.prices);
  }

  List<Widget> _pricesLeaf(TileView v, Tin t, DateTime now) {
    final cur = ref.watch(tileCurrencyProvider), today = dayKey(now);
    Widget row(String id, String label, String unit, String last) => _prices[id] == null
        ? const SizedBox.shrink()
        : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _field(label, _prices[id]!, unit: w.l10n.get('cur_$unit'), key: ValueKey('price $id')),
            if (last.isNotEmpty) Text(w('last', {'d': w.day(last, now)}), style: context.text.bodySmall?.copyWith(color: context.pencil)),
            _gap(6),
          ]);
    return [
      _big(w('pricesTitle')),
      _gap(4),
      for (final k in goldKarats) row('g$k', w('gramPriceOf', {'k': k}), t.grams[k]?.cur ?? cur, t.grams[k]?.day ?? ''),
      for (final i in t.of(TinKind.shares)) row(i.id, w('sharePriceOf', {'n': w.name(i)}), i.cur, i.priced),
      if (_wrong != null) Text(_wrong!, textAlign: TextAlign.center, style: noteHand(context, size: 20, color: const Color(0xFFB8564B))),
      _words([
        InkWord(w('keep'), key: const ValueKey('keepPrices'), on: true, patch: _honey, onTap: () {
          final typed = {for (final e in _prices.entries) e.key: typedAmount(e.value.text)};
          if (typed.values.contains(null)) return setState(() => _wrong = w('badNumber'));
          ref.read(tileProvider.notifier).price(
                v.whose,
                now: now,
                // what is kept as it is, is today's price too
                grams: {for (final k in goldKarats) if ((typed['g$k'] ?? 0) > 0) k: GramPrice(typed['g$k']!, today, t.grams[k]?.cur ?? cur)},
                shares: {for (final i in t.of(TinKind.shares)) if ((typed[i.id] ?? 0) > 0) i.id: typed[i.id]!},
              );
          _go(TileLeaf.tin);
        }),
        _soft(w('back'), () => _go(TileLeaf.tin)),
      ]),
    ];
  }

  // ------------------------------------------------- the lid, the copy, zakat

  List<Widget> _lidLeaf(TileView v) => [
        _gap(8),
        _big(w('lidTitle')),
        _gap(6),
        TextField(controller: _name, maxLength: 18, textAlign: TextAlign.center, style: noteHand(context, size: 24, color: context.myInk), decoration: _under(w('lidHint'))),
        _gap(10),
        _words([
          InkWord(w('keep'), key: const ValueKey('keepLid'), on: true, patch: _honey, onTap: () {
            ref.read(tileProvider.notifier).label(v.whose, _name.text);
            _go(TileLeaf.tin);
          }),
          _soft(w('back'), () => _go(TileLeaf.tin)),
        ]),
      ];

  Future<void> _copy(Future<void> Function() act) async {
    setState(() {
      _busy = true;
      _wrong = null;
    });
    try {
      await act().timeout(const Duration(seconds: 20));
      if (mounted) _go(TileLeaf.tin);
    } catch (e) {
      debugPrint('tile: $e');
      if (mounted) setState(() => _wrong = w('copyFail'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  List<Widget> _copyLeaf(TileDoc doc) {
    final tile = ref.read(tileProvider.notifier);
    return [
      _gap(4),
      _big(w('copyTitle')),
      _gap(6),
      if (!doc.copy) ...[_plain(w('copyWhy')), _gap(8), _plain(w('copyHow'))] else _plain(w('copyOn')),
      _gap(8),
      if (_wrong != null) Text(_wrong!, textAlign: TextAlign.center, style: noteHand(context, size: 20, color: const Color(0xFFB8564B))),
      if (_busy)
        const Padding(padding: EdgeInsets.all(12), child: Center(child: SizedBox.square(dimension: 24, child: CircularProgressIndicator(strokeWidth: 2.4))))
      else
        _words([
          if (!doc.copy) InkWord(w('copyDo'), key: const ValueKey('copyDo'), on: true, patch: _honey, onTap: () => _copy(tile.keepCopy)) else InkWord(w('copyDrop'), key: const ValueKey('copyDrop'), patch: const Color(0xFFD98A86), onTap: () => _copy(tile.dropCopy)),
          _soft(w(doc.copy ? 'back' : 'copyNo'), () => _go(TileLeaf.tin)),
        ]),
    ];
  }

  /// The zakat sheet that was there before, with what is in the tin already in
  /// it. Shares aren't: how theirs is worked out is not ours to say.
  Future<void> _zakat(Tin t) async {
    final cur = ref.read(tileCurrencyProvider), cash = t.total(TinKind.cash), gold = t.total(TinKind.gold), gram = t.grams[24];
    final from = ZakatFrom(
      cash: cash[cur] ?? 0,
      gold: gold[cur] ?? 0,
      gram: gram != null && gram.cur == cur ? gram.price : 0,
      says: [
        w('zakatFrom'),
        if (t.of(TinKind.shares).isNotEmpty) w('zakatShares'),
        if (t.unpriced(TinKind.gold) || {...cash.keys, ...gold.keys}.any((c) => c != cur)) w('zakatLeft'),
      ],
    );
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (c) {
        _sheet = ModalRoute.of(c);
        return ZakatSheet(from: from);
      },
    );
    _sheet = null;
  }

  @override
  Widget build(BuildContext context) {
    w = TileWords(AppLocalizations.of(context), her: ref.watch(speaksToHerProvider));
    final v = ref.watch(tileViewProvider), doc = ref.watch(tileProvider), now = ref.watch(timeProvider), t = doc.of(v.whose);
    final gone = v.leaf == TileLeaf.put && v.item != null && t.items.every((i) => i.id != v.item) || v.leaf == TileLeaf.kind && t.of(v.kind).isEmpty;
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 2, 10, 20),
      child: Column(
        key: ValueKey((v.open, v.leaf)),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: !v.open
            ? _shut()
            : gone
                ? _tin(v, doc, now)
                : switch (v.leaf) {
                    TileLeaf.which => _which(),
                    TileLeaf.tin => _tin(v, doc, now),
                    TileLeaf.kind => _kind(v, t, now),
                    TileLeaf.put => _put(v, t, now),
                    TileLeaf.prices => _pricesLeaf(v, t, now),
                    TileLeaf.copy => _copyLeaf(doc),
                    TileLeaf.lid => _lidLeaf(v),
                  },
      ),
    );
  }
}

/// Numbers only, and the Arabic ones written as the same numbers.
class _Digits extends TextInputFormatter {
  const _Digits();
  @override
  TextEditingValue formatEditUpdate(TextEditingValue old, TextEditingValue now) {
    final t = now.text.split('').map((c) {
      final i = '٠١٢٣٤٥٦٧٨٩'.indexOf(c), j = '۰۱۲۳۴۵۶۷۸۹'.indexOf(c);
      return i >= 0 ? '$i' : j >= 0 ? '$j' : c == '٫' ? '.' : c;
    }).join().replaceAll(RegExp('[^0-9.]'), '');
    if (t == now.text) return now;
    return TextEditingValue(text: t, selection: TextSelection.collapsed(offset: math.min(t.length, math.max(0, now.selection.baseOffset - (now.text.length - t.length)))));
  }
}

/// A number gone over with a pencil until the finger asks for it.
class _Rubbed extends CustomPainter {
  final int seed;
  const _Rubbed(this.seed);

  @override
  void paint(Canvas canvas, Size s) {
    final p = Path()..moveTo(2, s.height * 0.6);
    for (var i = 0; i < 15; i++) {
      final x = 3 + i * (s.width - 6) / 14;
      p.lineTo(x + math.sin(i * 2.3 + seed) * 1.6, i.isEven ? 3 + math.sin(i * 1.7) * 1.8 : s.height - 3 + math.cos(i * 1.3 + seed) * 1.8);
    }
    canvas.drawPath(p, strokeP(const Color(0x996F6353), 2.6));
  }

  @override
  bool shouldRepaint(_Rubbed old) => old.seed != seed;
}

class _Finger extends CustomPainter {
  final Color ink;
  const _Finger(this.ink);

  @override
  void paint(Canvas canvas, Size s) {
    final m = Offset(s.width / 2, s.height * 0.5), pen = strokeP(ink, 2.9);
    for (var i = 0; i < 5; i++) {
      final w = 11.0 + i * 13.5, h = 15.0 + i * 15.5, r = Rect.fromCenter(center: m + Offset(0, 9.0 - i * 1.4), width: w, height: h);
      canvas.drawArc(r, math.pi * (0.94 - i * 0.03), math.pi * (1.1 + i * 0.03), false, pen);
      if (i.isEven) canvas.drawArc(r, 0.3, math.pi * 0.42, false, pen);
      if (i.isOdd) canvas.drawArc(r, math.pi * 0.52, math.pi * 0.28, false, pen);
    }
  }

  @override
  bool shouldRepaint(_Finger old) => old.ink != ink;
}
