// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'gamification_stats.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class GamificationStatsAdapter extends TypeAdapter<GamificationStats> {
  @override
  final int typeId = 3;

  @override
  GamificationStats read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return GamificationStats(
      totalXP: fields[0] as int,
      currentStreak: fields[1] as int,
      longestStreak: fields[2] as int,
      badges: (fields[3] as Map?)?.cast<String, bool>(),
      lastActiveDate: fields[4] as DateTime?,
    );
  }

  @override
  void write(BinaryWriter writer, GamificationStats obj) {
    writer
      ..writeByte(5)
      ..writeByte(0)
      ..write(obj.totalXP)
      ..writeByte(1)
      ..write(obj.currentStreak)
      ..writeByte(2)
      ..write(obj.longestStreak)
      ..writeByte(3)
      ..write(obj.badges)
      ..writeByte(4)
      ..write(obj.lastActiveDate);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GamificationStatsAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
