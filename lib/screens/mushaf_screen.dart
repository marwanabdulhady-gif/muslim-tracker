import 'package:flutter/material.dart';
import '../widgets/room/room_door.dart' show RoomDoorHome;
import '../data/halaqa.dart';
import '../widgets/quran/halaqa.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../data/quran/quran_text.dart';
import '../data/quran/ribbons.dart';
import '../providers/app_providers.dart' show DailyEntryNotifier, dailyEntryProvider;
import '../l10n/app_localizations.dart';
import '../theme/app_palette.dart';
import '../widgets/journal/doodle_icons.dart';
import '../widgets/journal/sketch.dart';
import '../widgets/room/notebook.dart';

/// The mushaf, page by page as printed (604 pages), to read from in the app.
/// It opens where the reader stopped, or on the page of [surah] and [ayah].
class MushafScreen extends ConsumerStatefulWidget {
  final int? surah, ayah, page;
  final bool halaqa; // opened to read with the world: the halaqa opens with it

  /// Told of each page turned to, instead of moving the reader's own place:
  /// for what is read beside it, like Al-Baqarah at home.
  final ValueChanged<int>? onPage;
  const MushafScreen({super.key, this.surah, this.ayah, this.page, this.halaqa = false, this.onPage});

  static Future<void> open(BuildContext context, {int? surah, int? ayah, int? page, bool halaqa = false, ValueChanged<int>? onPage}) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => MushafScreen(surah: surah, ayah: ayah, page: page, halaqa: halaqa, onPage: onPage)));

  /// Where the reader stopped last time.
  static int get lastPage => (Hive.box('settings').get('mushafPage') as int?) ?? 1;

  /// How long a page is looked at before turning on counts it as read.
  static const readAfter = Duration(seconds: 20);

  @override
  ConsumerState<MushafScreen> createState() => _MushafScreenState();
}

class _MushafScreenState extends ConsumerState<MushafScreen> {
  PageController? _pages;
  int _page = 1;
  HalaqaNotifier? _halaqa; // the last one told, so closing can leave it

  void _sit(int page) => (_halaqa = ref.read(halaqaProvider.notifier))!.on(page);

