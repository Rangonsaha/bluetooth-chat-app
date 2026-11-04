import 'package:bluetooth_chat_app/core/app_strings.dart';
import 'package:intl/intl.dart';

class TimeFormat {
  TimeFormat._();

  static bool isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

  /// Chat list: time today, weekday this week, otherwise date.
  static String conversation(DateTime time) {
    final now = DateTime.now();
    final days = _day(now).difference(_day(time)).inDays;
    if (days == 0) return DateFormat('h:mm a').format(time);
    if (days == 1) return AppStrings.yesterday;
    if (days < 7) return DateFormat('EEE').format(time);
    if (time.year == now.year) return DateFormat('MMM d').format(time);
    return DateFormat('d/M/yy').format(time);
  }

  /// Bubble timestamp.
  static String message(DateTime time) => DateFormat('h:mm a').format(time);

  /// Date separator label.
  static String separator(DateTime date) {
    final now = DateTime.now();
    final days = _day(now).difference(_day(date)).inDays;
    if (days == 0) return AppStrings.today;
    if (days == 1) return AppStrings.yesterday;
    if (days < 7) return DateFormat('EEEE').format(date);
    if (date.year == now.year) return DateFormat('EEE, MMM d').format(date);
    return DateFormat('MMM d, yyyy').format(date);
  }
}
