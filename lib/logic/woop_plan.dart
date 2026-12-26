import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';

/// WOOP / if-then plan (Gollwitzer; Wang 2021 meta g=0.336; Sheeran 2024
/// d=0.36 over 642 tests). Written in true if-then form:
///   «إذا [محفّز]، فسأفعل [فعل صغير]»
/// plus a coping plan for the likely obstacle.
///
/// Local-only (settings box) — private intention, not a score.
/// One plan at a time: grandma-test = few big fields + one button.
@immutable
class WoopPlan {
  const WoopPlan({
    this.wish = '',
    this.obstacle = '',
    this.thenAction = '',
    this.coping = '',
    this.updatedAt,
  });

  final String wish;
  final String obstacle;
  final String thenAction;
  final String coping;
  final DateTime? updatedAt;

  bool get isEmpty =>
      wish.trim().isEmpty && thenAction.trim().isEmpty && obstacle.trim().isEmpty;

  bool get isReady => wish.trim().isNotEmpty && thenAction.trim().isNotEmpty;

  String ifThen(String lang) {
    final ar = lang != 'en';
    if (!isReady) return '';
    return ar
        ? 'إذا ${wish.trim()}، فسأفعل ${thenAction.trim()}'
        : 'If ${wish.trim()}, then I will ${thenAction.trim()}';
  }

  String copingLine(String lang) {
    if (obstacle.trim().isEmpty || coping.trim().isEmpty) return '';
    final ar = lang != 'en';
    return ar
        ? 'وإذا صعب ${obstacle.trim()}، فسأفعل ${coping.trim()}'
        : 'If ${obstacle.trim()} gets in the way, then I will ${coping.trim()}';
  }

  WoopPlan copyWith({
    String? wish,
    String? obstacle,
    String? thenAction,
    String? coping,
    DateTime? updatedAt,
  }) {
    return WoopPlan(
      wish: wish ?? this.wish,
      obstacle: obstacle ?? this.obstacle,
      thenAction: thenAction ?? this.thenAction,
      coping: coping ?? this.coping,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'wish': wish,
        'obstacle': obstacle,
        'thenAction': thenAction,
        'coping': coping,
        'updatedAt': updatedAt?.toIso8601String(),
      };

  factory WoopPlan.fromJson(Map<String, dynamic> j) => WoopPlan(
        wish: '${j['wish'] ?? ''}',
        obstacle: '${j['obstacle'] ?? ''}',
        thenAction: '${j['thenAction'] ?? ''}',
        coping: '${j['coping'] ?? ''}',
        updatedAt: j['updatedAt'] == null ? null : DateTime.tryParse('${j['updatedAt']}'),
      );
}

const _kWoop = 'woopPlan';

WoopPlan loadWoopPlan() {
  try {
    final raw = Hive.box('settings').get(_kWoop);
    if (raw is Map) {
      return WoopPlan.fromJson(Map<String, dynamic>.from(raw));
    }
  } catch (_) {}
  return const WoopPlan();
}

Future<void> saveWoopPlan(WoopPlan plan) async {
  await Hive.box('settings').put(_kWoop, plan.toJson());
}

/// Three starter if-then templates (never blank fields).
/// Index [seed % 3]; each has AR + EN.
List<WoopPlan> woopStarters() => const [
      WoopPlan(
        wish: 'أسمع الأذان وأصلي في وقتها',
        thenAction: 'أقول «الله أكبر» وأذهب إلى الصلاة',
      ),
      WoopPlan(
        wish: 'أقرأ صفحة بعد الفجر',
        thenAction: 'أفتح المصحف وأقرأها قبل الهاتف',
      ),
      WoopPlan(
        wish: 'أتصل بأهلي اليوم',
        thenAction: 'أرسل: «وش أخباركم؟»',
      ),
    ];

WoopPlan starterForSeed(int seed) => woopStarters()[seed % woopStarters().length];
