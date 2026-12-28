import '../logic/merged_pages.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../factories/section_factory.dart';
import '../l10n/app_localizations.dart';
import '../providers/app_providers.dart';
import '../services/paper_sounds.dart';
import '../theme/app_palette.dart';
import '../theme/app_tokens.dart';
import '../widgets/illustrations/animated_emoji.dart';
import '../widgets/illustrations/base.dart';
import '../widgets/journal/page_header.dart';
import '../widgets/journal/paper.dart';
import '../widgets/journal/sketch.dart';
import '../widgets/sky/page_air.dart';
import '../widgets/sky/coach_stage.dart';
import '../widgets/sky/page_scene.dart';
import '../widgets/ui/motion.dart';
import '../widgets/ui/paper_motion.dart';
import '../widgets/journal/doodle_icons.dart';

/// One section opened full-page. A notebook-style top bar takes you back to
/// the overview, and tabs (or a swipe) move between sections.
class SectionScreen extends ConsumerStatefulWidget {
  final String initialId;
  const SectionScreen({super.key, required this.initialId});

  @override
  ConsumerState<SectionScreen> createState() => _SectionScreenState();
}

class _SectionScreenState extends ConsumerState<SectionScreen> {
  PageController? _pages;
  final _tabs = ScrollController();
  final _tabKeys = <String, GlobalKey>{};
  String? _current;
  String? _shown; // last tab scrolled into view

  /// Keeps the current section's tab visible in the tab bar.
  void _revealTab(String id) {
    if (_shown == id) return;
    _shown = id;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _tabKeys[id]?.currentContext;
      if (ctx != null) {
        Scrollable.ensureVisible(ctx, alignment: 0.5, duration: AppMotion.medium, curve: AppMotion.emphasized);
      }
    });
  }

  @override
  void dispose() {
    _pages?.dispose();
    _tabs.dispose();
    super.dispose();
  }

  bool _reading = false; // far enough down that the room makes way

  bool _scrolled(ScrollUpdateNotification n) {
    if (n.metrics.axis != Axis.vertical || n.depth != 1) return false;
    // only on pages long enough to stay scrolled once the room is lower
    final reading = n.metrics.pixels > 60 && (_reading || n.metrics.maxScrollExtent > 220);
    if (reading != _reading) setState(() => _reading = reading);
    return false;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? openPart(ref, widget.initialId) : null);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final role = ref.watch(userRoleProvider);
    final data = ref.watch(dailyEntryProvider);
    final defs = SectionFactoryProvider.getFactory(role).sections(context, ref, data);
    if (defs.isEmpty) return const SizedBox();

    _current ??= pageHome(widget.initialId); // a merged page opens on its part
    var index = defs.indexWhere((d) => d.id == _current);
    if (index < 0) index = 0;
    _pages ??= PageController(initialPage: index);
    final cur = defs[index];
    _revealTab(cur.id);

    return QuietPlace(on: const {'prayer', 'quran', 'niyyah', 'hifz'}.contains(cur.id), child: Scaffold(
      backgroundColor: p.paper,
      body: Airy(child: CoachStage(
        page: cur.id,
        unfinished: (cur.progress ?? 1) < 1,
        child: PaperBackground(
        kind: PaperKind.ruled,
        child: Column(
          children: [
            const CoverStrip(),
            // the coach at what the page is about, and the way back
            PageScene(page: cur.id, small: _reading, corner: const _BackToToday()),
            // ---- section tabs
            SizedBox(
              height: 62,
              child: ListView.separated(
                controller: _tabs,
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                itemCount: defs.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, i) {
                  final d = defs[i];
                  final sel = i == index;
                  return TapScale(
                    key: _tabKeys.putIfAbsent(d.id, GlobalKey.new),
                    onTap: () {
                      _pages!.animateToPage(i, duration: AppMotion.slow, curve: AppMotion.emphasized);
                    },
                    child: AnimatedContainer(
                      duration: AppMotion.medium,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: BoxDecoration(
                        color: sel ? d.color.withValues(alpha: 0.16) : p.card,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: sel ? d.color : p.border, width: sel ? 2 : 1),
                      ),
                      child: Row(
                        children: [
                          d.painter != null
                              ? Illustration(painter: d.painter!, color: d.color, size: 34, done: (d.progress ?? 0) >= 1)
                              : AnimatedEmoji(d.emoji ?? '📝', size: 18, motion: EmojiMotion.float),
                          const SizedBox(width: 4),
                          Text(d.title,
                              style: context.text.titleSmall?.copyWith(
                                color: sel ? d.color : p.ink,
                                fontWeight: sel ? FontWeight.w800 : FontWeight.w500,
                              )),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            Container(height: 3, color: cur.color.withValues(alpha: 0.35)),
            // ---- the sections themselves (swipe between them)
            Expanded(
              child: NotificationListener<ScrollUpdateNotification>(
              onNotification: _scrolled,
              child: PageView.builder(
                controller: _pages,
                itemCount: defs.length,
                onPageChanged: (i) {
                  setState(() {
                    _current = defs[i].id;
                    _reading = false;
                  });
                  HapticFeedback.selectionClick();
                  PaperSounds.play(PaperSound.page);
                },
                itemBuilder: (context, i) => SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(0, 22, 0, 40 + MediaQuery.paddingOf(context).bottom),
                  child: PaperIn(child: defs[i].build(context)),
                ),
              ),
              ),
            ),
          ],
        ),
      ))),
    ));
  }
}

class _BackToToday extends StatelessWidget {
  const _BackToToday();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      button: true,
      child: TapScale(
        onTap: () => Navigator.of(context).maybePop(),
        child: SketchBorder(
          color: p.ink.withValues(alpha: 0.7),
          seed: 501,
          fill: p.card,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Doodle(Icons.grid_view_rounded, size: 18, color: p.ink),
              const SizedBox(width: 6),
              Text(AppLocalizations.of(context).get('backToOverview'), style: context.text.titleSmall),
            ],
          ),
        ),
      ),
    );
  }
}
