import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../data/docs/relatives.dart';
import '../data/docs/synced_doc.dart' show dayKey;
import '../data/ideas.dart';
import '../l10n/app_localizations.dart';
import '../logic/family_look.dart';
import '../providers/app_providers.dart';
import '../providers/companion_provider.dart';
import '../widgets/companion/companion_card.dart' show openToday;
import '../services/paper_sounds.dart';
import '../theme/app_palette.dart';
import '../theme/app_tokens.dart';
import '../widgets/companion/coach_moment.dart';
import '../widgets/family/meetings_widgets.dart';
import '../widgets/family/person_picture.dart';
import '../widgets/illustrations/coach_scenes.dart';
import '../widgets/journal/cover.dart';
import '../widgets/journal/decor.dart' show StickyNote, NoteEdge;
import '../widgets/journal/paper.dart';
import '../widgets/journal/sketch.dart';
import '../widgets/sky/page_air.dart';
import '../widgets/ui/motion.dart';

/// How far into today's cards the user is.
final ideaAtProvider = StateNotifierProvider.family<IdeaAt, int, String>((ref, day) => IdeaAt(day));

class IdeaAt extends StateNotifier<int> {
  final String day;
  IdeaAt(this.day) : super(_read(day));

  static int _read(String day) {
    final saved = '${Hive.box('settings').get('ideaAt', defaultValue: '')}'.split('/');
    return saved.length == 2 && saved.first == day ? int.tryParse(saved.last) ?? 0 : 0;
  }

  void next() {
    state++;
    Hive.box('settings').put('ideaAt', '$day/$state');
  }
}

/// Today's ideas, with the relative those about someone are for.
final ideasProvider = Provider<({List<Idea> cards, Relative? who})>((ref) {
  final now = DateTime.now();
  final who = ref.watch(relativesProvider).whoToNudge(dayKey(now));
  return (cards: ideasFor(now), who: who);
});

/// Small ideas on cards. One at a time: aside for another, or into the day.
class IdeasScreen extends ConsumerStatefulWidget {
  const IdeasScreen({super.key});

  static Future<void> open(BuildContext context) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const IdeasScreen()));

  @override
  ConsumerState<IdeasScreen> createState() => _IdeasScreenState();
}

class _IdeasScreenState extends ConsumerState<IdeasScreen> with SingleTickerProviderStateMixin {
  late final _fly = AnimationController(vsync: this, duration: const Duration(milliseconds: 260));
  final String _day = dayKey(DateTime.now());
  // reaching someone today changes who the cards are about, but not mid-deck
  late final ({List<Idea> cards, Relative? who}) _deck = ref.read(ideasProvider);
  double _dx = 0, _from = 0, _to = 0;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _fly.addListener(() => setState(() => _dx = _from + (_to - _from) * Curves.easeOut.transform(_fly.value)));
  }

  @override
  void dispose() {
    _fly.dispose();
    super.dispose();
  }

  Future<void> _glide(double to) async {
    _from = _dx;
    _to = to;
    await _fly.forward(from: 0);
  }

  /// The card leaves to the side; liked, it goes into the day.
  Future<void> _answer(Idea idea, String text, {required bool liked, double side = 1}) async {
    if (_busy) return;
    _busy = true;
    HapticFeedback.selectionClick();
    final l10n = AppLocalizations.of(context);
    if (liked) {
      switch (idea.kind) {
        case IdeaKind.todo:
        case IdeaKind.person when _deck.who == null:
          openToday(ref);
          ref.read(dailyEntryProvider.notifier).updateRoleTask(text, false);
        case IdeaKind.person:
          final n = ref.read(relativesProvider.notifier), who = _deck.who!;
          if (!ref.read(relativesProvider).planOn(_day).contains(who.id)) n.togglePlan(_day, who.id);
        case IdeaKind.meet:
          if (!await showMeetingSheet(context, ref, what: '')) {
            if (mounted) await _glide(0);
            _busy = false;
            return;
          }
      }
      if (!mounted) return;
      if (idea.kind != IdeaKind.meet) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(l10n.get('ideaAdded')), duration: const Duration(seconds: 2)));
      }
    }
    PaperSounds.play(PaperSound.page);
    await _glide(side * MediaQuery.sizeOf(context).width * 1.2);
    if (!mounted) return;
    ref.read(ideaAtProvider(_day).notifier).next();
    setState(() => _dx = 0);
    _busy = false;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final her = ref.watch(speaksToHerProvider);
    final lang = ref.watch(localeProvider).languageCode;
    final at = ref.watch(ideaAtProvider(_day));
    final left = _deck.cards.skip(at).toList();

    String words(Idea i) => ideaWords(i, lang, her: her, who: _deck.who?.name);

    return Scaffold(
      backgroundColor: p.paper,
      body: Airy(child: PaperBackground(
        child: SafeArea(
          child: left.isEmpty
              ? Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsetsDirectional.fromSTEB(48, 24, 28, 24),
                    child: CoachMoment(
                      scene: CoachScene.rest,
                      size: 220,
                      title: l10n.get('ideaDone'),
                      line: l10n.get('ideaDoneLine', her: her),
                      button: l10n.get('ideaBack'),
                      onPressed: () => Navigator.of(context).maybePop(),
                    ),
                  ),
                )
              : Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(48, 20, 28, 20),
                  child: Column(children: [
                    Text(l10n.get('ideaToday'), style: bigTitle(context)),
                    const SizedBox(height: 14),
                    Expanded(
                      child: Stack(children: [
                        if (left.length > 1)
                          Positioned.fill(
                            child: Transform.rotate(angle: 0.035, child: _Card(idea: left[1], words: words(left[1]), who: _deck.who, still: true)),
                          ),
                        Positioned.fill(
                          child: GestureDetector(
                            onHorizontalDragUpdate: (d) {
                              if (!_busy) setState(() => _dx += d.delta.dx);
                            },
                            onHorizontalDragEnd: (d) {
                              if (_busy) return;
                              // either way it's only turned over; the button likes it
                              if (_dx.abs() > 90 || d.velocity.pixelsPerSecond.dx.abs() > 700) {
                                _answer(left.first, words(left.first), liked: false, side: _dx.sign);
                              } else {
                                _glide(0);
                              }
                            },
                            child: Transform.translate(
                              offset: Offset(_dx, 0),
                              child: Transform.rotate(angle: _dx / 1400, child: _Card(key: ValueKey(at), idea: left.first, words: words(left.first), who: _deck.who)),
                            ),
                          ),
                        ),
                      ]),
                    ),
                    const SizedBox(height: 20),
                    InkButton(label: l10n.get('ideaYes'), onPressed: () => _answer(left.first, words(left.first), liked: true)),
                    TextButton(
                      onPressed: () => _answer(left.first, words(left.first), liked: false, side: -1),
                      child: Text(l10n.get('ideaNo'), style: context.text.titleSmall?.copyWith(color: p.muted, fontSize: 17)),
                    ),
                  ]),
                ),
        ),
      )),
    );
  }
}

