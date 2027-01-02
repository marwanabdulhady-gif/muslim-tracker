import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../logic/tab_layout.dart';
import '../../theme/app_palette.dart';
import '../journal/doodle_icons.dart';
import '../journal/paper.dart';
import '../ui/motion.dart';
import 'notebook.dart';

/// Opened by a long press on a tab: the tabs of that row on a slip of paper,
/// to drag into another order, and to put away or bring back.
Future<void> arrangeTabs(BuildContext context, {required String group, required List<PageTab> tabs, Set<String> fixed = const {}}) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _Arrange(group: group, tabs: tabs, fixed: fixed),
    );

class _Arrange extends ConsumerStatefulWidget {
  final String group;
  final List<PageTab> tabs;
  final Set<String> fixed;
  const _Arrange({required this.group, required this.tabs, required this.fixed});

  @override
  ConsumerState<_Arrange> createState() => _ArrangeState();
}

class _ArrangeState extends ConsumerState<_Arrange> {
  late List<PageTab> _tabs;
  late Set<String> _hidden;

  @override
  void initState() {
    super.initState();
    final layout = ref.read(tabLayoutProvider);
    final mine = layout.order[widget.group] ?? const [];
    _tabs = [...widget.tabs]..sort((a, b) {
        if (widget.fixed.contains(a.id) != widget.fixed.contains(b.id)) return widget.fixed.contains(a.id) ? -1 : 1;
        final i = mine.indexOf(a.id), j = mine.indexOf(b.id);
        if (i < 0 || j < 0) return (i < 0 ? 999 : i).compareTo(j < 0 ? 999 : j);
        return i.compareTo(j);
      });
    _hidden = {...?layout.hidden[widget.group]};
  }

  void _save() => ref.read(tabLayoutProvider.notifier).save(widget.group, [for (final t in _tabs) t.id], _hidden);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final shown = _tabs.where((t) => !_hidden.contains(t.id)).length;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.8),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
        child: PaperBackground(
          margin: false,
          spacing: 30,
          child: SafeArea(
            top: false,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Center(child: Container(margin: const EdgeInsets.only(top: 10), width: 44, height: 4, decoration: BoxDecoration(color: p.muted.withValues(alpha: 0.4), borderRadius: BorderRadius.circular(2)))),
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 14, 22, 2),
                child: Text(l10n.get('tabsArrange'), style: context.text.headlineSmall?.copyWith(color: p.ink)),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 0, 22, 8),
                child: Text(l10n.get('tabsArrangeHint'), style: context.text.bodyMedium?.copyWith(color: p.muted)),
              ),
              Flexible(
                child: ReorderableListView.builder(
                  shrinkWrap: true,
                  buildDefaultDragHandles: false,
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  itemCount: _tabs.length,
                  proxyDecorator: (child, _, __) => Material(color: Colors.transparent, child: child),
                  onReorder: (from, to) {
                    if (to > from) to--;
                    final t = _tabs[from];
                    // what is fixed keeps the first place
                    if (widget.fixed.contains(t.id)) return;
                    final first = _tabs.indexWhere((x) => !widget.fixed.contains(x.id));
                    setState(() => _tabs.insert(to < first ? first : to, _tabs.removeAt(from)));
                    _save();
                  },
                  itemBuilder: (context, i) {
                    final t = _tabs[i], away = _hidden.contains(t.id), fixed = widget.fixed.contains(t.id);
                    return Padding(
                      key: ValueKey(t.id),
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(children: [
                        if (fixed)
                          const SizedBox(width: 44)
                        else
                          ReorderableDragStartListener(
                            index: i,
                            child: Semantics(
                              label: l10n.get('tabsMove'),
                              child: SizedBox(width: 44, height: 44, child: Center(child: Doodle(Icons.drag_indicator_rounded, size: 24, color: p.muted))),
                            ),
                          ),
                        Expanded(
                          child: AnimatedOpacity(
                            duration: const Duration(milliseconds: 200),
                            opacity: away ? 0.45 : 1,
                            child: CustomPaint(
                              painter: SideTabPaper(t.color, !away, outRight: Directionality.of(context) == TextDirection.rtl),
                              child: Padding(
                                padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 14, 10),
                                child: Text(t.label, style: context.text.titleMedium?.copyWith(color: const Color(0xFF2A3350), decoration: away ? TextDecoration.lineThrough : null)),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        SizedBox(
                          width: 64,
                          child: fixed
                              ? Text(l10n.get('tabsFixed'), textAlign: TextAlign.center, style: context.text.labelMedium?.copyWith(color: p.muted))
                              : TapScale(
                                  onTap: () {
                                    // the last one shown stays
                                    if (!away && shown <= 1) return;
                                    setState(() => away ? _hidden.remove(t.id) : _hidden.add(t.id));
                                    _save();
                                  },
                                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                                    Doodle(away ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 22, color: away ? p.muted : p.pen),
                                    Text(l10n.get(away ? 'tabsShow' : 'tabsHide'), style: context.text.labelSmall?.copyWith(color: away ? p.muted : p.pen)),
                                  ]),
                                ),
                        ),
                      ]),
                    );
                  },
                ),
              ),
              const SizedBox(height: 8),
            ]),
          ),
        ),
      ),
    );
  }
}
