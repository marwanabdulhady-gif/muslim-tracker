import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/daily_entry.dart';
import '../models/user_role.dart';
import '../widgets/illustrations/base.dart';
import 'adult_factory.dart';
import 'child_factory.dart';

/// One area of the day (Quran, prayers, water…).
///
/// The overview page shows it as a small tile (illustration, progress,
/// one-line summary); tapping zooms into [build], the full section.
class SectionDef {
  final String id;
  final String title;
  final Color color;
  final IlloPainterFn? painter; // animated illustration for the tile
  final String? emoji; // fallback when there's no painter
  final double? progress;
  final String summary;
  final WidgetBuilder build;
  final bool wide; // spans the full width in the overview grid

  const SectionDef({
    required this.id,
    required this.title,
    required this.color,
    required this.summary,
    required this.build,
    this.painter,
    this.emoji,
    this.progress,
    this.wide = false,
  });
}

/// Builds the role-specific sections of the Today page.
abstract class SectionFactory {
  List<SectionDef> sections(BuildContext context, WidgetRef ref, DailyEntry data);
}

class SectionFactoryProvider {
  static SectionFactory getFactory(UserRole role) {
    switch (role) {
      case UserRole.adultMale:
        return const AdultFactory(female: false);
      case UserRole.adultFemale:
        return const AdultFactory(female: true);
      case UserRole.child:
        return const ChildFactory();
    }
  }
}
