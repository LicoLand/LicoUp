import 'package:flutter_riverpod/flutter_riverpod.dart';

enum HydrationPhase { admitted, ready }

enum HydrationPanel { conversations, catalog, gateway }

final class HydrationFailure implements Exception {
  const HydrationFailure(this.step);
  final String step;
}

/// Scoped to one data-home composition. Providers never own a second copy of
/// mutable feature state: each port updates the feature's existing controller.
final class ClientHydrationPorts {
  const ClientHydrationPorts({
    required this.lifecycle,
    required this.conversations,
    required this.catalog,
    required this.gateway,
  });

  final Future<void> Function(void Function() admitted) lifecycle;
  final Future<void> Function() conversations;
  final Future<void> Function() catalog;
  final Future<void> Function() gateway;
}

final hydrationPortsProvider = Provider<ClientHydrationPorts>(
  (_) => throw StateError('hydration_ports_not_bound'),
  dependencies: const [],
);

Duration? _manualRetry(int count, Object error) => null;

final shellHydrationProvider =
    AsyncNotifierProvider<ShellHydration, HydrationPhase>(
      ShellHydration.new,
      dependencies: [hydrationPortsProvider, panelHydrationProvider],
      retry: _manualRetry,
    );

class ShellHydration extends AsyncNotifier<HydrationPhase> {
  @override
  Future<HydrationPhase> build() async {
    final owner = ref;
    final ports = owner.watch(hydrationPortsProvider);
    await Future<void>.microtask(() async {
      if (!owner.mounted) return;
      await ports.lifecycle(() {
        if (!owner.mounted) return;
        owner.read(panelHydrationProvider(HydrationPanel.conversations));
        owner.read(panelHydrationProvider(HydrationPanel.catalog));
        state = const AsyncData(HydrationPhase.admitted);
      });
    });
    return HydrationPhase.ready;
  }
}

final panelHydrationProvider = FutureProvider.family<void, HydrationPanel>(
  (ref, panel) async {
    final ports = ref.watch(hydrationPortsProvider);
    await Future<void>.value();
    if (!ref.mounted) return;
    await switch (panel) {
      HydrationPanel.conversations => ports.conversations(),
      HydrationPanel.catalog => ports.catalog(),
      HydrationPanel.gateway => ports.gateway(),
    };
  },
  dependencies: [hydrationPortsProvider],
  retry: _manualRetry,
);
