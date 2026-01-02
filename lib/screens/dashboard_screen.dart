import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/user_role.dart';
import '../providers/app_providers.dart';
import '../factories/section_factory.dart';
import '../factories/adult_male_factory.dart';
import '../factories/adult_female_factory.dart';
import '../factories/child_factory.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  SectionFactory _getFactory(UserRole role) {
    switch (role) {
      case UserRole.adultMale:
        return AdultMaleFactory();
      case UserRole.adultFemale:
        return AdultFemaleFactory();
      case UserRole.child:
        return ChildFactory();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userRole = ref.watch(userRoleProvider);
    final dailyEntry = ref.watch(dailyEntryProvider);
    final factory = _getFactory(userRole);

    return Scaffold(
      body: SingleChildScrollView(
        child: Column(
          children: [
            // Zone 1: Header
            factory.buildHeader(context, ref),
            
            // Reorder: Quran -> Prayer -> Task -> Others (User Request)
            
            // 1. Quran Zone (First)
            factory.buildQuranZone(context, ref, dailyEntry),
            const SizedBox(height: 16),
            
            // 2. Prayer Zone
            factory.buildPrayerZone(context, ref, dailyEntry),
            const SizedBox(height: 16),
            
            // 3. Task Zone
            factory.buildTaskZone(context, ref, dailyEntry),
            const SizedBox(height: 16),

            // 4. Household Zone (Woman Only)
            if (factory is AdultFemaleFactory) ...[
               factory.buildHouseholdZone(context, ref, dailyEntry),
               const SizedBox(height: 16),
            ],

             // 5. Role Specific (Parents Corner)
            factory.buildRoleSpecificZone(context, ref, dailyEntry),
            const SizedBox(height: 16),
            
            // 6. Knowledge, Fitness, Self Care
            factory.buildKnowledgeZone(context, ref, dailyEntry),
            const SizedBox(height: 16),
            
            factory.buildFitnessZone(context, ref, dailyEntry),
            const SizedBox(height: 16),
            
            factory.buildSelfCareZone(context, ref, dailyEntry),
            const SizedBox(height: 16),
            
            // 7. Water Tracker
            factory.buildWaterTracker(context, ref, dailyEntry),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }
}