/// One idea in one full colour, with whoever it's about.
class _Card extends ConsumerWidget {
  final Idea idea;
  final String words;
  final Relative? who;
  final bool still;
  const _Card({super.key, required this.idea, required this.words, required this.who, this.still = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final doc = ref.watch(relativesProvider);
    final about = idea.kind == IdeaKind.person ? who : null;
    final ink = about != null ? inkOf(doc, about) : peopleInks[ideas.indexOf(idea) % peopleInks.length];
    final deep = Color.lerp(ink, Colors.black, 0.18)!;
    return SketchBorder(
      color: deep,
      fill: deep,
      width: 2.4,
      seed: 20 + ideas.indexOf(idea),
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 22),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Flexible(
          child: LayoutBuilder(
            builder: (context, box) => TickerMode(
                enabled: !still,
                child: about != null
                    ? PersonPicture(about, ink: ink, size: box.biggest.shortestSide.clamp(60, 300), mood: idea.mood, moves: !still)
                    : CoachPicture(CoachScene.hello, size: box.biggest.shortestSide.clamp(60, 300), doing: idea.mood),
            ),
          ),
        ),
        const SizedBox(height: 22),
        Text(words, textAlign: TextAlign.center, style: bigTitle(context, color: const Color(0xFFFFFBF2), size: 26)),
      ]),
    );
  }
}

/// The way in, on the day's page: today's next card, small.
class IdeaDoor extends ConsumerWidget {
  /// On the notebook's page, which has margins of its own.
  final bool inPage;
  const IdeaDoor({super.key, this.inPage = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final deck = ref.watch(ideasProvider);
    final idea = deck.cards.skip(ref.watch(ideaAtProvider(dayKey(DateTime.now())))).firstOrNull;
    if (idea == null) return const SizedBox.shrink();
    final words = ideaWords(idea, ref.watch(localeProvider).languageCode, her: ref.watch(speaksToHerProvider), who: deck.who?.name);
    if (inPage) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 30, 6),
        child: Semantics(
          button: true,
          child: TapScale(
            onTap: () => IdeasScreen.open(context),
            child: StickyNote(
              color: const Color(0xFFFFF0A6),
              angle: 0.014,
              edge: NoteEdge.spiral,
              curl: true,
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              child: Row(children: [
                TickerMode(enabled: false, child: CoachPicture(CoachScene.hello, size: 52, doing: idea.mood)),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(l10n.get('ideaToday'), style: const TextStyle(fontFamily: 'Aref Ruqaa', fontSize: 18, color: Color(0xFF6A5C38))),
                    Text(words, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Aref Ruqaa', fontSize: 19, height: 1.45, color: Color(0xFF2E2614))),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.page + 24, 22, AppSpace.page, 0),
      child: Semantics(
        button: true,
        child: TapScale(
          onTap: () => IdeasScreen.open(context),
          child: SketchBorder(
            color: p.border,
            fill: p.card,
            seed: 61,
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            child: Row(children: [
              TickerMode(enabled: false, child: CoachPicture(CoachScene.hello, size: 62, doing: idea.mood)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(l10n.get('ideaToday'), style: context.text.labelMedium?.copyWith(color: p.muted)),
                  Text(words, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.text.titleSmall?.copyWith(color: p.ink, fontSize: 17, height: 1.35)),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
