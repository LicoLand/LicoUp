import 'package:licoup/src/frontend/shared/ui/lico_loading_indicator.dart';
import 'package:licoup/src/frontend/shared/ui/lico_radius.dart';
import 'package:flutter/material.dart';

import 'package:presentation_contract/presentation_contract.dart';
import 'package:presentation_flutter/presentation_flutter.dart';

import 'package:licoup/src/frontend/l10n/lico_strings.dart';
import 'package:licoup/src/frontend/layout/layout_destination_presentation.dart';
import 'package:licoup/src/frontend/shared/ui/lico_content_spacing.dart';
import 'package:licoup/src/frontend/features/settings/ui/terminal_command_card.dart';
import 'package:licoup/src/frontend/shared/ui/lico_section_header.dart';
import 'package:licoup/src/frontend/shared/ui/theme.dart';
import 'package:licoup/src/presentation/settings/settings_binding.dart';
import 'package:licoup/src/presentation/settings/settings_intent.dart';
import 'package:licoup/src/presentation/settings/settings_projection.dart';
import 'package:licoup/src/presentation/settings/settings_providers.dart';

/// Settings card: login autostart for the desktop client and background helpers.
final class StartupAutostartCard extends StatefulWidget {
  const StartupAutostartCard({super.key, required this.binding});

  final SettingsBinding binding;

  @override
  State<StartupAutostartCard> createState() => _StartupAutostartCardState();
}

final class _StartupAutostartCardState extends State<StartupAutostartCard> {
  @override
  void initState() {
    super.initState();
    widget.binding.intents.send(const RefreshSettingsAutostart());
  }

  @override
  void didUpdateWidget(StartupAutostartCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.binding, widget.binding)) {
      widget.binding.intents.send(const RefreshSettingsAutostart());
    }
  }

  @override
  Widget build(BuildContext context) {
    return AsyncRegion<SettingsAutostartProjection, IntentSink<SettingsIntent>>(
      source: settingsAutostartInputsProvider,
      actions: widget.binding.intents,
      loading: (_, _) => const SizedBox.shrink(),
      data: (context, projection, _) => _buildProjection(context, projection),
    );
  }

  Widget _buildProjection(
    BuildContext context,
    SettingsAutostartProjection projection,
  ) {
    final colors = context.licoColors;
    final strings = LicoStrings.of(context);
    final presentation = layoutSettingsPresentationOf(context);
    final loading = projection.phase == SettingsAutostartPhase.loading;
    final busy = projection.phase == SettingsAutostartPhase.applying;
    final enabled = projection.supported && !loading && !busy;
    final (message, messageIsError) = switch (projection.result) {
      SettingsAutostartResult.saved => (strings.startupAutostartSaved, false),
      SettingsAutostartResult.loadFailed => (
        strings.startupAutostartLoadFailed,
        true,
      ),
      SettingsAutostartResult.saveFailed => (
        projection.supported
            ? strings.startupAutostartSaveFailed
            : strings.startupAutostartUnsupported,
        true,
      ),
      SettingsAutostartResult.none => (null, false),
    };
    return Column(
      key: const Key('startup-autostart-card'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LicoSectionHeader(
          key: const Key('settings-section-header-startup'),
          title: strings.startupAutostartTitle,
          leading: Icon(
            Icons.rocket_launch_outlined,
            color: colors.textSecondary,
            size: 18,
          ),
          trailing: loading || busy
              ? const SizedBox.square(
                  dimension: 16,
                  child: LicoLoadingIndicator(strokeWidth: 2),
                )
              : null,
          padding: presentation.sectionHeaderPadding,
        ),
        Padding(
          padding: presentation.rowPadding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (message != null) ...[
                const SizedBox(height: 10),
                Text(
                  message,
                  style: TextStyle(
                    color: messageIsError ? colors.error : colors.textMuted,
                    fontSize: 12,
                  ),
                ),
              ] else if (!loading && !projection.supported) ...[
                const SizedBox(height: 10),
                Text(
                  strings.startupAutostartUnsupported,
                  style: TextStyle(color: colors.textMuted, fontSize: 12),
                ),
              ],
              const SizedBox(height: LicoContentSpacing.item),
              _SectionLabel(label: strings.startupDesktopClientSection),
              _RoundedSettingToggleRow(
                key: const Key('startup-desktop-autostart'),
                title: strings.startupDesktopClientAutostart,
                value: projection.desktopEnabled,
                onChanged: !enabled
                    ? null
                    : (value) => widget.binding.intents.send(
                        SetSettingsAutostart(
                          component: SettingsAutostartComponent.desktop,
                          enabled: value,
                          silent: projection.desktopSilent,
                        ),
                      ),
              ),
              Padding(
                padding: const EdgeInsets.only(left: 12),
                child: _RoundedSettingToggleRow(
                  key: const Key('startup-desktop-silent'),
                  title: strings.startupSilentStart,
                  subtitle: strings.startupSilentStartHint,
                  value: projection.desktopSilent,
                  onChanged: !enabled || !projection.desktopEnabled
                      ? null
                      : (value) => widget.binding.intents.send(
                          SetSettingsAutostart(
                            component: SettingsAutostartComponent.desktop,
                            enabled: true,
                            silent: value,
                          ),
                        ),
                ),
              ),
              const SizedBox(height: LicoContentSpacing.item),
              _SectionLabel(label: strings.startupBackgroundSection),
              _RoundedSettingToggleRow(
                key: const Key('startup-gateway-autostart'),
                title: 'LLM Gateway',
                subtitle: strings.startupGatewayHint,
                value: projection.gatewayEnabled,
                onChanged: !enabled
                    ? null
                    : (value) => widget.binding.intents.send(
                        SetSettingsAutostart(
                          component: SettingsAutostartComponent.gateway,
                          enabled: value,
                        ),
                      ),
              ),
              _RoundedSettingToggleRow(
                key: const Key('startup-mcp-autostart'),
                title: strings.startupLocalMcpServices,
                subtitle: strings.startupLocalMcpHint,
                value: projection.mcpEnabled,
                onChanged: !enabled
                    ? null
                    : (value) => widget.binding.intents.send(
                        SetSettingsAutostart(
                          component: SettingsAutostartComponent.mcp,
                          enabled: value,
                        ),
                      ),
              ),
              const SizedBox(height: LicoContentSpacing.item),
              _SectionLabel(label: strings.terminalCommandTitle),
              TerminalCommandCard(binding: widget.binding),
            ],
          ),
        ),
      ],
    );
  }
}

/// One settings toggle row: title and optional subtitle on the left, a
/// compact macOS-proportioned switch on the right, inside a rounded hover
/// highlight that matches the card's own corner scale. Tapping anywhere on
/// the row flips the switch, exactly like a system settings row.
final class _RoundedSettingToggleRow extends StatelessWidget {
  const _RoundedSettingToggleRow({
    super.key,
    required this.title,
    this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.licoColors;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: BorderRadius.circular(LicoRadius.chip),
        hoverColor: colors.text.withValues(alpha: 0.05),
        onTap: onChanged == null ? null : () => onChanged!(!value),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: onChanged == null
                            ? colors.textMuted
                            : colors.text,
                        fontWeight: FontWeight.w500,
                        height: 1.35,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colors.textMuted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Transform.scale(
                scale: 0.78,
                alignment: Alignment.centerRight,
                child: SizedBox(
                  height: 24,
                  child: Switch.adaptive(value: value, onChanged: onChanged),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

final class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.licoColors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(
        label.toUpperCase(),
        style: TextStyle(
          color: colors.textMuted,
          fontSize: 11,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.7,
        ),
      ),
    );
  }
}
