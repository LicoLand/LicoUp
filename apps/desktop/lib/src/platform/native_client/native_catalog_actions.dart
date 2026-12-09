import 'package:licoup/src/platform/native_client/native_cli_ports.dart';

/// Routes catalog payloads through the structured `catalog.*` RPC methods.
final class NativeCatalogActions {
  const NativeCatalogActions({
    required NativeStdioRpcTransport stdioRpcTransport,
  }) : _stdioRpcTransport = stdioRpcTransport;

  static const _allowedOperations = {
    'status',
    'invalidate',
    'refresh',
    'receipt',
    'purge',
    'reconnect',
    'list',
    'observe',
  };

  final NativeStdioRpcTransport _stdioRpcTransport;

  Stream<Map<String, dynamic>> observe(String partitionKey) {
    final transport = _stdioRpcTransport;
    if (transport is NativeCatalogObservationTransport) {
      return (transport as NativeCatalogObservationTransport).observeCatalog(
        partitionKey,
      );
    }
    return Stream.error(
      const LicoClientRpcException('subscription_unavailable'),
    );
  }

  Future<Map<String, dynamic>> execute(
    String operation, {
    Map<String, dynamic> params = const {},
  }) {
    if (!_allowedOperations.contains(operation)) {
      return Future<Map<String, dynamic>>.error(
        const FormatException('catalog_operation_unsupported'),
      );
    }
    return _stdioRpcTransport.executeStructured('catalog.$operation', params);
  }
}
