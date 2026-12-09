import 'dart:io';

import 'package:flutter/widgets.dart';

import 'package:licoup/app.dart';
import 'package:licoup/src/composition/client_app_composition.dart';
import 'package:licoup/src/platform/storage/portable_data_root.dart';
import 'package:licoup/src/platform/storage/single_instance_guard.dart';

SingleInstanceGuard? _instanceGuard;

Future<void>? _claim;
Future<void> _requireInstance() {
  if (_instanceGuard != null) return Future<void>.value();
  return _claim ??= _claimInstance().whenComplete(() {
    _claim = null;
  });
}

Future<void> _claimInstance() async {
  _instanceGuard = await SingleInstanceGuard.tryAcquire(
    await SingleInstanceGuard.lockFileFor(PortableDataRoot()),
  );
  if (_instanceGuard == null) exit(0);
}

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // The instance lock admits I/O, not the first frame.
  runApp(
    LicoApp(
      compositionFactory: () =>
          ClientAppComposition(requireInstance: _requireInstance),
    ),
  );
}
