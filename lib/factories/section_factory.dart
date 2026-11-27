import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/daily_entry.dart';
import '../models/user_role.dart';
import 'adult_factory.dart';
import 'child_factory.dart';

/// Builds the role-specific parts of the Today screen.
abstract class SectionFactory {
  /// Ordered list of dashboard sections (cards and group labels).
  List<Widget> buildSections(BuildContext context, WidgetRef ref, DailyEntry data);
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
