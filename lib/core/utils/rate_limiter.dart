/// Simple in-memory rate limiter.
class RateLimiter {
  final int maxRequests;
  final Duration window;

  final Map<String, List<DateTime>> _history = {};

  RateLimiter({required this.maxRequests, required this.window});

  bool isAllowed(String userId) {
    final now = DateTime.now();
    final cutoff = now.subtract(window);
    final times = (_history[userId] ?? [])
        .where((t) => t.isAfter(cutoff))
        .toList();
    if (times.length >= maxRequests) return false;
    times.add(now);
    _history[userId] = times;
    return true;
  }
}
