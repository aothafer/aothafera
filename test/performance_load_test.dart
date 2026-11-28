import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart' show DateUtils;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:challenge_tracker/challenge_provider.dart';
import 'package:challenge_tracker/models.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('challenge and log processing scales with larger saved datasets', () {
    for (final count in <int>[100, 1000, 3000]) {
      final source = <Challenge>[
        for (var index = 0; index < count; index++)
          _challenge(index, logCount: 12, remindersEnabled: true),
      ];

      final encodeWatch = Stopwatch()..start();
      final encoded = jsonEncode(<String, Object?>{
        'challenges': source.map((challenge) => challenge.toJson()).toList(),
        'groups': <Object?>[],
        'schedules': <Object?>[],
      });
      encodeWatch.stop();

      final decodeWatch = Stopwatch()..start();
      final decoded = jsonDecode(encoded) as Map<String, dynamic>;
      final restored = (decoded['challenges'] as List<dynamic>)
          .map((item) => Challenge.fromJson(item as Map<String, dynamic>))
          .toList();
      decodeWatch.stop();

      final gettersWatch = Stopwatch()..start();
      var checksum = 0;
      for (final challenge in restored) {
        checksum += challenge.totalDone;
        checksum += challenge.progress.round();
        checksum += challenge.status.index;
      }
      gettersWatch.stop();

      // Count scheduled reminder occurrences as a workload indicator. Native
      // notification plugin calls require a device and are measured separately.
      const daysPerReminder = 30;
      final reminderOccurrences = count * daysPerReminder;
      var reminderPreparationChecksum = 0;
      for (final challenge in restored) {
        for (var day = 0; day < daysPerReminder; day++) {
          reminderPreparationChecksum += challenge.reminder
              .timeForDay(day)
              .hour;
        }
      }

      // Keep assertions about correctness; timings are reported, not hard
      // limits, so slower CI machines do not produce flaky failures.
      expect(restored, hasLength(count));
      expect(checksum, greaterThan(0));
      expect(reminderPreparationChecksum, greaterThanOrEqualTo(0));
      // ignore: avoid_print
      print(
        '[performance] challenges=$count logs=${count * 12} '
        'reminderOccurrences=$reminderOccurrences encodedBytes=${utf8.encode(encoded).length} '
        'encodeMs=${encodeWatch.elapsedMilliseconds} '
        'decodeAndRestoreMs=${decodeWatch.elapsedMilliseconds} '
        'modelCalculationsMs=${gettersWatch.elapsedMilliseconds}',
      );
    }
  });

  test('provider loads and persists a large local data file', () async {
    final directory = await Directory.systemTemp.createTemp(
      'challenge_tracker_performance_',
    );
    const pathProviderChannel = MethodChannel(
      'plugins.flutter.io/path_provider',
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, (call) async {
          if (call.method == 'getApplicationDocumentsDirectory') {
            return directory.path;
          }
          throw PlatformException(
            code: 'unexpected_method',
            message: call.method,
          );
        });

    final dataFile = File(
      '${directory.path}${Platform.pathSeparator}challenge_data.json',
    );
    const challengeCount = 1000;
    final challenges = <Challenge>[
      for (var index = 0; index < challengeCount; index++)
        _challenge(index, logCount: 20, remindersEnabled: false),
    ];
    await dataFile.writeAsString(
      jsonEncode(<String, Object?>{
        'challenges': challenges
            .map((challenge) => challenge.toJson())
            .toList(),
        'groups': <Object?>[],
        'schedules': <Object?>[],
      }),
    );

    final provider = ChallengeProvider();
    try {
      final loadWatch = Stopwatch()..start();
      await provider.load();
      loadWatch.stop();
      expect(provider.challenges, hasLength(challengeCount));
      final cachedVisibleChallenges = provider.visibleChallenges;
      expect(
        identical(cachedVisibleChallenges, provider.visibleChallenges),
        isTrue,
      );
      final trackedChallenge = provider.challenges.first;
      final oldTotal = trackedChallenge.totalDone;

      final persistWatch = Stopwatch()..start();
      await provider.addLog(trackedChallenge.id, 5);
      persistWatch.stop();
      expect(trackedChallenge.totalDone, oldTotal + 5);
      expect(
        identical(cachedVisibleChallenges, provider.visibleChallenges),
        isFalse,
      );
      final persisted =
          jsonDecode(await dataFile.readAsString()) as Map<String, dynamic>;
      final first =
          (persisted['challenges'] as List<dynamic>).first
              as Map<String, dynamic>;
      expect(first['logs'], hasLength(21));

      // ignore: avoid_print
      print(
        '[performance] providerLoadChallenges=$challengeCount '
        'fileBytes=${await dataFile.length()} loadMs=${loadWatch.elapsedMilliseconds} '
        'persistMs=${persistWatch.elapsedMilliseconds}',
      );
    } finally {
      provider.dispose();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(pathProviderChannel, null);
      await directory.delete(recursive: true);
    }
  });
}

Challenge _challenge(
  int index, {
  required int logCount,
  required bool remindersEnabled,
}) {
  final today = DateUtils.dateOnly(DateTime.now());
  final start = today.subtract(const Duration(days: 10));
  final end = today.add(const Duration(days: 20));
  final challenge = Challenge(
    id: 'performance-$index',
    title: 'Challenge $index',
    unit: 'pages',
    targetMin: 1000,
    targetMax: 1500,
    dailyTargetMin: 30,
    dailyTargetMax: 50,
    startDate: start,
    endDate: end,
    colorIndex: index,
    reminder: ReminderSettings(enabled: remindersEnabled),
  );
  for (var log = 0; log < logCount; log++) {
    challenge.addLog(
      LogEntry(
        date: start.add(Duration(days: log % 11)),
        amount: 5 + log,
      ),
    );
  }
  return challenge;
}
