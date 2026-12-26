import 'package:flutter_test/flutter_test.dart';
import 'package:muslim_leader/logic/woop_plan.dart';

void main() {
  group('WoopPlan', () {
    test('empty by default, ready only with wish + then', () {
      const p = WoopPlan();
      expect(p.isEmpty, isTrue);
      expect(p.isReady, isFalse);
      expect(p.ifThen('ar'), isEmpty);
      final ok = WoopPlan(wish: 'أسمع الأذان', thenAction: 'أصلي في وقتها');
      expect(ok.isReady, isTrue);
      expect(ok.ifThen('ar'), contains('إذا'));
      expect(ok.ifThen('ar'), contains('فسأفعل'));
      expect(ok.ifThen('en'), contains('If '));
      expect(ok.ifThen('en'), contains('then I will'));
    });

    test('coping line only when both obstacle and coping set', () {
      final half = WoopPlan(wish: 'x', thenAction: 'y', obstacle: 'تعب');
      expect(half.copingLine('ar'), isEmpty);
      final full = half.copyWith(coping: 'أبدأ بصفحة واحدة');
      expect(full.copingLine('ar'), contains('صعب'));
      expect(full.copingLine('en'), contains('in the way'));
    });

    test('JSON round-trip', () {
      final p = WoopPlan(
        wish: 'w',
        obstacle: 'o',
        thenAction: 't',
        coping: 'c',
        updatedAt: DateTime(2026, 12, 24),
      );
      final back = WoopPlan.fromJson(p.toJson());
      expect(back.wish, 'w');
      expect(back.obstacle, 'o');
      expect(back.thenAction, 't');
      expect(back.coping, 'c');
      expect(back.updatedAt, isNotNull);
    });

    test('starters are three ready if-then seeds', () {
      final list = woopStarters();
      expect(list.length, 3);
      for (final s in list) {
        expect(s.isReady, isTrue);
        expect(s.wish, isNotEmpty);
        expect(s.thenAction, isNotEmpty);
      }
      expect(starterForSeed(0).wish, list[0].wish);
      expect(starterForSeed(3).wish, list[0].wish);
      expect(starterForSeed(1).wish, list[1].wish);
    });
  });
}
