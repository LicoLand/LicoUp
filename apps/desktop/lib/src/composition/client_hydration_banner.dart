import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:licoup/src/composition/client_hydration.dart';
import 'package:licoup/src/contracts/presentation/semantic_destination.dart';
import 'package:licoup/src/frontend/binding/projection_builder.dart';
import 'package:licoup/src/frontend/l10n/lico_strings.dart';
import 'package:licoup/src/presentation/shell/shell_binding.dart';
import 'package:licoup/src/presentation/shell/shell_intent.dart';
import 'package:licoup/src/presentation/shell/shell_projection.dart';

/// Keeps the shell mounted. A shared storage failure is visible from any tab;
/// a feature failure appears only on its own destination.
class ClientHydrationBanner extends ConsumerWidget {
  const ClientHydrationBanner({
    super.key,
    required this.binding,
    required this.chooseRoot,
  });

  final ShellBinding binding;
  final Future<void> Function(BuildContext) chooseRoot;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lifecycle = ref.watch(shellHydrationProvider);
    final phase = lifecycle.value;
    final failures = <HydrationPanel>{};
    if (phase != null) {
      for (final panel in HydrationPanel.values) {
        if (panel == HydrationPanel.gateway && phase != HydrationPhase.ready) {
          continue;
        }
        if (ref.watch(panelHydrationProvider(panel)).hasError) {
          failures.add(panel);
        }
      }
    }
    if (!lifecycle.hasError && failures.isEmpty) return const SizedBox.shrink();
    return ProjectionBuilder<NavigationProjection, ClientSection>(
      source: binding.navigation,
      select: (value) => value.destination,
      builder: (context, section) {
        final strings = LicoStrings.of(context);
        final panel = switch (section) {
          ClientSection.agents => HydrationPanel.conversations,
          ClientSection.agentHub => HydrationPanel.catalog,
          ClientSection.models => HydrationPanel.gateway,
          _ => null,
        };
        if (!lifecycle.hasError && !failures.contains(panel)) {
          return const SizedBox.shrink();
        }
        final missingRoot =
            lifecycle.error is HydrationFailure &&
            (lifecycle.error as HydrationFailure).step == 'client_storage_root';
        final message = missingRoot
            ? strings.localized(
                'dataRootUnavailable',
                strings.isChinese ? '无法访问数据目录。' : 'Data folder unavailable.',
              )
            : lifecycle.hasError
            ? strings.localized(
                'localDataUnavailable',
                strings.isChinese
                    ? '无法加载本地数据。'
                    : 'Local data could not be loaded.',
              )
            : '${switch (panel!) {
                HydrationPanel.conversations => strings.conversations,
                HydrationPanel.catalog => strings.agentHub,
                HydrationPanel.gateway => strings.modelGateway,
              }}: ${strings.unavailable}';
        return Material(
          color: Theme.of(context).colorScheme.errorContainer,
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                children: [
                  Semantics(liveRegion: true, child: Text(message)),
                  TextButton(
                    key: const Key('hydration-retry'),
                    onPressed: () => lifecycle.hasError
                        ? ref.invalidate(shellHydrationProvider)
                        : ref.invalidate(panelHydrationProvider(panel!)),
                    child: Text(strings.retry),
                  ),
                  if (missingRoot)
                    TextButton(
                      onPressed: () => chooseRoot(context),
                      child: Text(strings.chooseExistingDataHome),
                    ),
                  if (section != ClientSection.settings)
                    TextButton(
                      onPressed: () => binding.intents.send(
                        const SelectShellDestination(ClientSection.settings),
                      ),
                      child: Text(strings.openSettings),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
