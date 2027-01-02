import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../theme/app_palette.dart';
import '../widgets/companion/coach_moment.dart' show bigTitle;
import '../widgets/family/house_jar.dart';
import '../widgets/journal/paper.dart';
import '../widgets/journal/sketch.dart' show OnPage;

/// The house's jar on a page of its own, from the child's room.
class HouseJarScreen extends StatelessWidget {
  const HouseJarScreen({super.key});

  static Future<void> open(BuildContext context) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const HouseJarScreen()));

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: context.palette.paper,
        body: PaperBackground(
          child: SafeArea(
            child: Column(children: [
              Row(children: [
                const BackButton(),
                Expanded(child: Text(AppLocalizations.of(context).get('jarName'), textAlign: TextAlign.center, style: bigTitle(context, size: 24))),
                const SizedBox(width: 48),
              ]),
              const Expanded(child: OnPage(child: SingleChildScrollView(padding: EdgeInsets.fromLTRB(20, 18, 28, 12), child: HouseJarPage()))),
            ]),
          ),
        ),
      );
}
