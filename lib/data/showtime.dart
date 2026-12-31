import 'package:cloud_firestore/cloud_firestore.dart';

class Showtime {
  final String id;
  final String movieId;
  final String movieTitle;
  final String hall;
  final String showDate;
  final String showTime;
  final int timeIndex;
  final String date;
  final String time;
  final bool bookingAvailable;

  const Showtime({
    required this.id,
    required this.movieId,
    required this.movieTitle,
    required this.hall,
    required this.showDate,
    required this.showTime,
    required this.timeIndex,
    required this.date,
    required this.time,
    this.bookingAvailable = true,
  });

  factory Showtime.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const <String, dynamic>{};
    final showDate = data['showDate'] as String? ?? '';
    final showTime = data['showTime'] as String? ?? '';
    final parsedDate = _parseDisplayDate(showDate);
    final parsedTime = _parseDisplayTime(showTime);
    return Showtime(
      id: doc.id,
      movieId: data['movieId'] as String? ?? '',
      movieTitle: data['movieTitle'] as String? ?? '',
      hall: data['hall'] as String? ?? 'Hall 2',
      showDate: showDate,
      showTime: showTime,
      timeIndex: (data['timeIndex'] as num?)?.toInt() ?? 0,
      date: data['date'] as String? ?? (parsedDate == null ? '' : _toIso(parsedDate)),
      time: data['time'] as String? ?? (parsedTime ?? ''),
      bookingAvailable: data['bookingAvailable'] as bool? ?? true,
    );
  }

  int compareTo(Showtime other) {
    final byDate = date.compareTo(other.date);
    if (byDate != 0) return byDate;
    final byTime = time.compareTo(other.time);
    if (byTime != 0) return byTime;
    return id.compareTo(other.id);
  }

  bool get isPast {
    final date = _parseDisplayDate(showDate);
    final time = _parseDisplayTime(showTime);
    if (date == null || time == null) return false;
    final parts = time.split(':');
    final start = DateTime(
      date.year,
      date.month,
      date.day,
      int.parse(parts[0]),
      int.parse(parts[1]),
    );
    return !start.isAfter(DateTime.now());
  }

  static final Map<String, int> _months = {
    'jan': 1,
    'feb': 2,
    'mar': 3,
    'apr': 4,
    'may': 5,
    'jun': 6,
    'jul': 7,
    'aug': 8,
    'sep': 9,
    'oct': 10,
    'nov': 11,
    'dec': 12,
  };

  static DateTime? _parseDisplayDate(String value) {
    final parts = value.trim().split(RegExp(r'\s+'));
    if (parts.length != 3) return null;
    final day = int.tryParse(parts[0]);
    final month = _months[parts[1].substring(0, 3).toLowerCase()];
    final year = int.tryParse(parts[2]);
    if (day == null || month == null || year == null) return null;
    return DateTime(year, month, day);
  }

  static String? _parseDisplayTime(String value) {
    final match = RegExp(r'^(\d{1,2}):(\d{2})\s*(AM|PM)$')
        .firstMatch(value.trim().toUpperCase());
    if (match == null) return null;
    var hour = int.parse(match.group(1)!);
    final minute = int.parse(match.group(2)!);
    final meridiem = match.group(3)!;
    if (meridiem == 'PM' && hour != 12) hour += 12;
    if (meridiem == 'AM' && hour == 12) hour = 0;
    return '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
  }

  static String _toIso(DateTime date) {
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '${date.year.toString().padLeft(4, '0')}-$month-$day';
  }
}