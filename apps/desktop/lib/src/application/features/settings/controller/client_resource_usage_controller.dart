import 'package:licoup/src/contracts/agent_resource_usage_models.dart';

const int clientResourceUsageMaxSamples = 180;

/// One sampled point. Delta fields are the deltas from the previous sample;
/// the first sample carries zero deltas and a zero interval.
final class ClientResourceUsageSample {
  const ClientResourceUsageSample({
    required this.at,
    required this.rssBytes,
    required this.deltaReadBytes,
    required this.deltaWriteBytes,
    required this.interval,
  });

  final DateTime at;
  final int rssBytes;
  final int deltaReadBytes;
  final int deltaWriteBytes;
  final Duration interval;
}

/// Client history within the shared native resource scan. This owner never polls.
final class ClientResourceUsageController {
  ClientResourceUsageController({this.supported = true});

  final bool supported;
  int? _totalMemoryBytes;
  int? _lastReadBytes;
  int? _lastWriteBytes;
  int _sessionReadBytes = 0;
  int _sessionWriteBytes = 0;
  final List<ClientResourceUsageSample> _samples = [];

  List<ClientResourceUsageSample> get samples => List.unmodifiable(_samples);
  ClientResourceUsageSample? get latest => _samples.lastOrNull;
  int get sessionReadBytes => _sessionReadBytes;
  int get sessionWriteBytes => _sessionWriteBytes;
  int? get totalMemoryBytes => _totalMemoryBytes;

  void recordReading(
    ClientProcessResourceUsage? reading, {
    required DateTime at,
    int? totalMemoryBytes,
  }) {
    if (!supported) return;
    _totalMemoryBytes = totalMemoryBytes;
    if (reading == null) return;
    final previous = latest;
    final interval = at.difference(previous?.at ?? at);
    final deltaRead = _delta(reading.diskReadBytes, _lastReadBytes);
    final deltaWrite = _delta(reading.diskWriteBytes, _lastWriteBytes);
    _lastReadBytes = reading.diskReadBytes;
    _lastWriteBytes = reading.diskWriteBytes;
    _sessionReadBytes += deltaRead;
    _sessionWriteBytes += deltaWrite;
    _samples.add(
      ClientResourceUsageSample(
        at: at,
        rssBytes: reading.rssBytes,
        deltaReadBytes: deltaRead,
        deltaWriteBytes: deltaWrite,
        interval: interval.isNegative ? Duration.zero : interval,
      ),
    );
    if (_samples.length > clientResourceUsageMaxSamples) _samples.removeAt(0);
  }

  int _delta(int? value, int? previous) =>
      value == null || previous == null || value < previous
      ? 0
      : value - previous;
}