  void _start(QuranText q) {
    if (_pages != null) return;
    _page = (widget.page ?? (widget.surah != null ? q.pageOf(widget.surah!, widget.ayah ?? 1) : MushafScreen.lastPage)).clamp(1, q.pages.length);
    _pages = PageController(initialPage: _page - 1);
    _day = ref.read(dailyEntryProvider.notifier);
    _since = DateTime.now();
    // sit in the halaqa of this page
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _sit(_page);
      // once the halaqa has been heard from, show it
      if (widget.halaqa) Future.delayed(const Duration(milliseconds: 2600), () => mounted && ref.read(halaqaProvider) != null ? showHalaqa(context) : null);
    });
  }

  DateTime _since = DateTime.now(); // when the page now open was turned to
  DailyEntryNotifier? _day; // kept, so the last page can still count as the mushaf closes

  /// A page read counts once a day toward today's pages, and so toward the
  /// day's portion and the khatma, which are worked out from them.
  void _read(int page) {
    final box = Hive.box('settings');
    final now = DateTime.now();
    final today = '${now.year}-${now.month}-${now.day}';
    final kept = box.get('mushafRead') as Map?;
    final seen = kept?['day'] == today ? (kept!['pages'] as List).cast<int>() : <int>[];
    if (seen.contains(page)) return;
    box.put('mushafRead', {'day': today, 'pages': [...seen, page]});
    _day?.addQuranPage();
  }

  bool get _stayed => DateTime.now().difference(_since) >= MushafScreen.readAfter;

  void _turned(int i) {
    // turning on to the next page after reading this one
    if (i + 1 == _page + 1 && _stayed) _read(_page);
    _since = DateTime.now();
    setState(() => _page = i + 1);
    if (widget.onPage case final tell?) {
      tell(i + 1);
    } else {
      Hive.box('settings').put('mushafPage', i + 1);
    }
    _sit(i + 1);
  }

  void _index(QuranText q) => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (context) => DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.75,
          builder: (context, scroll) => ListView.builder(
            controller: scroll,
            itemCount: 114,
            itemBuilder: (context, i) => ListTile(
              leading: Text(arabicDigits(i + 1), style: TextStyle(fontFamily: 'Amiri Quran', fontSize: 18, color: context.pencil)),
              title: Text('سورة ${q.name(i + 1)}', style: TextStyle(fontFamily: 'Amiri', fontSize: 21, color: context.myInk)),
              trailing: Text('${AppLocalizations.of(context).get('mushafPage')} ${q.pageOf(i + 1)}', style: context.text.labelMedium?.copyWith(color: context.pencil)),
              onTap: () {
                Navigator.pop(context);
                _pages?.jumpToPage(q.pageOf(i + 1) - 1);
              },
            ),
          ),
        ),
      );

  /// The four ribbons: leave one on this page, move it here, go back to one,
  /// or take it off.
  void _ribbons(QuranText q) => showModalBottomSheet<void>(
        context: context,
        builder: (sheet) => Consumer(builder: (sheet, ref, _) {
          final l10n = AppLocalizations.of(sheet);
          final on = ref.watch(ribbonsProvider);
          final n = ref.read(ribbonsProvider.notifier);
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(l10n.get('ribbons'), style: sheet.text.headlineSmall?.copyWith(color: sheet.palette.ink)),
                const SizedBox(height: 2),
                Text(l10n.get('ribbonsLine'), style: sheet.text.bodyMedium?.copyWith(color: sheet.palette.muted)),
                const SizedBox(height: 8),
                for (var c = 0; c < ribbonColors.length; c++)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(children: [
                      const SizedBox(width: 14, height: 40).withRibbon(ribbonColors[c]),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(l10n.get(ribbonNames[c]), style: sheet.text.titleMedium?.copyWith(color: sheet.palette.ink)),
                          Text(
                            on[c] == null
                                ? l10n.get('ribbonFree')
                                : on[c] == _page
                                    ? l10n.get('ribbonHere')
                                    : l10n.fmt('ribbonAt', {'n': arabicDigits(on[c]!), 's': q.name(q.pages[on[c]! - 1].first.surah)}),
                            style: sheet.text.labelMedium?.copyWith(color: sheet.palette.muted),
                          ),
                        ]),
                      ),
                      if (on[c] != null && on[c] != _page)
                        TextButton(
                          onPressed: () {
                            Navigator.pop(sheet);
                            _pages?.jumpToPage(on[c]! - 1);
                          },
                          child: Text(l10n.get('ribbonGo')),
                        ),
                      on[c] == _page
                          ? TextButton(onPressed: () => n.lift(c), child: Text(l10n.get('ribbonLift'), style: TextStyle(color: sheet.palette.muted)))
                          : TextButton(onPressed: () => n.place(c, _page), child: Text(l10n.get(on[c] == null ? 'ribbonPut' : 'ribbonMove'))),
                    ]),
                  ),
              ]),
            ),
          );
        }),
      );

  @override
  void dispose() {
    // the last page, read to its end before closing
    if (_pages != null && DateTime.now().difference(_since) >= MushafScreen.readAfter * 2) _read(_page);
    if (_halaqa?.mounted ?? false) _halaqa!.on(0); // closing the mushaf leaves the halaqa
    _pages?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ref.watch(quranTextProvider).when(
          loading: () => const Scaffold(body: Center(child: CircularProgressIndicator())),
          error: (e, _) => Scaffold(appBar: AppBar(), body: Center(child: Text(l10n.get('mushafFailed')))),
          data: (q) {
            _start(q);
            ref.listen(halaqaProvider.notifier, (_, n) => n.on(_page));
            final first = q.pages[_page - 1].first;
            final ribbons = ref.watch(ribbonsProvider);
            final here = [for (final e in ribbons.entries) if (e.value == _page) e.key]..sort();
            final p = context.palette;
            return Scaffold(
              // the notebook lies open on the desk, as in the room
              backgroundColor: const Color(0xFFC9A57A),
              body: SafeArea(
                bottom: false,
                child: Stack(clipBehavior: Clip.none, children: [
                  Padding(
                  padding: const EdgeInsets.only(top: 60),
                  child: OpenNotebook(
                    tabs: [PageTab('mushaf', l10n.isRtl ? 'المصحف' : 'Mushaf', const Color(0xFFA9CDB6))],
                    open: 'mushaf',
                    onTab: (_) {},
                    onUp: () {},
                    onDown: () {},
                    wide: true,
                    child: Column(children: [
                      Row(children: [
                        IconButton(
                          tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                          icon: Doodle(Icons.arrow_back_rounded, color: p.ink),
                          onPressed: () => Navigator.of(context).maybePop(),
                        ),
                        Expanded(child: Text('سورة ${q.name(first.surah)}', style: context.text.headlineSmall?.copyWith(color: p.ink))),
                        Text('${l10n.get('mushafJuz')} ${arabicDigits(q.juzOf(_page))}', style: context.text.titleMedium?.copyWith(color: p.muted)),
                        IconButton(
                          tooltip: l10n.get('ribbons'),
                          icon: Doodle(ribbons.containsValue(_page) ? Icons.bookmark_rounded : Icons.bookmark_border_rounded, color: p.ink),
                          onPressed: () => _ribbons(q),
                        ),
                        IconButton(tooltip: l10n.get('mushafIndex'), icon: Doodle(Icons.menu_book_rounded, color: p.ink), onPressed: () => _index(q)),
                      ]),
                      Expanded(
                        child: PageView.builder(
                          controller: _pages,
                          itemCount: q.pages.length,
                          onPageChanged: _turned,
                          itemBuilder: (context, i) => _Page(q, i + 1),
                        ),
                      ),
                    ]),
                  ),
                ),
                  // the way back to the room, as on every page of the notebook
                  // on the right, for the thumb, beside the page's own tab rather than over it
                  const Positioned(right: 104, top: 0, child: RoomDoorHome()),
                  // who reads this page with you, on the other side
                  Positioned(left: 14, top: 6, child: HalaqaBadge(page: _page)),
                  // the ribbons left on this page hang over its top edge
                  for (final (k, colour) in here.indexed)
                    Positioned(
                      left: 78 + k * 20.0,
                      top: 50,
                      child: Semantics(
                        button: true,
                        label: '${l10n.get('ribbons')}: ${l10n.get(ribbonNames[colour])}',
                        child: GestureDetector(
                          onTap: () => _ribbons(q),
                          child: const SizedBox(width: 16, height: 66).withRibbon(ribbonColors[colour]),
                        ),
                      ),
                    ),
                ]),
              ),
            );
          },
        );
  }
}

