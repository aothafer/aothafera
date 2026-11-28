# Performance checks

Run the repeatable data and model workload benchmarks with:

```bash
flutter test test/performance_load_test.dart
```

The test reports encode time, decode and model restoration time, repeated model
calculation time, provider file load and persist time, JSON size, and the number
of reminder occurrences represented by the dataset. It uses 100, 1,000, and
3,000 challenges with 12 logs each, plus a 1,000 challenge file with 20 logs
each for the provider load and save path. Times are reported instead of being
hard pass/fail limits because CI and developer machines vary considerably.

These are local data benchmarks. The reminder occurrence count measures the
growth in scheduled work, but the test does not call Android's AlarmManager or
the real notification plugin. Measure notification scheduling on a physical
Android device, since plugin and OS scheduling costs cannot be represented by a
unit test.

The current app stores data on one device and has no accounts, shared backend,
or synchronization service. As a result, concurrent user load does not affect
this app's local data path and cannot be load-tested until a shared service is
introduced. Each installed copy can be benchmarked with the same local dataset.
