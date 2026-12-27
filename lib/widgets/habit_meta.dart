import 'package:flutter/material.dart';

import '../providers/preferences_provider.dart';
import '../theme/app_tokens.dart';
import 'illustrations/base.dart';
import 'heart/care_card.dart' show careColor;
import 'illustrations/habit_icons.dart';
import 'illustrations/pack_icons.dart';
import 'illustrations/scenes.dart';

/// Illustration + color for each habit area (used in onboarding and settings).
class HabitMeta {
  final String id;
  final IlloPainterFn painter;
  final Color color;
  final String? label; // l10n key, when it isn't the area's own
  const HabitMeta(this.id, this.painter, this.color, [this.label]);

  String labelKey() => label ?? 'habit_$id';

  static List<HabitMeta> forRole({required bool female}) => [
        HabitMeta(Habit.prayer, prayingPainter(her: female), CategoryColors.prayer),
        const HabitMeta(Habit.quran, mushafPainter, CategoryColors.quran),
        const HabitMeta(Habit.tasks, targetPainter, CategoryColors.tasks),
        if (female) const HabitMeta(Habit.household, homePainter, CategoryColors.household),
        HabitMeta(Habit.parents, parentsPainter, CategoryColors.family),
        const HabitMeta(Habit.knowledge, growingBookPainter, CategoryColors.knowledge),
        HabitMeta(Habit.fitness, sportPainter(her: female), CategoryColors.fitness),
        HabitMeta(Habit.selfCare, female ? hijabBloomPainter : loweredGazePainter, female ? CategoryColors.hijab : CategoryColors.selfCare,
            female ? 'hijabProgress' : 'gazeLowering'),
        if (female) const HabitMeta(Habit.care, creamPainter, careColor, 'careTitle'),
        const HabitMeta(Habit.water, glassPainter, CategoryColors.water),
        const HabitMeta(Habit.money, walletPainter, CategoryColors.money),
      ];
}
