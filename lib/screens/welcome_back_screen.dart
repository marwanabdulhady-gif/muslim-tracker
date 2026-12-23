import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_localizations.dart';
import '../logic/companion.dart';
import '../providers/app_providers.dart';
import '../providers/companion_provider.dart';
import '../theme/app_palette.dart';
import '../widgets/companion/coach_moment.dart';
import '../widgets/illustrations/coach_scenes.dart';
import '../widgets/journal/paper.dart';

/// The coach at the door with the key, the first time the journal is opened
/// after some days away. It takes that day's good morning's place.
class WelcomeBackScreen extends ConsumerWidget {
  const WelcomeBackScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = ref.watch(localeProvider).languageCode;
    final her = ref.watch(speaksToHerProvider);
    return Scaffold(
      backgroundColor: context.palette.paper,
      body: PaperBackground(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsetsDirectional.fromSTEB(48, 24, 28, 24),
              child: CoachMoment(
                scene: CoachScene.door,
                size: 230,
                title: welcomeBack.named(ref.watch(companionPrefsProvider).name).of(lang, her: her),
                line: welcomeBackLine.of(lang, her: her),
                button: AppLocalizations.of(context).get('welcomeBackGo'),
                onPressed: () => Navigator.of(context).maybePop(),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
