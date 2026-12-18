import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import 'theme.dart';

/// يحفظ تاريخ آخر مرة فُتح فيها التطبيق قبل اليوم.
class LastVisitTracker {
  LastVisitTracker._();
  static final LastVisitTracker instance = LastVisitTracker._();

  /// آخر يوم زيارة سابق، أو null في أول استخدام.
  final ValueNotifier<DateTime?> previousVisit = ValueNotifier(null);

  Future<void> _queue = Future<void>.value();

  /// يُستدعى عند فتح التطبيق وعند الرجوع إليه وعند مغادرته.
  Future<void> recordVisit() => _queue = _queue.then((_) => _record());

  Future<void> _record() async {
    try {
      final directory = await getApplicationDocumentsDirectory();
      final file = File(
        '${directory.path}${Platform.pathSeparator}last_visit.txt',
      );
      // السطر الأول: آخر فتح. السطر الثاني: آخر يوم زيارة قبله.
      final lines = await file.exists()
          ? await file.readAsLines()
          : const <String>[];
      final last = lines.isEmpty ? null : DateTime.tryParse(lines.first);
      var previous = lines.length < 2 ? null : DateTime.tryParse(lines[1]);
      final now = DateTime.now();
      if (last != null && !DateUtils.isSameDay(last, now)) previous = last;
      await file.writeAsString(
        '${now.toIso8601String()}\n${previous?.toIso8601String() ?? ''}',
        flush: true,
      );
      previousVisit.value = previous;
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

class LastVisitBanner extends StatelessWidget {
  const LastVisitBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<DateTime?>(
      valueListenable: LastVisitTracker.instance.previousVisit,
      builder: (context, previous, _) {
        if (previous == null) return const SizedBox.shrink();
        final days = calendarDaysBetween(previous, DateTime.now());
        if (days < 1) return const SizedBox.shrink();
        return Container(
          width: double.infinity,
          margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Text(
            'آخر مرة كنت هنا: ${_weekdays[previous.weekday - 1]} '
            '${previous.day} ${_months[previous.month - 1]} ${previous.year} '
            '(${daysAgoLabel(days)})',
            textAlign: TextAlign.center,
          ),
        );
      },
    );
  }

  static const _months = [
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

  static const _weekdays = [
    'الاثنين',
    'الثلاثاء',
    'الأربعاء',
    'الخميس',
    'الجمعة',
    'السبت',
    'الأحد',
  ];
}
