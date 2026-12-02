import 'package:hijri/hijri_calendar.dart';

/// Adds Hijri calendar conversion, formatting, and Ramadan detection with optional day offsets.
extension HijriDateExtension on DateTime {
  /// Converts this Gregorian [DateTime] shifted by [offsetDays] (`-2..+2`) into an Arabic [HijriCalendar].
  HijriCalendar toHijriCalendar({int offsetDays = 0}) {
    HijriCalendar.setLocal('ar');
    final adjustedDate = DateTime(year, month, day + offsetDays);
    return HijriCalendar.fromDate(adjustedDate);
  }

  /// Formats this date as a localized Arabic Hijri string (e.g., `'٢٠ شعبان ١٤٤٧ هـ'`)
  String toHijriString({int offsetDays = 0}) {
    // Guard against RangeError for dates outside the hijri package's 1937-2077 table.
    try {
      return toHijriCalendar(offsetDays: offsetDays).toFormat("dd MMMM yyyy هـ");
    } catch (_) {
      return '';
    }
  }

  /// Returns `true` if this date (adjusted by [offsetDays]) falls in Ramadan (Hijri month 9).
  bool isRamadan({int offsetDays = 0}) {
    // Safely check Hijri month 9, returning false if outside supported table bounds.
    try {
      return toHijriCalendar(offsetDays: offsetDays).hMonth == 9;
    } catch (_) {
      return false;
    }
  }
}

/// Formats a [DateTime] into a compact Arabic 12-hour clock string for prayer cards and notifications.
extension Format12HourExt on DateTime {
  /// Formats this time as `'h:mm ص'` or `'h:mm م'`.
  String format12Hour() {
    // Convert 24-hour clock into 12-hour components with Arabic AM/PM suffix.
    final int hour12 = hour % 12 == 0 ? 12 : hour % 12; // 12-hour clock hour (1..12).
    final String minutes = minute.toString().padLeft(2, '0'); // Zero-padded two-digit minute.
    final String period = hour < 12 ? 'ص' : 'م'; // Arabic morning ('ص') or evening ('م') indicator.
    return '$hour12:$minutes $period';
  }
}
