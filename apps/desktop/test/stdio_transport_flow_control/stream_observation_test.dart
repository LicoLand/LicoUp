import 'package:flutter_test/flutter_test.dart';
import 'package:licoup/src/platform/native_client/stream_observation.dart';

/// The transport reports its bounded phases to one optional observation port.
/// The port fails closed without an installed backend, refuses oversized or
/// identifying records instead of truncating them, keeps only a bounded window
/// and drops under pressure, while the transport itself never depends on it.
void main() {
  test('an uninstalled port refuses every phase and holds no record', () {
    final port = StreamObservationPort();

    expect(port.isInstalled, isFalse);
    for (final phase in StreamObservationPhase.values) {
      final admission = port.observe(
        phase: phase,
        sizeBytes: 1024,
        correlationId: 'request-1',
      );
      expect(
        admission,
        isA<StreamObservationRefused>(),
        reason: 'phase $phase must be refused without a backend',
      );
      expect(
        (admission as StreamObservationRefused).reason,
        StreamObservationRefusal.noBackend,
      );
    }
    expect(port.retainedRecords, isEmpty);
    expect(port.retainedCount, 0);
    expect(port.retainedBytes, 0);
    expect(port.evictedCount, 0);
  });

  test('oversized and identifying records are refused, never truncated', () {
    final backend = _RecordingBackend();
    final port = StreamObservationPort(
      maxRecordBytes: 4096,
      maxCorrelationChars: 16,
      maxRetainedRecords: 8,
      maxRetainedBytes: 32 * 1024,
    );
    port.installBackend(backend);

    expect(
      _refusal(
        port.observe(
          phase: StreamObservationPhase.decode,
          sizeBytes: 4097,
          correlationId: 'request-1',
        ),
      ),
      StreamObservationRefusal.oversizedRecord,
    );
    expect(
      _refusal(
        port.observe(
          phase: StreamObservationPhase.dispatch,
          sizeBytes: 64,
          correlationId: 'request-1',
          privacy: StreamObservationPrivacy.identifying,
        ),
      ),
      StreamObservationRefusal.identifyingRecord,
    );
    expect(
      _refusal(
        port.observe(
          phase: StreamObservationPhase.install,
          sizeBytes: 64,
          correlationId: 'x' * 17,
        ),
      ),
      StreamObservationRefusal.oversizedCorrelation,
    );
    expect(
      backend.received,
      isEmpty,
      reason: 'a refused record never reaches the installed backend',
    );
    expect(port.retainedCount, 0);
    expect(port.evictedCount, 0);

    // A record exactly at each bound is admitted, not trimmed to fit.
    final admitted = port.observe(
      phase: StreamObservationPhase.decode,
      sizeBytes: 4096,
      correlationId: 'x' * 16,
    );
    expect(admitted, isA<StreamObservationAdmitted>());
    expect(backend.received.single.sizeBytes, 4096);
    expect(backend.received.single.correlationId.length, 16);
  });

  test('the bounded window evicts its oldest records under pressure', () {
    final backend = _RecordingBackend();
    final port = StreamObservationPort(
      maxRecordBytes: 64,
      maxCorrelationChars: 16,
      maxRetainedRecords: 3,
      maxRetainedBytes: 100,
    );
    port.installBackend(backend);

    for (var index = 0; index < 6; index += 1) {
      final admission =
          port.observe(
                phase: StreamObservationPhase.acquisition,
                sizeBytes: 40,
                correlationId: 'request-$index',
              )
              as StreamObservationAdmitted;
      expect(admission.retainedCount, lessThanOrEqualTo(3));
      expect(admission.retainedBytes, lessThanOrEqualTo(100));
    }

    expect(port.retainedCount, lessThanOrEqualTo(3));
    expect(port.retainedBytes, lessThanOrEqualTo(100));
    expect(
      port.evictedCount,
      4,
      reason: 'each pressured admission dropped its oldest retained record',
    );
    expect(port.retainedRecords.map((record) => record.correlationId), [
      'request-4',
      'request-5',
    ]);
    expect(
      backend.received.map((record) => record.correlationId),
      [
        'request-0',
        'request-1',
        'request-2',
        'request-3',
        'request-4',
        'request-5',
      ],
      reason: 'the backend receives every admitted record in order',
    );
    expect(
      _refusal(
        port.observe(
          phase: StreamObservationPhase.decode,
          sizeBytes: 65,
          correlationId: 'request-6',
        ),
      ),
      StreamObservationRefusal.oversizedRecord,
    );
    expect(port.retainedCount, lessThanOrEqualTo(3));
  });
}

final class _RecordingBackend implements StreamObservationBackend {
  final List<StreamObservationRecord> received = [];

  @override
  void acceptStreamObservation(StreamObservationRecord record) =>
      received.add(record);
}

StreamObservationRefusal _refusal(StreamObservationAdmission admission) {
  expect(admission, isA<StreamObservationRefused>());
  return (admission as StreamObservationRefused).reason;
}
