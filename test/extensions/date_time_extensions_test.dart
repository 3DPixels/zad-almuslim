import 'package:flutter_test/flutter_test.dart';
import 'package:project_azkar/extensions/date_time_extensions.dart';

void main() {
  test('toHijriCalendar shifts forward and backward accurately across day/month bounds', () {
    // 2026-02-18 in Umm al-Qura corresponds to 1 Ramadan 1447 (verify dynamically via offset)
    final base = DateTime(2026, 2, 20);
    final baseHijri = base.toHijriCalendar();
    final minusTwo = base.toHijriCalendar(offsetDays: -2);
    final plusTwo = base.toHijriCalendar(offsetDays: 2);

    expect(base.toHijriString(), isNotEmpty);
    expect(minusTwo.hDay, isNot(equals(baseHijri.hDay)));
    expect(plusTwo.hDay, isNot(equals(baseHijri.hDay)));
  });

  test('isRamadan detects Ramadan and responds to forward/backward offsets at month boundary', () {
    // Mid-Ramadan 1447 is definitely Ramadan; mid-Shawwal/June 2026 is not.
    expect(DateTime(2026, 2, 25).isRamadan(), isTrue);
    expect(DateTime(2026, 6, 1).isRamadan(), isFalse);

    // Find exact 1 Ramadan 1447 by scanning Feb 16..20, 2026
    late DateTime firstRamadan;
    for (int day = 15; day <= 21; day++) {
      final candidate = DateTime(2026, 2, day);
      final cal = candidate.toHijriCalendar();
      if (cal.hMonth == 9 && cal.hDay == 1) {
        firstRamadan = candidate;
        break;
      }
    }

    // 1 Ramadan with -1 day offset falls back into Sha'ban (not Ramadan)
    expect(firstRamadan.isRamadan(offsetDays: 0), isTrue);
    expect(firstRamadan.isRamadan(offsetDays: -1), isFalse);

    // Day before 1 Ramadan with +1 day offset enters Ramadan
    final dayBefore = DateTime(
      firstRamadan.year,
      firstRamadan.month,
      firstRamadan.day - 1,
    );
    expect(dayBefore.isRamadan(offsetDays: 0), isFalse);
    expect(dayBefore.isRamadan(offsetDays: 1), isTrue);
  });

  test('out-of-range years fail safely without throwing', () {
    expect(DateTime(1900, 1, 1).isRamadan(), isFalse);
    expect(DateTime(1900, 1, 1).toHijriString(), '');
  });

  test('format12Hour formats midnight, morning, noon, and afternoon into Arabic 12-hour time', () {
    expect(DateTime(2026, 6, 1, 0, 5).format12Hour(), '12:05 ص');
    expect(DateTime(2026, 6, 1, 4, 55).format12Hour(), '4:55 ص');
    expect(DateTime(2026, 6, 1, 12, 0).format12Hour(), '12:00 م');
    expect(DateTime(2026, 6, 1, 16, 30).format12Hour(), '4:30 م');
  });
}
