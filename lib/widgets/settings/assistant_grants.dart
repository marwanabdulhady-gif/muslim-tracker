import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../config/supabase_config.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/companion_provider.dart';
import '../../services/assistant_hub.dart';
import '../../theme/app_palette.dart';
import '../journal/doodle_icons.dart';
import '../journal/sketch.dart';
import '../ui/motion.dart';
import '../room/notebook.dart' show InkWord;

/// The address an assistant connects to; it asks the person to sign in.
String get assistantAddress => '${SupabaseConfig.url}/functions/v1/mcp';

/// Whether the server takes sign-ins from assistants yet (stage 1 is live).
final assistantSignInReadyProvider = FutureProvider.autoDispose<bool>((ref) async {
  final http = HttpClient()..connectionTimeout = const Duration(seconds: 6);
  try {
    final req = await http.getUrl(Uri.parse('$assistantAddress/.well-known/oauth-protected-resource'));
    final res = await req.close().timeout(const Duration(seconds: 8));
    if (res.statusCode != 200) return false;
    final body = await res.transform(utf8.decoder).join();
    return (jsonDecode(body) as Map)['authorization_servers'] is List;
  } catch (_) {
    return false;
  } finally {
    http.close(force: true);
  }
});

/// The assistants connected by signing in first, then one button to connect
/// another, and what they read behind a line.
class AssistantGrantsSection extends ConsumerStatefulWidget {
  const AssistantGrantsSection({super.key});

  @override
  ConsumerState<AssistantGrantsSection> createState() => _AssistantGrantsSectionState();
}

class _AssistantGrantsSectionState extends ConsumerState<AssistantGrantsSection> {
  bool _connect = false, _log = false;

  @override
  Widget build(BuildContext context) {
    if (ref.watch(assistantSignInReadyProvider).valueOrNull != true) return const SizedBox();
    final l10n = AppLocalizations.of(context), her = ref.watch(speaksToHerProvider), p = context.palette;
    final small = context.text.bodyMedium?.copyWith(color: p.muted, height: 1.5);
    final grants = ref.watch(assistantGrantsProvider).valueOrNull ?? const <AssistantGrant>[];
    final reads = ref.watch(assistantReadsProvider).valueOrNull ?? const <AssistantRead>[];
    final day = MaterialLocalizations.of(context);
    Widget line(String label, bool open, VoidCallback onTap) => Semantics(
          button: true,
          expanded: open,
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Row(children: [
                Expanded(child: Text(label, style: context.text.titleSmall?.copyWith(color: p.ink))),
                Icon(open ? Icons.expand_less_rounded : Icons.expand_more_rounded, color: p.muted),
              ]),
            ),
          ),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(l10n.get('grantConnected'), style: context.text.titleMedium),
      if (grants.isEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(l10n.get('grantNone'), style: small)),
      for (final g in grants)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: SketchBorder(
            color: p.border,
            seed: g.name.length + 50,
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(g.name, style: context.text.titleSmall),
                    Text(
                      [
                        [for (final part in g.parts) l10n.get('aiLink_${part.name}')].join(l10n.isRtl ? '، ' : ', '),
                        if (g.lastUsedAt != null) l10n.fmt('aiLinkUsed', {'day': day.formatMediumDate(g.lastUsedAt!)}),
                      ].join('\n'),
                      style: context.text.bodySmall?.copyWith(color: p.muted, height: 1.5),
                    ),
                  ]),
                ),
                InkWord(
                  l10n.get('aiLinkClose', her: her),
                  small: true,
                  color: p.muted,
                  patch: p.muted,
                  onTap: () async {
                    await ref.read(assistantHubProvider).remove(g.clientId);
                    ref.invalidate(assistantGrantsProvider);
                  },
                ),
              ]),
              Row(children: [
                Expanded(child: Text(l10n.get('grantSend', her: her), style: context.text.bodyMedium)),
                Switch(
                  value: g.canSend,
                  onChanged: (v) async {
                    await ref.read(assistantHubProvider).setSend(g.clientId, v);
                    ref.invalidate(assistantGrantsProvider);
                  },
                ),
              ]),
            ]),
          ),
        ),
      const SizedBox(height: 14),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: InkWord(l10n.get('grantConnect', her: her), on: !_connect, onTap: () => setState(() => _connect = !_connect)),
      ),
      if (_connect) ...[
        Text(l10n.get('grantSteps', her: her), style: small),
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: TapScale(
            onTap: () {
              Clipboard.setData(ClipboardData(text: assistantAddress));
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.get('aiLinkCopied'))));
            },
            child: SketchBorder(
              color: p.pen,
              seed: 41,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(children: [
                Expanded(child: Text(assistantAddress, maxLines: 1, overflow: TextOverflow.ellipsis, textDirection: TextDirection.ltr, style: context.text.bodySmall?.copyWith(color: p.ink))),
                const SizedBox(width: 8),
                Doodle(Icons.copy_rounded, size: 22, color: p.pen),
              ]),
            ),
          ),
        ),
      ],
      if (reads.isNotEmpty) ...[
        const SizedBox(height: 10),
        line(l10n.get('grantReads'), _log, () => setState(() => _log = !_log)),
        if (_log)
          for (final r in reads.take(10))
            Text('${r.source} · ${l10n.get('grantTool_${r.tool}')} · ${day.formatShortDate(r.at)} ${TimeOfDay.fromDateTime(r.at).format(context)}', style: small),
      ],
    ]);
  }
}
