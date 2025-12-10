import 'dart:async';
import 'dart:convert';
import 'package:flutter/services.dart';

class CpuTimes {
  final double userMs;
  final double systemMs;

  CpuTimes({
    required this.userMs,
    required this.systemMs,
  });

  factory CpuTimes.fromMap(Map<dynamic, dynamic> map) {
    return CpuTimes(
      userMs: (map['userMs'] as num).toDouble(),
      systemMs: (map['systemMs'] as num).toDouble(),
    );
  }
}

class PerfResult<T> {
  final String label;
  final T result;
  final Duration wallClock;
  final double userCpuDeltaMs;
  final double systemCpuDeltaMs;

  PerfResult({
    required this.label,
    required this.result,
    required this.wallClock,
    required this.userCpuDeltaMs,
    required this.systemCpuDeltaMs,
  });

  double get wallClockMs => wallClock.inMicroseconds / 1000.0;

  @override
  String toString() {
    return '[PerfResult $label]: '
        'wallClockMs=$wallClockMs, '
        'userCpuDeltaMs=$userCpuDeltaMs, '
        'systemCpuDeltaMs=$systemCpuDeltaMs';
  }
}

/// Talk to native code via MethodChannel.
/// On Windows we’ll implement "perf_metrics" in C++.
class PerfPlatform {
  static const MethodChannel _channel = MethodChannel('perf_metrics');

  static Future<CpuTimes> getCpuTimes() async {
    final raw =
        await _channel.invokeMethod<Map<dynamic, dynamic>>('getCpuTimes');
    if (raw == null) {
      throw StateError('getCpuTimes returned null');
    }
    return CpuTimes.fromMap(raw);
  }
}


/// Measure wall-clock + CPU deltas for an async workload.
Future<PerfResult<T>> measurePerf<T>({
  required String label,
  required Future<T> Function() workload,
}) async {
  // CPU before
  final cpuBefore = await PerfPlatform.getCpuTimes();

  // Wall clock
  final sw = Stopwatch()..start();
  final result = await workload();
  sw.stop();

  // CPU after
  final cpuAfter = await PerfPlatform.getCpuTimes();

  final userDelta = cpuAfter.userMs - cpuBefore.userMs;
  final systemDelta = cpuAfter.systemMs - cpuBefore.systemMs;

  final perfResult = PerfResult<T>(
    label: label,
    result: result,
    wallClock: sw.elapsed,
    userCpuDeltaMs: userDelta,
    systemCpuDeltaMs: systemDelta,
  );

  // ignore: avoid_print
  print(perfResult);

  return perfResult;
}

/// Example workload that’s easy to mirror in React Native later.
Future<void> exampleWorkload() async {
  int acc = 0;
  for (var i = 0; i < 2000000; i++) {
    acc = (acc + i) ^ 0xAAAA;
  }

  final list = List.generate(100000, (i) => {'index': i, 'value': acc ^ i});

  final jsonStr = jsonEncode(list);
  final decoded = jsonDecode(jsonStr) as List<dynamic>;

  if (decoded.length != list.length) {
    throw StateError('Decoded length mismatch');
  }
}
