import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../factories/section_factory.dart';
import '../providers/app_providers.dart';
import '../theme/app_tokens.dart';
import '../widgets/dashboard/hero_header.dart';
import '../widgets/dashboard/week_strip.dart';
import '../widgets/journal/paper.dart';

/// Today's journal page.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final role = ref.watch(userRoleProvider);
    final data = ref.watch(dailyEntryProvider);
    final date = ref.watch(currentDateProvider);
    final factory = SectionFactoryProvider.getFactory(role);
    final sections = factory.buildSections(context, ref, data);
    final dayKey = '${DateFormat('yyyy-MM-dd').format(date)}_${role.name}';

    return SingleChildScrollView(
      // The whole page scrolls with its paper, like a real notebook page.
      child: PaperBackground(
        kind: PaperKind.ruled,
        margin: true,
        spacing: 30,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const HeroHeader(),
            const WeekStrip(),
            const SizedBox(height: 4),
            // Re-keyed per day so sections "write themselves in" again on date change.
            Column(
              key: ValueKey(dayKey),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < sections.length; i++)
                  sections[i]
                      .animate(delay: AppMotion.stagger * i)
                      .fadeIn(duration: 380.ms, curve: Curves.easeOut)
                      .slideY(begin: 0.06, end: 0, duration: 420.ms, curve: Curves.easeOutCubic),
              ],
            ),
            const SizedBox(height: 120),
          ],
        ),
      ),
    );
  }
}
