/// Totals for one restaurant on one day (Bahrain time).
class DailyStats {
  final DateTime date;
  final int views;
  final int likes;
  final int saves;
  final int shares;
  final int orderClicks;
  final int profileVisits;

  /// Engagement events per hour of day, 0 to 23.
  final Map<int, int> hours;

  const DailyStats({
    required this.date,
    this.views = 0,
    this.likes = 0,
    this.saves = 0,
    this.shares = 0,
    this.orderClicks = 0,
    this.profileVisits = 0,
    this.hours = const {},
  });

  factory DailyStats.fromMap(DateTime date, Map<String, dynamic> map) {
    final rawHours = Map<String, dynamic>.from(map['hours'] ?? {});
    return DailyStats(
      date: date,
      views: map['views'] ?? 0,
      likes: map['likes'] ?? 0,
      saves: map['saves'] ?? 0,
      shares: map['shares'] ?? 0,
      orderClicks: map['orderClicks'] ?? 0,
      profileVisits: map['profileVisits'] ?? 0,
      hours: {
        for (final entry in rawHours.entries)
          int.parse(entry.key): (entry.value as num).toInt(),
      },
    );
  }
}

class RestaurantAnalytics {
  /// One entry per day, oldest first, with quiet days filled in as zero.
  final List<DailyStats> days;

  const RestaurantAnalytics(this.days);

  int _sum(int Function(DailyStats) pick) =>
      days.fold(0, (total, day) => total + pick(day));

  int get views => _sum((d) => d.views);
  int get likes => _sum((d) => d.likes);
  int get saves => _sum((d) => d.saves);
  int get shares => _sum((d) => d.shares);
  int get orderClicks => _sum((d) => d.orderClicks);
  int get profileVisits => _sum((d) => d.profileVisits);

  /// Start hour of the busiest two-hour window, or null with no activity.
  int? get peakHour {
    final totals = List<int>.filled(24, 0);
    for (final day in days) {
      day.hours.forEach((hour, count) {
        if (hour >= 0 && hour < 24) totals[hour] += count;
      });
    }
    int? best;
    var bestCount = 0;
    for (var hour = 0; hour < 24; hour++) {
      final count = totals[hour] + totals[(hour + 1) % 24];
      if (count > bestCount) {
        best = hour;
        bestCount = count;
      }
    }
    return best;
  }
}
