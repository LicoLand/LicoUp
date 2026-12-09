import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import 'package:licoup/src/platform/storage/portable_data_root.dart';

/// Enforces one running LicoUp client instance per machine.
///
/// Desktop uses an exclusive operating-system lock beside the boot locator,
/// so changing roots or recovering an unavailable volume cannot admit a
/// second client. Mobile and isolated tests keep the lock inside their sandbox
/// root. The lock is acquired without waiting, before bootstrap work starts.
///
/// A file lock avoids the probe/delete/bind race inherent in a Unix socket
/// guard and works across all desktop platforms. The lock file is deliberately
/// retained after release: deleting it could replace the inode while another
/// process still holds a valid lock.
class SingleInstanceGuard {
  SingleInstanceGuard._(this._lockKey, this._raf);

  static final Set<String> _processLocks = <String>{};
  final RandomAccessFile _raf;
  final String _lockKey;
  bool _released = false;

  /// Resolves the stable desktop lock beside the boot locator.
  static Future<File> lockFileFor(PortableDataRoot portableData) async {
    final raw = await portableData.bootInstanceLockFile();
    return File(
      PortableDataRoot.stripMacosDataVolume(p.normalize(p.absolute(raw.path))),
    );
  }

  /// Claims the instance lock. Returns null when another running client owns
  /// it. Storage errors propagate to the caller without admitting writes.
  static Future<SingleInstanceGuard?> acquire(String lockFilePath) =>
      tryAcquire(File(lockFilePath));

  static Future<SingleInstanceGuard?> tryAcquire(File lockFile) async {
    final lockKey = p.normalize(p.absolute(lockFile.path));
    if (!_processLocks.add(lockKey)) {
      return null;
    }
    try {
      final guard = await _claim(lockFile, lockKey);
      if (guard == null) _processLocks.remove(lockKey);
      return guard;
    } catch (_) {
      _processLocks.remove(lockKey);
      rethrow;
    }
  }

  static Future<SingleInstanceGuard?> _claim(
    File lockFile,
    String lockKey,
  ) async {
    await lockFile.parent.create(recursive: true);
    final handle = await lockFile.open(mode: FileMode.write);
    try {
      await handle.lock(FileLock.exclusive);
    } on FileSystemException catch (error) {
      await handle.close();
      if ([11, 13, 33, 35].contains(error.osError?.errorCode)) return null;
      rethrow;
    }
    return SingleInstanceGuard._(lockKey, handle);
  }

  /// Releases the lock early. Process exit releases it regardless; this is for
  /// controlled shutdown and tests.
  Future<void> release() async {
    if (_released) return;
    _released = true;
    try {
      await _raf.unlock();
    } finally {
      try {
        await _raf.close();
      } finally {
        _processLocks.remove(_lockKey);
      }
    }
  }

  /// Simulates the owner exiting without explicitly releasing its lock.
  @visibleForTesting
  void debugCloseWithoutUnlock() {
    if (_released) return;
    _released = true;
    try {
      _raf.closeSync();
    } finally {
      _processLocks.remove(_lockKey);
    }
  }
}