class _Page extends StatelessWidget {
  final QuranText q;
  final int page;
  const _Page(this.q, this.page);

  @override
  Widget build(BuildContext context) {
    final ink = context.myInk;
    final verse = TextStyle(fontFamily: 'Amiri Quran', fontSize: 23, height: 2.1, color: ink);
    final mark = verse.copyWith(color: context.coachInk);
    final parts = <Widget>[];
    for (final r in q.pages[page - 1]) {
      if (r.from == 1) {
        parts.add(Padding(
          padding: const EdgeInsets.only(top: 12, bottom: 6),
          child: SketchBorder(
            color: context.coachInk.withValues(alpha: 0.7),
            fill: const Color(0x14A9CDB6),
            seed: r.surah,
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Text('سورة ${q.name(r.surah)}', textAlign: TextAlign.center, style: context.text.titleLarge?.copyWith(color: context.coachInk)),
          ),
        ));
        // the basmala opens every surah but al-Tawbah; in al-Fatiha it is its first ayah.
        // Tanzil's text has it at the front of the first ayah, so it isn't shown there again.
        if (r.surah != 1 && r.surah != 9) parts.add(Text(q.ayah(1, 1), textAlign: TextAlign.center, style: verse));
      }
      parts.add(Text.rich(
        TextSpan(children: [
          for (var a = r.from; a <= r.to; a++) ...[
            TextSpan(text: a == 1 && r.surah != 1 ? q.ayah(r.surah, a).replaceFirst('${q.ayah(1, 1)} ', '') : q.ayah(r.surah, a)),
            TextSpan(text: ' \uFD3F${arabicDigits(a)}\uFD3E ', style: mark),
          ],
        ]),
        textAlign: TextAlign.justify,
        textDirection: TextDirection.rtl,
        style: verse,
      ));
    }
    return ListView(padding: const EdgeInsets.fromLTRB(4, 4, 4, 24), children: [
        ...parts,
        const SizedBox(height: 12),
        Text(arabicDigits(page), textAlign: TextAlign.center, style: TextStyle(fontFamily: 'Amiri Quran', fontSize: 18, color: context.pencil)),
        if (page == 1) Text(AppLocalizations.of(context).get('mushafSource'), textAlign: TextAlign.center, style: context.text.labelSmall?.copyWith(color: context.pencil)),
      ]);
  }
}
