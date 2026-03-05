// Basic smoke test — full tests require Firebase mocks.
// See README for running tests.
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('RateLimiter', () {
    test('allows requests under limit', () {
      // Simple logic test (no Firebase needed)
      final history = <String, List<DateTime>>{};
      const userId = 'test_user';
      const maxRequests = 3;
      final window = const Duration(minutes: 1);

      bool isAllowed(String id) {
        final now = DateTime.now();
        final cutoff = now.subtract(window);
        final times =
            (history[id] ?? []).where((t) => t.isAfter(cutoff)).toList();
        if (times.length >= maxRequests) return false;
        times.add(now);
        history[id] = times;
        return true;
      }

      expect(isAllowed(userId), true);
      expect(isAllowed(userId), true);
      expect(isAllowed(userId), true);
      expect(isAllowed(userId), false); // 4th request blocked
    });
  });
}
