import 'package:flutter/material.dart';
import 'perf_benchmark.dart';

void main() {
  runApp(const PerfApp());
}

class PerfApp extends StatelessWidget {
  const PerfApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Flutter Perf Benchmark',
      theme: ThemeData(
        colorSchemeSeed: Colors.blue,
        useMaterial3: true,
      ),
      home: const PerfHomePage(),
    );
  }
}

class PerfHomePage extends StatefulWidget {
  const PerfHomePage({super.key});

  @override
  State<PerfHomePage> createState() => _PerfHomePageState();
}

class _PerfHomePageState extends State<PerfHomePage> {
  bool _isRunning = false;
  PerfResult<void>? _lastResult;

  Future<void> _runBenchmark() async {
    if (_isRunning) return;
    setState(() {
      _isRunning = true;
      _lastResult = null;
    });

    try {
      final result = await measurePerf<void>(
        label: 'example_workload',
        workload: exampleWorkload,
      );
      setState(() {
        _lastResult = result;
      });
    } catch (e) {
      // ignore: avoid_print
      print('Benchmark error: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error during benchmark: $e')),
      );
    } finally {
      setState(() {
        _isRunning = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final result = _lastResult;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Flutter Perf Benchmark'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'This runs a CPU-heavy workload and measures:',
              style: TextStyle(fontSize: 16),
            ),
            const SizedBox(height: 8),
            const Text('• Wall-clock time'),
            const Text('• User CPU time'),
            const Text('• System CPU time'),
            const SizedBox(height: 24),
            Center(
              child: ElevatedButton(
                onPressed: _isRunning ? null : _runBenchmark,
                child: _isRunning
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Run benchmark'),
              ),
            ),
            const SizedBox(height: 24),
            if (result != null) ...[
              const Text(
                'Last run:',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              const SizedBox(height: 8),
              Text('Label: ${result.label}'),
              Text('Wall clock: ${result.wallClockMs.toStringAsFixed(2)} ms'),
              Text('User CPU: ${result.userCpuDeltaMs.toStringAsFixed(2)} ms'),
              Text('System CPU: ${result.systemCpuDeltaMs.toStringAsFixed(2)} ms'),
            ],
          ],
        ),
      ),
    );
  }
}
