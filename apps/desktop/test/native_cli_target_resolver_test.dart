import 'package:flutter_test/flutter_test.dart';
import 'package:licoup/src/platform/native_client/native_cli_runtime_context.dart';

void main() {
  for (final os in ['macos', 'windows', 'linux']) {
    for (final arch in ['arm64', 'x64']) {
      test('$os $arch uses VM identity without spawning a subprocess', () {
        expect(
          resolveNativeCliTarget(
            operatingSystem: os,
            version: '3.12 (stable) on "${os}_$arch"',
            environment: const {'PROCESSOR_ARCHITECTURE': 'AMD64'},
            uname: () => throw StateError('uname must not run'),
          ),
          '${os == 'linux' ? 'linux-glibc' : os}-$arch',
        );
      });
    }
  }
  test('fallback decodes Windows environment and Unix machine names', () {
    String? target(String os, Map<String, String> env, String machine) =>
        resolveNativeCliTarget(
          operatingSystem: os,
          version: '',
          environment: env,
          uname: () =>
              os == 'windows' ? throw StateError('unexpected uname') : machine,
        );
    expect(
      target('windows', {'PROCESSOR_ARCHITECTURE': 'AMD64'}, ''),
      'windows-x64',
    );
    expect(
      target('windows', {'PROCESSOR_ARCHITEW6432': 'ARM64'}, ''),
      'windows-arm64',
    );
    expect(target('macos', {}, 'x86_64\n'), 'macos-x64');
    expect(target('linux', {}, 'aarch64\n'), 'linux-glibc-arm64');
    expect(target('linux', {}, 'unrecognized'), isNull);
  });
}
