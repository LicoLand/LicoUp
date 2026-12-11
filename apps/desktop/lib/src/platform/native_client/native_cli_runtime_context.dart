import 'dart:io';

import 'package:path/path.dart' as p;

import 'package:licoup/src/platform/native_client/native_cli_ports.dart';
import 'package:licoup/src/platform/storage/portable_data_root.dart';

/// Resolves the native sidecar and its bounded, client-owned environment.
class NativeCliRuntimeContext
    implements NativeCliProcessContext, NativeCliDataHomeMutationContext {
  NativeCliRuntimeContext({
    this.requireInstance,
    Map<String, String>? environment,
    Future<String> Function()? dataDirectory,
    Future<DataHomeSelection> Function()? dataHomeSelection,
    NativeResolveCliBinary? resolveCliBinary,
    NativeStartCliExecutable? startCliExecutable,
    this.requestTimeout = const Duration(seconds: 150),
  }) : _environment = environment ?? Platform.environment,
       _dataDirectory = dataDirectory,
       _dataHomeSelection = dataHomeSelection,
       _resolveCliBinaryOverride = resolveCliBinary,
       _startCliExecutable = startCliExecutable ?? _defaultStartCliExecutable;

  final Map<String, String> _environment;
  final Future<void> Function()? requireInstance;
  final Future<String> Function()? _dataDirectory;
  final Future<DataHomeSelection> Function()? _dataHomeSelection;
  final NativeResolveCliBinary? _resolveCliBinaryOverride;
  final NativeStartCliExecutable _startCliExecutable;

  @override
  final Duration requestTimeout;

  static Future<Process> _defaultStartCliExecutable(
    String executable,
    List<String> arguments,
    Map<String, String>? environment,
  ) {
    return Process.start(executable, arguments, environment: environment);
  }

  @override
  Future<File?> resolveCliBinary() {
    return resolveCliBinaryFor(
      executablePath: File(Platform.resolvedExecutable).path,
      environment: _environment,
      workingDirectory: Directory.current.path,
    );
  }

  /// Candidate resolution split from [resolveCliBinary] so tests can pin the
  /// client executable path and environment.
  ///
  /// The resolved binary must never be the client executable itself. The
  /// bundled helper executable is `licoup`; the `LicoUp` executable inside an app
  /// bundle is the GUI client. Spawning the client as its own CLI starts a
  /// full new client per command, and each one rescans, snowballing into a
  /// process storm.
  Future<File?> resolveCliBinaryFor({
    required String executablePath,
    required Map<String, String> environment,
    required String workingDirectory,
  }) async {
    final overrideResolver = _resolveCliBinaryOverride;
    if (overrideResolver != null) {
      return overrideResolver();
    }

    final suffix = Platform.isWindows ? '.exe' : '';
    final selfPath = await _canonicalPath(File(executablePath));
    // An installed app bundle must use its app-like custody helper. Developer CLI and
    // artifact overlays leak into `open` from an Agent shell and can outlive the
    // exact installed product binary.
    final insideAppBundle = executablePath.contains('.app/Contents/MacOS/');
    if (insideAppBundle) {
      final appRoot = p.normalize(
        p.join(File(executablePath).parent.path, '..', '..'),
      );
      final helper = File(
        p.join(
          appRoot,
          'Contents',
          'Helpers',
          'LicoUpCustody.app',
          'Contents',
          'MacOS',
          'licoup',
        ),
      );
      if (!await helper.exists()) return null;
      final canonical = await _canonicalPath(helper);
      final canonicalApp = await Directory(appRoot).resolveSymbolicLinks();
      if (p.equals(canonical, selfPath) ||
          !p.isWithin(canonicalApp, canonical)) {
        return null;
      }
      return File(canonical);
    }
    // A Windows or Linux bundle keeps the custody-equivalent sidecar under
    // `helpers/` beside the client executable — the frontend binary is itself
    // named `licoup`, so the helper path is what keeps the two products
    // distinct. Like the macOS custody helper, a bundled sidecar outranks
    // developer delivery overrides for the same install.
    final bundledHelper = File(
      p.join(File(executablePath).parent.path, 'helpers', 'licoup$suffix'),
    );
    if (await bundledHelper.exists()) {
      final canonical = await _canonicalPath(bundledHelper);
      if (p.equals(canonical, selfPath)) return null;
      return File(canonical);
    }
    final explicitBinary = environment['LICOUP_CLI_BIN'];
    final legacyBinary = environment['LICO_CLIENT_PATH'];
    // The CLI binary is a delivered artifact: either an explicit delivery root
    // or the conventional `build/native-artifacts/<runtime-target>` staging
    // root a fetch step populated, matching the packaging delivery seam.
    final artifactsDirectory = environment['LICO_CLI_ARTIFACTS_DIR'];
    final runtimeTarget = _runtimeTarget;
    final candidates = <String>[
      if (explicitBinary != null && explicitBinary.trim().isNotEmpty)
        explicitBinary.trim(),
      if (legacyBinary != null && legacyBinary.trim().isNotEmpty)
        legacyBinary.trim(),
      if (artifactsDirectory != null && artifactsDirectory.trim().isNotEmpty)
        p.join(artifactsDirectory.trim(), 'licoup$suffix'),
      if (runtimeTarget != null)
        p.join(
          workingDirectory,
          'build',
          'native-artifacts',
          runtimeTarget,
          'licoup$suffix',
        ),
    ];
    for (final candidate in candidates) {
      final normalized = p.normalize(p.absolute(candidate));
      final file = File(normalized);
      if (await file.exists()) {
        final canonical = await _canonicalPath(file);
        if (!p.equals(canonical, selfPath)) {
          return File(canonical);
        }
      }
    }
    return null;
  }

  static final String? _runtimeTarget = resolveNativeCliTarget(
    operatingSystem: Platform.operatingSystem,
    version: Platform.version,
    environment: Platform.environment,
    uname: () {
      try {
        final result = Process.runSync('/usr/bin/uname', ['-m']);
        return result.exitCode == 0 ? result.stdout.toString() : '';
      } on ProcessException {
        return '';
      }
    },
  );

  Future<String> _canonicalPath(File file) async {
    try {
      return p.normalize(await file.resolveSymbolicLinks());
    } on FileSystemException {
      return p.normalize(p.absolute(file.path));
    }
  }

  @override
  Future<Map<String, String>?> buildEnvironment() async {
    final environment = _baseEnvironment();
    final dataHomeSelection = _dataHomeSelection;
    if (dataHomeSelection != null) {
      final selection = await dataHomeSelection();
      environment['LICOUP_HOME'] = switch (selection.source) {
        DataHomeSelectionSource.explicitEnvironment ||
        DataHomeSelectionSource.legacyEnvironment => selection.path,
        _ => '',
      };
      // A parent process may have launched with an older alias. Blank both
      // variables when the selection comes from the locator/default so child
      // CLI processes preserve that same boot authority.
      environment['LICOUP_PORTABLE_DIR'] = '';
      return environment;
    }
    final dataDirectory = _dataDirectory;
    if (dataDirectory != null) {
      final directory = await dataDirectory();
      environment['LICOUP_HOME'] = directory;
    }
    return environment.isEmpty ? null : environment;
  }

  @override
  Future<Map<String, String>?> buildDataHomeMutationEnvironment() async {
    await requireInstance?.call();
    // A locator mutation would leave the selected sandbox and operate on the
    // permanent installation. A caller-owned root can only change at launch.
    if ([
      'LICOUP_HOME',
      'LICOUP_PORTABLE_DIR',
    ].any((name) => _environment[name]?.trim().isNotEmpty ?? false)) {
      throw const LicoClientRpcException('data_home_environment_override');
    }
    return _baseEnvironment();
  }

  Map<String, String> _baseEnvironment() {
    final environment = <String, String>{
      ..._macOSLocalAuthenticationEnvironment(),
      'LICOUP_CLIENT_PID': '$pid',
    };
    final executablePath = _environment['PATH']?.trim() ?? '';
    if (executablePath.isNotEmpty && executablePath.length <= 32 * 1024) {
      // Process APIs normally inherit the parent environment, but desktop app
      // launch contexts are platform-dependent. Preserve PATH explicitly once
      // an environment overlay is required so the bundled sidecar can discover
      // the same local agent executables as the product process.
      environment['PATH'] = executablePath;
    }
    return environment;
  }

  @override
  Future<Process> startProcess(
    String executable,
    List<String> arguments,
    Map<String, String>? environment, {
    ProcessStartMode mode = ProcessStartMode.normal,
  }) {
    if (mode != ProcessStartMode.normal) {
      return Process.start(
        executable,
        arguments,
        environment: environment,
        mode: mode,
      );
    }
    return _startCliExecutable(executable, arguments, environment);
  }

  Map<String, String> _macOSLocalAuthenticationEnvironment() {
    if (!Platform.isMacOS) {
      return const {};
    }
    return const {'LICOUP_DEVICE_KEY_USER_PRESENCE': 'required'};
  }
}

/// Resolves the artifact for the running VM, not the physical CPU of a
/// translated process. Unknown architectures have no staged candidate.
String? resolveNativeCliTarget({
  required String operatingSystem,
  required String version,
  required Map<String, String> environment,
  required String Function() uname,
}) {
  final suffix = RegExp(
    r'on "([a-z0-9]+)_([a-z0-9_]+)"$',
  ).firstMatch(version.trim());
  String? arch(String? machine) => switch (machine?.trim().toLowerCase()) {
    'x64' || 'x86_64' || 'amd64' => 'x64',
    'arm64' || 'aarch64' => 'arm64',
    _ => null,
  };
  final vmArch = suffix?.group(1) == operatingSystem ? suffix?.group(2) : null;
  final cpu =
      arch(vmArch) ??
      switch (operatingSystem) {
        'windows' =>
          arch(environment['PROCESSOR_ARCHITEW6432']) ??
              arch(environment['PROCESSOR_ARCHITECTURE']),
        'macos' || 'linux' => arch(uname()),
        _ => null,
      };
  if (cpu == null) return null;
  return operatingSystem == 'linux'
      ? 'linux-glibc-$cpu'
      : '$operatingSystem-$cpu';
}
