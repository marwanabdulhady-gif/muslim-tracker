import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../factories/section_factory.dart';
import '../l10n/app_localizations.dart';
import '../providers/app_providers.dart';
import '../theme/app_palette.dart';
import '../theme/app_tokens.dart';
import '../widgets/illustrations/animated_emoji.dart';
import '../widgets/illustrations/base.dart';
import '../widgets/journal/paper.dart';
import '../widgets/journal/sketch.dart';
import '../widgets/ui/motion.dart';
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

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final role = ref.watch(userRoleProvider);
    final data = ref.watch(dailyEntryProvider);
    final defs = SectionFactoryProvider.getFactory(role).sections(context, ref, data);
    if (defs.isEmpty) return const SizedBox();

    _current ??= widget.initialId;
    var index = defs.indexWhere((d) => d.id == _current);
    if (index < 0) index = 0;
    _pages ??= PageController(initialPage: index);
    final cur = defs[index];
    _revealTab(cur.id);

    return Scaffold(
      backgroundColor: p.paper,
      body: PaperBackground(
        kind: PaperKind.ruled,
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              // ---- top bar: back to the overview + section title
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                child: Row(
                  children: [
                    Semantics(
                      button: true,
                      label: l10n.get('backToOverview'),
                      child: TapScale(
                      onTap: () => Navigator.of(context).maybePop(),
                      child: SketchBorder(
                        color: p.ink.withValues(alpha: 0.7),
                        seed: 501,
                        fill: p.card,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Doodle(Icons.grid_view_rounded, size: 18, color: p.ink),
                            const SizedBox(width: 6),
                            Text(l10n.get('backToOverview'), style: context.text.titleSmall),
                          ],
                        ),
                      ),
                      ),
                    ),
                    const Spacer(),
                    AnimatedSwitcher(
                      duration: AppMotion.medium,
                      child: Text(
                        l10n.fmt('xOfY', {'x': index + 1, 'y': defs.length}),
                        key: ValueKey(index),
                        style: context.text.titleMedium?.copyWith(color: p.muted),
                      ),
                    ),
                  ],
                ),
              ),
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
                    return Semantics(
                      button: true,
                      selected: sel,
                      label: d.title,
                      child: TapScale(
                      key: _tabKeys.putIfAbsent(d.id, GlobalKey.new),
                      onTap: () {
                        HapticFeedback.selectionClick();
                        _pages!.animateToPage(i,
                            duration: AppMotion.reduced(context) ? Duration.zero : AppMotion.slow,
                            curve: AppMotion.emphasized);
                      },
                      child: AnimatedContainer(
                        duration: AppMotion.perhaps(context, AppMotion.medium),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        decoration: BoxDecoration(
                          color: sel ? d.color.withValues(alpha: 0.16) : p.card,
                          borderRadius: BorderRadius.circular(AppRadius.pill),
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
                      ),
                    );
                  },
                ),
              ),
              Container(height: 3, color: cur.color.withValues(alpha: 0.35)),
              // ---- the sections themselves (swipe between them)
              Expanded(
                child: PageView.builder(
                  controller: _pages,
                  itemCount: defs.length,
                  onPageChanged: (i) {
                    setState(() => _current = defs[i].id);
                    HapticFeedback.selectionClick();
                  },
                  itemBuilder: (context, i) => SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(0, 22, 0, 40 + MediaQuery.paddingOf(context).bottom),
                    child: defs[i].build(context),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
