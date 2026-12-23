import 'dart:math' as math;

/// 本地观看统计数据的 schema 版本。
const int watchStatsSchemaVersion = 1;

/// 最多保留最近多少天的明细（约 5 周），更早的记录在写入时裁剪。
const int watchStatsRetentionDays = 35;

/// 本地日期键 `yyyy-MM-dd`（按本地时区）。
String watchStatsDateKey(DateTime time) {
  String two(int value) => value.toString().padLeft(2, '0');
  final year = time.year.toString().padLeft(4, '0');
  return '$year-${two(time.month)}-${two(time.day)}';
}

/// 当前时间所在自然周的周一零点（本地时区，周一为一周开始）。
DateTime watchStatsWeekStart(DateTime time) {
  final day = DateTime(time.year, time.month, time.day);
  return DateTime(day.year, day.month, day.day - (day.weekday - 1));
}

/// 某一天的观看明细：总秒数 + 按类型（影片首个标签）累计的秒数。
class WatchStatsDay {
  const WatchStatsDay({this.seconds = 0, this.categories = const {}});

  final int seconds;
  final Map<String, int> categories;

  Map<String, Object?> toJson() => {
    'seconds': seconds,
    'categories': categories,
  };

  static WatchStatsDay? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final categories = <String, int>{};
    final rawCategories = raw['categories'];
    if (rawCategories is Map) {
      for (final entry in rawCategories.entries) {
        final key = entry.key;
        final value = entry.value;
        if (key is! String || value is! num) continue;
        final seconds = value.toInt();
        if (seconds <= 0) continue;
        categories[key] = (categories[key] ?? 0) + seconds;
      }
    }
    final rawSeconds = raw['seconds'];
    final storedSeconds = rawSeconds is num && rawSeconds > 0
        ? rawSeconds.toInt()
        : 0;
    final categorySeconds = categories.values.fold<int>(
      0,
      (sum, value) => sum + value,
    );
    final seconds = categories.isEmpty ? storedSeconds : categorySeconds;
    if (seconds <= 0) return null;
    return WatchStatsDay(seconds: seconds, categories: categories);
  }
}

/// 全部本地观看统计明细，以本地日期为键。
class WatchStatsData {
  const WatchStatsData({this.days = const {}});

  static const empty = WatchStatsData();

  final Map<String, WatchStatsDay> days;

  /// 累加一次观看；超过保留期的旧记录会被裁掉。
  WatchStatsData add({
    required String category,
    required int seconds,
    required DateTime at,
  }) {
    if (seconds <= 0) return this;
    final key = watchStatsDateKey(at);
    final day = days[key] ?? const WatchStatsDay();
    final nextCategories = Map<String, int>.from(day.categories);
    nextCategories.update(
      category,
      (value) => value + seconds,
      ifAbsent: () => seconds,
    );
    final nextDays = Map<String, WatchStatsDay>.from(days);
    nextDays[key] = WatchStatsDay(
      seconds: day.seconds + seconds,
      categories: nextCategories,
    );
    final cutoff = watchStatsDateKey(
      DateTime(
        at.year,
        at.month,
        at.day - (watchStatsRetentionDays - 1),
      ),
    );
    nextDays.removeWhere((dayKey, _) => dayKey.compareTo(cutoff) < 0);
    return WatchStatsData(days: nextDays);
  }

  Map<String, Object?> toJson() => {
    'version': watchStatsSchemaVersion,
    'days': {
      for (final entry in days.entries) entry.key: entry.value.toJson(),
    },
  };

  /// 返回 null 表示数据不可读或版本比当前更新。
  static WatchStatsData? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final version = raw['version'];
    if (version is num && version.toInt() > watchStatsSchemaVersion) {
      return null;
    }
    final rawDays = raw['days'];
    if (rawDays is! Map) return null;
    final datePattern = RegExp(r'^\d{4}-\d{2}-\d{2}$');
    final days = <String, WatchStatsDay>{};
    for (final entry in rawDays.entries) {
      final key = entry.key;
      if (key is! String || !datePattern.hasMatch(key)) continue;
      final day = WatchStatsDay.fromJson(entry.value);
      if (day == null) continue;
      days[key] = day;
    }
    return WatchStatsData(days: days);
  }
}

/// 本周某一类型的观看统计。
class WatchCategoryStat {
  const WatchCategoryStat({required this.name, required this.seconds});

  /// 原始类型名；空字符串表示影片没有标签（展示时本地化为「未分類」）。
  final String name;
  final int seconds;

  double shareOf(int totalSeconds) {
    if (totalSeconds <= 0) return 0;
    return seconds / totalSeconds;
  }

  /// 展示用整数百分比（0–100）。
  int percentOf(int totalSeconds) {
    if (totalSeconds <= 0) return 0;
    return (shareOf(totalSeconds) * 100).round();
  }
}

/// 本周某一天的观看时长。
class WatchDayStat {
  const WatchDayStat({required this.date, required this.seconds});

  final DateTime date;
  final int seconds;
}

/// 以当前自然周（周一至周日）为范围的统计快照。
class WatchStatsSnapshot {
  const WatchStatsSnapshot({
    required this.weekStart,
    required this.weekSeconds,
    required this.categories,
    required this.days,
  });

  static final WatchStatsSnapshot empty = WatchStatsSnapshot(
    weekStart: DateTime(2000),
    weekSeconds: 0,
    categories: const [],
    days: const [],
  );

  final DateTime weekStart;
  final int weekSeconds;

  /// 按观看时长降序、同长按名称升序排列。
  final List<WatchCategoryStat> categories;

  /// 周一到周日共 7 项（无记录的日期秒数为 0）。
  final List<WatchDayStat> days;

  bool get isEmpty => weekSeconds <= 0;

  int get maxDaySeconds =>
      days.fold<int>(0, (max, day) => math.max(max, day.seconds));

  static WatchStatsSnapshot fromData(
    WatchStatsData data, {
    required DateTime now,
  }) {
    final start = watchStatsWeekStart(now);
    final days = <WatchDayStat>[];
    final categoryTotals = <String, int>{};
    var total = 0;

    for (var offset = 0; offset < 7; offset++) {
      final date = DateTime(start.year, start.month, start.day + offset);
      final day = data.days[watchStatsDateKey(date)];
      final seconds = day?.seconds ?? 0;
      days.add(WatchDayStat(date: date, seconds: seconds));
      total += seconds;
      if (day != null) {
        for (final entry in day.categories.entries) {
          categoryTotals.update(
            entry.key,
            (value) => value + entry.value,
            ifAbsent: () => entry.value,
          );
        }
      }
    }

    final categories = [
      for (final entry in categoryTotals.entries)
        if (entry.value > 0)
          WatchCategoryStat(name: entry.key, seconds: entry.value),
    ]..sort((a, b) {
      final bySeconds = b.seconds.compareTo(a.seconds);
      return bySeconds != 0 ? bySeconds : a.name.compareTo(b.name);
    });

    return WatchStatsSnapshot(
      weekStart: start,
      weekSeconds: total,
      categories: categories,
      days: days,
    );
  }
}
