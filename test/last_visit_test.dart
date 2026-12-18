import 'package:challenge_tracker/last_visit.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('counts calendar days, not 24-hour periods', () {
    expect(
      calendarDaysBetween(DateTime(2026, 12, 8, 23), DateTime(2026, 12, 18, 1)),
      10,
    );
  });

  test('labels days in Arabic', () {
    expect(daysAgoLabel(1), 'أمس');
    expect(daysAgoLabel(2), 'منذ يومين');
    expect(daysAgoLabel(10), 'منذ 10 أيام');
    expect(daysAgoLabel(11), 'منذ 11 يومًا');
  });
}
