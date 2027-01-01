import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../data/news.dart';
import '../l10n/app_localizations.dart';
import '../providers/app_providers.dart';
import '../providers/companion_provider.dart';
import '../theme/app_palette.dart';
import '../widgets/sky/page_air.dart';
import '../widgets/companion/coach_moment.dart';
import '../widgets/illustrations/coach_scenes.dart';
import '../widgets/illustrations/figures.dart';
import '../widgets/journal/cover.dart';
import '../widgets/journal/paper.dart';

/// The coach shows what an update brought, once, in three lines.
class NewsScreen extends ConsumerWidget {
  const NewsScreen({super.key});

  /// There is something new this user hasn't been shown.
  static bool get waiting => (Hive.box('settings').get('newsSeen', defaultValue: 0) as int) < newsId;

  static Future<void> open(BuildContext context) {
    Hive.box('settings').put('newsSeen', newsId);
    return Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const NewsScreen()));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final lang = ref.watch(localeProvider).languageCode;
    final her = ref.watch(speaksToHerProvider);
    return Scaffold(
      backgroundColor: p.paper,
      body: Airy(child: PaperBackground(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsetsDirectional.fromSTEB(48, 24, 28, 24),
              child: Column(children: [
                const CoachPicture(CoachScene.hello, size: 190, doing: CoachMood.jump),
                const SizedBox(height: 10),
                Text(l10n.get('newsTitle'), textAlign: TextAlign.center, style: bigTitle(context, size: 34)),
                const SizedBox(height: 16),
                for (final (mood, title, line) in news)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(children: [
                      TickerMode(enabled: false, child: CoachPicture(CoachScene.hello, size: 72, doing: mood)),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(title.of(lang, her: her), style: bigTitle(context, size: 19)),
                          Text(line.of(lang, her: her), style: context.text.bodyMedium?.copyWith(color: p.muted, height: 1.45)),
                        ]),
                      ),
                    ]),
                  ),
                const SizedBox(height: 22),
                InkButton(label: l10n.get('newsGo'), onPressed: () => Navigator.of(context).maybePop()),
              ]),
            ),
          ),
        ),
      )),
    );
  }
}
