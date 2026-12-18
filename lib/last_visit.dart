import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import 'theme.dart';

/// يحفظ وقت آخر استخدام للتطبيق.
class LastVisitTracker {
  LastVisitTracker._();
  static final LastVisitTracker instance = LastVisitTracker._();

  /// وقت الزيارة السابقة، أو null في أول استخدام.
  final ValueNotifier<DateTime?> previousVisit = ValueNotifier(null);

  Future<void> _queue = Future<void>.value();

  /// يُستدعى عند فتح التطبيق وعند الرجوع إليه.
  Future<void> recordOpen() => _enqueue(showPrevious: true);

  /// يُستدعى عند مغادرة التطبيق.
  Future<void> recordLeave() => _enqueue(showPrevious: false);

  Future<void> _enqueue({required bool showPrevious}) =>
      _queue = _queue.then((_) => _record(showPrevious));

  Future<void> _record(bool showPrevious) async {
    try {
      final directory = await getApplicationDocumentsDirectory();
      final file = File(
        '${directory.path}${Platform.pathSeparator}last_visit.txt',
      );
      final lines = await file.exists()
          ? await file.readAsLines()
          : const <String>[];
      final last = lines.isEmpty ? null : DateTime.tryParse(lines.first);
      final now = DateTime.now();
      // الرجوع خلال أقل من دقيقة (كنافذة طلب الإذن) ليس زيارة جديدة.
      if (showPrevious &&
          last != null &&
          (previousVisit.value == null ||
              now.difference(last) >= const Duration(minutes: 1))) {
        previousVisit.value = last;
      }
      await file.writeAsString(now.toIso8601String(), flush: true);
    } catch (error) {
      debugPrint('Could not record last visit: $error');
    }
  }
}

/// عدد أيام التقويم بين تاريخين، دون تأثر بالتوقيت الصيفي.
int calendarDaysBetween(DateTime from, DateTime to) => DateTime.utc(
  to.year,
  to.month,
  to.day,
).difference(DateTime.utc(from.year, from.month, from.day)).inDays;

String daysAgoLabel(int days) {
  if (days == 1) return 'أمس';
  if (days == 2) return 'منذ يومين';
  if (days <= 10) return 'منذ $days أيام';
  return 'منذ $days يومًا';
}

String lastVisitMessage(DateTime previous, DateTime now) {
  final days = calendarDaysBetween(previous, now);
  final hour = previous.hour % 12 == 0 ? 12 : previous.hour % 12;
  final minute = previous.minute.toString().padLeft(2, '0');
  final time = 'الساعة $hour:$minute ${previous.hour < 12 ? 'ص' : 'م'}';
  if (days <= 0) return 'آخر مرة كنت هنا: اليوم $time';
  return 'آخر مرة كنت هنا: ${_weekdays[previous.weekday - 1]} '
      '${previous.day} ${_months[previous.month - 1]} ${previous.year} '
      '$time (${daysAgoLabel(days)})';
}

class LastVisitBanner extends StatelessWidget {
  const LastVisitBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<DateTime?>(
      valueListenable: LastVisitTracker.instance.previousVisit,
      builder: (context, previous, _) {
        if (previous == null) return const SizedBox.shrink();
        final message = lastVisitMessage(previous, DateTime.now());
        return Container(
          width: double.infinity,
          margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Text(message, textAlign: TextAlign.center),
        );
      },
    );
  }
}

const _months = [
  'يناير',
  'فبراير',
  'مارس',
  'أبريل',
  'مايو',
  'يونيو',
  'يوليو',
  'أغسطس',
  'سبتمبر',
  'أكتوبر',
  'نوفمبر',
  'ديسمبر',
];

const _weekdays = [
  'الاثنين',
  'الثلاثاء',
  'الأربعاء',
  'الخميس',
  'الجمعة',
  'السبت',
  'الأحد',
];
