import 'package:clean_dictionary/data/greeting.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('localGreeting 原创短句', () {
    // 2026-12-14 周一，2026-12-12 周六，2026-12-13 周日。
    test('各时段有对应问候', () {
      expect(localGreeting(DateTime(2026, 12, 14, 5)), contains('早上好'));
      expect(localGreeting(DateTime(2026, 12, 14, 10, 59)), isNotEmpty);
      expect(localGreeting(DateTime(2026, 12, 14, 11)), contains('午'));
      expect(localGreeting(DateTime(2026, 12, 14, 14)), contains('下午好'));
      expect(localGreeting(DateTime(2026, 12, 14, 18)), contains('晚上好'));
      expect(localGreeting(DateTime(2026, 12, 14, 23, 30)), contains('夜'));
      expect(localGreeting(DateTime(2026, 12, 14, 4, 59)), contains('夜'));
    });
    test('周末白天用周末变体，深夜仍深夜句', () {
      expect(localGreeting(DateTime(2026, 12, 12, 9)), contains('周末'));
      expect(localGreeting(DateTime(2026, 12, 13, 15)), contains('周末'));
      expect(localGreeting(DateTime(2026, 12, 13, 23, 30)), contains('夜'));
    });
    test('同一天同一时段稳定，不随机跳', () {
      for (final hour in [6, 12, 15, 20, 1]) {
        final a = localGreeting(DateTime(2026, 12, 14, hour, 5));
        for (var minute in [20, 40, 59]) {
          expect(localGreeting(DateTime(2026, 12, 14, hour, minute)), a);
        }
      }
    });
  });
}
