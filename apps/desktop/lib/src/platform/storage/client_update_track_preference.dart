import 'package:licoup/src/contracts/client_update_gateway.dart';
import 'package:licoup/src/contracts/client_update_models.dart';
import 'package:licoup/src/platform/storage/client_json_document_store.dart';
import 'package:licoup/src/platform/storage/portable_data_root.dart';

final class FileClientUpdateTrackPreference
    implements ClientUpdateTrackPreference {
  const FileClientUpdateTrackPreference(this._root);

  static const fileName = 'client-update-target-track.json';
  static const _documents = ClientJsonDocumentStore();
  final PortableDataRoot _root;

  @override
  Future<ReleaseTrack?> load() async {
    final value = await _documents.read(_root, fileName);
    for (final track in ReleaseTrack.values) {
      if (track.wireName == value) return track;
    }
    return null;
  }

  @override
  Future<void> save(ReleaseTrack track) =>
      _documents.write(_root, fileName, track.wireName, lock: true);
}
