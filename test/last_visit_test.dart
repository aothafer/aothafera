import 'package:challenge_tracker/last_visit.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('counts calendar days, not 24-hour periods', () {
    expect(
      calendarDaysBetween(DateTime(2026, 12, 8, 23), DateTime(2026, 12, 18, 1)),
      10,
    );
  });

  test('shows the time today and the date on earlier days', () {
    final now = DateTime(2026, 12, 18, 3, 30);
    expect(
      lastVisitMessage(DateTime(2026, 12, 18, 3, 29), now),
      'آخر مرة كنت هنا: اليوم الساعة 3:29 ص',
    );
    expect(
      lastVisitMessage(DateTime(2026, 12, 8, 20, 5), now),
      'آخر مرة كنت هنا: الثلاثاء 8 ديسمبر 2026 الساعة 8:05 م (منذ 10 أيام)',
    );
  });

  test('labels days in Arabic', () {
    expect(daysAgoLabel(1), 'أمس');
    expect(daysAgoLabel(2), 'منذ يومين');
    expect(daysAgoLabel(10), 'منذ 10 أيام');
    expect(daysAgoLabel(11), 'منذ 11 يومًا');
  });
}
