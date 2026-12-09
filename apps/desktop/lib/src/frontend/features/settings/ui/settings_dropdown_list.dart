import 'package:flutter/material.dart';

import 'package:licoup/src/frontend/features/settings/ui/settings_control_metrics.dart';
import 'package:licoup/src/frontend/shared/ui/apple_popup_select.dart';

/// One row in a [SettingsDropdownList].
@immutable
class SettingsDropdownItem<T> {
  const SettingsDropdownItem({
    required this.value,
    required this.label,
    this.key,
  });

  final T value;
  final String label;
  final Key? key;
}

/// Shared settings dropdown chrome: filled rounded bar, current value on the
/// left, caret on the right; the open menu highlights the selected row and
/// shows a checkmark.
///
/// Lock is per instance. The widget itself stays interactive unless [locked]
/// is true or [enabled] is false.
class SettingsDropdownList<T> extends StatelessWidget {
  const SettingsDropdownList({
    super.key,
    required this.items,
    required this.value,
    required this.onSelected,
    this.locked = false,
    this.enabled = true,
  });

  final List<SettingsDropdownItem<T>> items;
  final T? value;
  final ValueChanged<T> onSelected;

  /// When true, tapping does not open the menu or change the selection.
  final bool locked;

  /// When false, tapping does not open the menu or change the selection.
  final bool enabled;

  bool get _interactive => enabled && !locked;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: settingsControlHeight,
      child: ApplePopupSelect<T>(
        value: value,
        enabled: _interactive,
        isExpanded: true,
        dense: true,
        options: [
          for (final item in items)
            ApplePopupSelectOption<T>(value: item.value, label: item.label),
        ],
        onChanged: _interactive ? onSelected : null,
      ),
    );
  }
}
