import 'package:flutter_test/flutter_test.dart';
import 'package:licoup/src/application/features/settings/controller/client_resource_usage_controller.dart';
import 'package:licoup/src/contracts/agent_resource_usage_models.dart';

ClientProcessResourceUsage reading(int rss, {int? read, int? write}) =>
    ClientProcessResourceUsage(
      pid: 42,
      name: 'Client',
      rssBytes: rss,
      diskReadBytes: read,
      diskWriteBytes: write,
    );

void main() {
  final start = DateTime.utc(2026, 1, 1);
  test('first RSS is available immediately with zero deltas and interval', () {
    final client = ClientResourceUsageController();
    client.recordReading(
      reading(100, read: 1000, write: 2000),
      at: start,
      totalMemoryBytes: 2048,
    );
    final first = client.samples.single;
    expect(first.rssBytes, 100);
    expect(first.interval, Duration.zero);
    expect(first.deltaReadBytes, 0);
    expect(first.deltaWriteBytes, 0);
    expect(client.totalMemoryBytes, 2048);
    client.recordReading(
      reading(120, read: 1600, write: 2100),
      at: start.add(const Duration(seconds: 5)),
    );
    expect(client.latest!.rssBytes, 120);
    expect(client.latest!.interval, const Duration(seconds: 5));
    expect(client.sessionReadBytes, 600);
    expect(client.sessionWriteBytes, 100);
  });

  test('unavailable and reset counters cannot inflate session totals', () {
    final client = ClientResourceUsageController();
    for (final sample in [
      reading(10),
      reading(12, read: 900, write: 1200),
      reading(14, read: 100, write: 40),
      reading(16, read: 120, write: 45),
    ]) {
      client.recordReading(sample, at: start);
    }
    expect(client.sessionReadBytes, 20);
    expect(client.sessionWriteBytes, 5);
  });

  test('reads host capacity even when no client is reported', () {
    final client = ClientResourceUsageController();
    client.recordReading(null, at: start, totalMemoryBytes: 8192);
    expect(client.samples, isEmpty);
    expect(client.totalMemoryBytes, 8192);
  });

  test('retains bounded history and clamps a backwards clock', () {
    final client = ClientResourceUsageController();
    for (var i = 0; i <= clientResourceUsageMaxSamples; i++) {
      client.recordReading(
        reading(i),
        at: start.subtract(Duration(seconds: i)),
      );
    }
    expect(client.samples.length, clientResourceUsageMaxSamples);
    expect(client.samples.first.rssBytes, 1);
    expect(client.latest!.interval, Duration.zero);
  });

  test('unsupported platforms do not record client samples', () {
    final client = ClientResourceUsageController(supported: false);
    client.recordReading(reading(10), at: start);
    expect(client.supported, isFalse);
    expect(client.samples, isEmpty);
  });
}
