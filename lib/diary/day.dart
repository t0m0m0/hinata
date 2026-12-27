/// 時刻を持たない1日。録音は1日1つなので、これで記録を区別する。
class Day {
  /// [time] を含む日。
  Day.of(DateTime time) : _date = DateTime.utc(time.year, time.month, time.day);

  const Day._(this._date);

  final DateTime _date;

  /// フォルダ名に使う `2026-01-31` の形。
  String get key => _date.toIso8601String().substring(0, 10);

  /// [key] から戻す。形が違えばnull。
  static Day? tryParse(String key) {
    if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(key)) return null;
    final date = DateTime.tryParse('${key}T00:00:00Z');
    if (date == null) return null;
    final day = Day._(date);
    return day.key == key ? day : null;
  }

  /// [other] より前か。
  bool isBefore(Day other) => _date.isBefore(other._date);

  /// [other] のちょうど前の日か。
  bool isYesterdayOf(Day other) => other._date.difference(_date).inDays == 1;

  @override
  bool operator ==(Object other) => other is Day && other._date == _date;

  @override
  int get hashCode => _date.hashCode;

  @override
  String toString() => key;
}
