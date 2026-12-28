import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;
import 'package:url_launcher/url_launcher.dart';

import '../config/supabase_config.dart';

import '../l10n/app_localizations.dart';
import '../providers/companion_provider.dart';
import '../services/assistant_links.dart';
import '../theme/app_palette.dart';
import '../widgets/illustrations/coach_scenes.dart';
import '../widgets/companion/coach_moment.dart';
import '../widgets/journal/cover.dart';
import '../widgets/journal/decor.dart';
import '../widgets/journal/doodle_icons.dart';
import '../widgets/journal/paper.dart';
import '../widgets/journal/sketch.dart';
import '../widgets/sky/page_air.dart';
import '../widgets/settings/assistant_grants.dart';
import '../widgets/ui/cards.dart';
import '../widgets/ui/motion.dart';
import '../widgets/ui/paper_button.dart';

enum _Which { claude, chatgpt, other }

/// Letting an AI assistant read chosen parts of the journal: pick what it may
/// see, get a link to paste there, and close any link made before.
class AssistantsScreen extends ConsumerStatefulWidget {
  const AssistantsScreen({super.key});

  static Future<void> open(BuildContext context) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const AssistantsScreen()));

  @override
  ConsumerState<AssistantsScreen> createState() => _AssistantsScreenState();
}

class _AssistantsScreenState extends ConsumerState<AssistantsScreen> {
  _Which _which = _Which.claude;

  /// Nothing is open until the user ticks it.
  final _parts = <AssistantPart>{};
  bool _busy = false;
  bool _old = false; // the old copied link, folded away once signing in works
  String? _url;

  String _name(_Which w, AppLocalizations l10n) => switch (w) {
        _Which.claude => 'Claude',
        _Which.chatgpt => 'ChatGPT',
        _Which.other => l10n.get('aiLinkOther'),
      };

  /// Where an assistant adds a connector, opened right after the link is made.
  static String? _page(_Which w) => switch (w) {
        _Which.claude => 'https://claude.ai/settings/connectors',
        _Which.chatgpt => 'https://chatgpt.com/#settings/Connectors',
        _Which.other => null,
      };

