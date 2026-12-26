import 'package:flutter/material.dart';

import '../providers/preferences_provider.dart';
import '../theme/app_tokens.dart';
import 'illustrations/base.dart';
import 'illustrations/figures.dart';
import 'illustrations/scenes.dart';

/// Illustration + color for each habit area (used in onboarding and settings).
class HabitMeta {
  final String id;
  final IlloPainterFn painter;
  final Color color;
  const HabitMeta(this.id, this.painter, this.color);

  String labelKey() => 'habit_$id';

  static List<HabitMeta> forRole({required bool female}) => [
        HabitMeta(Habit.prayer, prayerPainter(female ? FigureStyle.woman : FigureStyle.man), CategoryColors.prayer),
        const HabitMeta(Habit.quran, quranPainter, CategoryColors.quran),
        const HabitMeta(Habit.tasks, targetPainter, CategoryColors.tasks),
        if (female) const HabitMeta(Habit.household, broomPainter, CategoryColors.household),
        if (female) const HabitMeta(Habit.care, carePainter, CategoryColors.pamper),
        const HabitMeta(Habit.parents, familyPainter, CategoryColors.family),
        const HabitMeta(Habit.knowledge, knowledgePainter, CategoryColors.knowledge),
        HabitMeta(Habit.fitness, fitnessPainter(female ? FigureStyle.woman : FigureStyle.man), CategoryColors.fitness),
        HabitMeta(Habit.selfCare, female ? hijabPainter : eyePainter, female ? CategoryColors.hijab : CategoryColors.selfCare),
        const HabitMeta(Habit.water, waterDropPainter, CategoryColors.water),
        const HabitMeta(Habit.money, walletPainter, CategoryColors.money),
      ];
}
