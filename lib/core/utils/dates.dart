/// Calendar helpers. Dates are stored as `yyyy-MM-dd` keys and months as
/// `yyyy-MM` keys so they sort correctly as plain strings and never depend on
/// time zones.
class Dates {
  Dates._();

  /// Overridable clock (used for previews/support tools).
  static DateTime Function() clock = DateTime.now;

  static DateTime today() {
    final n = clock();
    return DateTime(n.year, n.month, n.day);
  }

  static DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  static String key(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static DateTime parse(String key) {
    final p = key.split('-');
    return DateTime(int.parse(p[0]), int.parse(p[1]), int.parse(p[2]));
  }

  static String todayKey() => key(today());

  static bool isFuture(DateTime d) => dateOnly(d).isAfter(today());
}

/// A calendar month, e.g. December 2026. Handles year transitions and leap
/// years through [DateTime] arithmetic.
class Month implements Comparable<Month> {
  const Month(this.year, this.month);

  factory Month.of(DateTime d) => Month(d.year, d.month);

  factory Month.current() => Month.of(Dates.today());

  factory Month.parse(String key) {
    final p = key.split('-');
    return Month(int.parse(p[0]), int.parse(p[1]));
  }

  /// Month of a `yyyy-MM-dd` date key.
  factory Month.ofDateKey(String dateKey) =>
      Month.parse(dateKey.substring(0, 7));

  final int year;
  final int month;

  String get key =>
      '${year.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}';

  DateTime get firstDay => DateTime(year, month, 1);
  DateTime get lastDay => DateTime(year, month + 1, 0);
  int get daysInMonth => lastDay.day;

  Month get next => Month.of(DateTime(year, month + 1, 1));
  Month get previous => Month.of(DateTime(year, month - 1, 1));

  bool contains(DateTime d) => d.year == year && d.month == month;

  bool isBefore(Month other) => compareTo(other) < 0;
  bool isAfter(Month other) => compareTo(other) > 0;

  @override
  int compareTo(Month other) => year != other.year
      ? year.compareTo(other.year)
      : month.compareTo(other.month);

  @override
  bool operator ==(Object other) =>
      other is Month && other.year == year && other.month == month;

  @override
  int get hashCode => year * 100 + month;

  @override
  String toString() => key;
}
