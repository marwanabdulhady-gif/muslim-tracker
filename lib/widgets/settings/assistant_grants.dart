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
import '../ui/paper_button.dart';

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

/// Connecting by signing in, the assistants connected that way, and what they read.
class AssistantGrantsSection extends ConsumerWidget {
  const AssistantGrantsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(assistantSignInReadyProvider).valueOrNull != true) return const SizedBox();
    final l10n = AppLocalizations.of(context), her = ref.watch(speaksToHerProvider), p = context.palette;
    final small = context.text.bodyMedium?.copyWith(color: p.muted, height: 1.5);
    final grants = ref.watch(assistantGrantsProvider).valueOrNull ?? const <AssistantGrant>[];
    final reads = ref.watch(assistantReadsProvider).valueOrNull ?? const <AssistantRead>[];
    final day = MaterialLocalizations.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(l10n.get('grantTitle'), style: context.text.titleMedium),
      const SizedBox(height: 4),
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
      for (final g in grants)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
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
              PaperButton(
                label: l10n.get('aiLinkClose', her: her),
                color: p.margin,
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
      if (reads.isNotEmpty) ...[
        const SizedBox(height: 10),
        Text(l10n.get('grantReads'), style: context.text.titleSmall),
        for (final r in reads.take(10))
          Text('${r.source} · ${l10n.get('grantTool_${r.tool}')} · ${day.formatShortDate(r.at)} ${TimeOfDay.fromDateTime(r.at).format(context)}', style: small),
      ],
      const SizedBox(height: 22),
      Text(l10n.get('grantOldLinks', her: her), style: small),
      const SizedBox(height: 8),
    ]);
  }
}
