import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:licoup/src/platform/storage/portable_data_root.dart';
import 'package:licoup/src/platform/storage/single_instance_guard.dart';
import 'package:path/path.dart' as p;

void main() {
  group('SingleInstanceGuard', () {
    late Directory stateDir;
    late File lockFile;

    setUp(() async {
      stateDir = await Directory.systemTemp.createTemp('lico-instance-');
      lockFile = File('${stateDir.path}/client.instance.lock');
    });

    tearDown(() async {
      if (await stateDir.exists()) {
        await stateDir.delete(recursive: true);
      }
    });

    test('first launch acquires the instance lock', () async {
      final guard = await SingleInstanceGuard.tryAcquire(lockFile);
      expect(guard, isNotNull);
      await guard!.release();
    });

    test(
      'second launch fails while the first instance holds the lock',
      () async {
        final first = await SingleInstanceGuard.tryAcquire(lockFile);
        expect(first, isNotNull);
        final second = await SingleInstanceGuard.tryAcquire(lockFile);
        expect(second, isNull);
        await first!.release();
      },
    );

    test(
      'an orphaned sidecar cannot keep the lock alive after the owner dies',
      () async {
        if (!Platform.isMacOS && !Platform.isLinux) {
          return;
        }
        final guard = await SingleInstanceGuard.tryAcquire(lockFile);
        expect(guard, isNotNull);
        // Any process spawned while the owner runs must lose the lock
        // descriptor at exec; otherwise a surviving orphan holds the lock
        // forever and silently rejects every later launch.
        final orphan = await Process.start('/bin/sh', ['-c', 'sleep 30']);
        addTearDown(() => orphan.kill());
        // Simulates the owner dying: the descriptor is dropped without an
        // explicit unlock, exactly like a crash or SIGKILL.
        guard!.debugCloseWithoutUnlock();
        final next = await SingleInstanceGuard.tryAcquire(lockFile);
        expect(
          next,
          isNotNull,
          reason: 'an inherited lock descriptor must die with the owner',
        );
        await next?.release();
      },
    );

    test(
      'an inaccessible lock is retryable and is not a duplicate launch',
      () async {
        final parent = File('${stateDir.path}/blocked');
        await parent.create();
        final lock = File('${parent.path}/client.instance.lock');
        await expectLater(
          SingleInstanceGuard.tryAcquire(lock),
          throwsA(isA<FileSystemException>()),
        );
        await parent.delete();
        final guard = await SingleInstanceGuard.tryAcquire(lock);
        expect(guard, isNotNull);
        await guard!.release();
      },
    );

    test('lock can be reclaimed after release', () async {
      final first = await SingleInstanceGuard.tryAcquire(lockFile);
      await first!.release();
      final second = await SingleInstanceGuard.tryAcquire(lockFile);
      expect(second, isNotNull);
      await second!.release();
    });

    test('an existing unlocked file can be acquired', () async {
      await lockFile.writeAsString('');
      final guard = await SingleInstanceGuard.tryAcquire(lockFile);
      expect(guard, isNotNull);
      await guard!.release();
    });

    test('test override lock path stays inside its isolated root', () async {
      final dataDir = Directory('${stateDir.path}/portable');
      final first = await SingleInstanceGuard.lockFileFor(
        PortableDataRoot(dataDirectoryOverride: dataDir),
      );
      final again = await SingleInstanceGuard.lockFileFor(
        PortableDataRoot(dataDirectoryOverride: dataDir),
      );
      expect(again.path, first.path);
      expect(p.dirname(first.path), p.join(dataDir.path, 'client-state'));
      final other = await SingleInstanceGuard.lockFileFor(
        PortableDataRoot(
          dataDirectoryOverride: Directory('${stateDir.path}/other'),
        ),
      );
      expect(other.path, isNot(first.path));
    });

    test('desktop boot lock stays outside a movable root', () async {
      final home = await Directory.systemTemp.createTemp('lico-boot-home-');
      addTearDown(() => home.delete(recursive: true));
      final first = await SingleInstanceGuard.lockFileFor(
        PortableDataRoot(
          environmentOverride: {
            'HOME': home.path,
            'LICOUP_HOME': p.join(home.path, 'one'),
          },
        ),
      );
      final second = await SingleInstanceGuard.lockFileFor(
        PortableDataRoot(
          environmentOverride: {
            'HOME': home.path,
            'LICOUP_HOME': p.join(home.path, 'two'),
          },
        ),
      );

      expect(first.path, second.path);
      expect(p.basename(first.path), 'client.instance.lock');
      expect(await Directory(p.join(home.path, 'one')).exists(), isFalse);
      expect(await Directory(p.join(home.path, 'two')).exists(), isFalse);
    });

    test('lock path normalizes macos data volume homes', () {
      String posix(List<String> parts) => '/${parts.join('/')}';
      expect(
        PortableDataRoot.stripMacosDataVolume(
          posix([
            'System',
            'Volumes',
            'Data',
            'Users',
            'fixture',
            '.lico-up',
            'client-state',
            'client.instance.lock',
          ]),
        ),
        posix([
          'Users',
          'fixture',
          '.lico-up',
          'client-state',
          'client.instance.lock',
        ]),
      );
    });
  });
}