  Future<void> _copyText(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) _say(AppLocalizations.of(context).get('aiLinkCopied'));
  }

  void _say(String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _create() async {
    final l10n = AppLocalizations.of(context);
    final her = ref.read(speaksToHerProvider);
    if (_parts.isEmpty) return _say(l10n.get('aiLinkPickFirst', her: her));
    setState(() => _busy = true);
    try {
      final url = await ref.read(assistantLinksProvider).create(_name(_which, l10n), _parts);
      if (!mounted) return;
      setState(() => _url = url);
      ref.invalidate(openAssistantLinksProvider);
      // One tap does it all: the link is copied and the assistant's page opens,
      // so all that's left there is to paste.
      await Clipboard.setData(ClipboardData(text: url));
      if (_page(_which) case final page?) {
        // The link is made whatever happens here: a browser that won't open
        // leaves the copy and the button to open it again.
        launchUrl(Uri.parse(page), mode: LaunchMode.externalApplication).catchError((_) => false);
      }
    } catch (e) {
      // Not the error itself: it could carry the address.
      debugPrint('Making an assistant link failed: ${e.runtimeType}');
      if (mounted) {
        _say(l10n.get(e is PostgrestException && e.message == 'too many links' ? 'aiLinkTooMany' : 'aiLinkFailed', her: her));
      }
    }
    if (mounted) setState(() => _busy = false);
  }


  Future<void> _close(AssistantLink link) async {
    final l10n = AppLocalizations.of(context);
    final her = ref.read(speaksToHerProvider);
    final sure = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(l10n.fmt('aiLinkCloseAsk', {'who': link.label}, her: her)),
        content: Text(l10n.get('aiLinkCloseNote', her: her)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(l10n.get('cancel'))),
          TextButton(onPressed: () => Navigator.pop(c, true), child: Text(l10n.get('aiLinkClose', her: her))),
        ],
      ),
    );
    if (sure != true) return;
    try {
      await ref.read(assistantLinksProvider).close(link.id);
      if (!mounted) return;
      // The address on the page may be the one just closed.
      setState(() => _url = null);
      ref.invalidate(openAssistantLinksProvider);
      _say(l10n.get('aiLinkClosed'));
    } catch (e) {
      debugPrint('Closing an assistant link failed: ${e.runtimeType}');
      if (mounted) _say(l10n.get('aiLinkFailed', her: her));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final her = ref.watch(speaksToHerProvider);
    final small = context.text.bodyMedium?.copyWith(color: p.muted, height: 1.5);
    final links = ref.watch(openAssistantLinksProvider);
    final ready = ref.watch(assistantSignInReadyProvider).valueOrNull == true;

    return Scaffold(
      backgroundColor: p.paper,
      body: Airy(
        child: PaperBackground(
          child: SafeArea(
            child: ListView(
              padding: const EdgeInsetsDirectional.fromSTEB(48, 16, 24, 40),
              children: [
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton(onPressed: () => Navigator.of(context).maybePop(), child: Text(l10n.get('back'))),
                ),
                const Center(child: CoachPicture(CoachScene.hello, size: 150)),
                Text(l10n.get('aiLinkTitle'), textAlign: TextAlign.center, style: context.text.headlineSmall),
                const SizedBox(height: 6),
                Text(l10n.get(ready ? 'grantIntro' : 'aiLinkIntro', her: her), textAlign: TextAlign.center, style: small),
                const SizedBox(height: 22),
                if (ready) ...[
                  const AssistantGrantsSection(),
                  const SizedBox(height: 18),
                  Semantics(
                    button: true,
                    expanded: _old,
                    child: InkWell(
                      onTap: () => setState(() => _old = !_old),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 48),
                        child: Row(children: [
                          Expanded(child: Text(l10n.get('aiLinkOldWay'), style: small)),
                          Icon(_old ? Icons.expand_less_rounded : Icons.expand_more_rounded, color: p.muted),
                        ]),
                      ),
                    ),
                  ),
                ],
                if (!ready || _old) ...[
                if (_url == null) ..._form(l10n, her, small) else ..._ready(l10n, her, small),
                const SizedBox(height: 30),
                ...links.when(
                  skipLoadingOnRefresh: true,
                  data: (all) => [
                    if (all.isNotEmpty) Text(l10n.get('aiLinkOpen'), style: context.text.titleMedium),
                    for (final link in all) _row(link, l10n, her),
                  ],
                  loading: () => const [],
                  error: (_, __) => [
                    Text(l10n.get('aiLinkListFailed', her: her), style: small),
                    TextButton(
                      onPressed: () => ref.invalidate(openAssistantLinksProvider),
                      child: Text(l10n.get('aiLinkRetry', her: her)),
                    ),
                  ],
                ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _form(AppLocalizations l10n, bool her, TextStyle? small) {
    final p = context.palette;
    return [
      Text(l10n.get('aiLinkWho'), style: context.text.titleMedium),
      const SizedBox(height: 8),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final w in _Which.values)
          Semantics(
            selected: _which == w,
            child: PaperButton(label: _name(w, l10n), filled: _which == w, onTap: () => setState(() => _which = w)),
          ),
      ]),
      const SizedBox(height: 18),
      Text(l10n.get('aiLinkSees'), style: context.text.titleMedium),
      for (final part in AssistantPart.values)
        CheckRow(
          key: ValueKey(part),
          label: l10n.get('aiLink_${part.name}'),
          subtitle: l10n.get('aiLink_${part.name}Sub'),
          color: p.pen,
          checked: _parts.contains(part),
          onTap: () => setState(() => _parts.contains(part) ? _parts.remove(part) : _parts.add(part)),
        ),
      const SizedBox(height: 8),
      Text(l10n.get('aiLinkNever', her: her), style: small),
      const SizedBox(height: 16),
      InkButton(label: _which == _Which.other ? l10n.get('aiLinkMake', her: her) : l10n.fmt('aiLinkGo', {'who': _name(_which, l10n)}, her: her), loading: _busy, onPressed: _create),
    ];
  }

  List<Widget> _ready(AppLocalizations l10n, bool her, TextStyle? small) {
    final p = context.palette;
    final url = _url!;
    final address = '${SupabaseConfig.url}/functions/v1/mcp';
    final key = url.substring(url.lastIndexOf('/') + 1);
    Widget copy(String label, String value, int seed) => Padding(
          padding: const EdgeInsets.only(top: 8),
          child: TapScale(
            onTap: () => _copyText(value),
            child: SketchBorder(
              color: p.pen,
              seed: seed,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(label, style: context.text.labelMedium?.copyWith(color: p.muted)),
                    Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, textDirection: TextDirection.ltr, style: context.text.bodySmall?.copyWith(color: p.ink)),
                  ]),
                ),
                const SizedBox(width: 8),
                Doodle(Icons.copy_rounded, size: 22, color: p.pen),
              ]),
            ),
          ),
        );
    return [
      StickyNote(
        color: const Color(0xFFCFE3CF),
        angle: -0.01,
        edge: NoteEdge.torn,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(l10n.get(_which == _Which.other ? 'aiLinkReady' : 'aiLinkCopiedNote'), style: const TextStyle(fontFamily: 'Aref Ruqaa', fontSize: 20, color: Color(0xFF2E2614))),
          const SizedBox(height: 4),
          Text(l10n.get('aiLinkSteps_${_which.name}', her: her), style: const TextStyle(fontSize: 15, height: 1.6, color: Color(0xFF3B3320))),
        ]),
      ),
      const SizedBox(height: 10),
      copy(l10n.get('aiLinkWhole'), url, 31),
      if (_which == _Which.other) ...[
        copy(l10n.get('aiLinkAddress'), address, 32),
        copy(l10n.get('aiLinkKeyOnly'), key, 33),
      ],
      if (_page(_which) case final page?)
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton(
            onPressed: () => launchUrl(Uri.parse(page), mode: LaunchMode.externalApplication),
            child: Text(l10n.fmt('aiLinkOpenAgain', {'who': _name(_which, l10n)})),
          ),
        ),
      const SizedBox(height: 8),
      Text(l10n.get('aiLinkKey', her: her), style: small),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: TextButton(
          onPressed: () => setState(() {
            _url = null;
            _parts.clear();
          }),
          child: Text(l10n.get('aiLinkDone')),
        ),
      ),
    ];
  }

  Widget _row(AssistantLink link, AppLocalizations l10n, bool her) {
    final p = context.palette;
    final day = MaterialLocalizations.of(context);
    final used = link.lastUsedAt;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(link.label, style: context.text.titleSmall),
            Text(
              [
                [for (final part in link.parts) l10n.get('aiLink_${part.name}')].join(l10n.isRtl ? '، ' : ', '),
                used == null ? l10n.get('aiLinkWaiting') : '${l10n.get('aiLinkLinked')} · ${l10n.fmt('aiLinkUsed', {'day': day.formatMediumDate(used)})}',
                l10n.fmt('aiLinkUntil', {'day': day.formatMediumDate(link.expiresAt)}),
              ].join('\n'),
              style: context.text.bodySmall?.copyWith(color: p.muted, height: 1.5),
            ),
          ]),
        ),
        PaperButton(label: l10n.get('aiLinkClose', her: her), color: p.margin, onTap: () => _close(link)),
      ]),
    );
  }
}
