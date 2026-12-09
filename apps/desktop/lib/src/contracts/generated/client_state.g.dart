import 'dart:convert';

const int clientStateMaxDocumentBytes = 16777216;
const String clientStateSchemaVersion = 'v0.0.1:schema:definition-1';

enum ClientStateCollection {
  settings("settings"),
  targets("targets"),
  targetDiscoveryCache("target-discovery-cache"),
  pairings("pairings"),
  skills("skills"),
  pins("pins"),
  identities("identities"),
  conversationArchiveProfiles("conversation-archive-profiles"),
  agentUsageReports("agent-usage-reports"),
  skillUsage("skill-usage"),
  collaborationPlugins("collaboration-plugins"),
  localServerAssemblies("local-server-assemblies"),
  localServerAssemblyCleanup("local-server-assembly-cleanup"),
  localServerAssemblyTransaction("local-server-assembly-transaction"),
  mcpInstallTransactions("mcp-install-transactions"),
  agentHubCatalog("agent-hub-catalog"),
  unknown('');

  const ClientStateCollection(this.wireName);
  final String wireName;

  static ClientStateCollection fromWire(Object? value) {
    if (value is! String) return ClientStateCollection.unknown;
    for (final candidate in ClientStateCollection.values) {
      if (candidate != ClientStateCollection.unknown &&
          candidate.wireName == value) {
        return candidate;
      }
    }
    return ClientStateCollection.unknown;
  }
}

final class ClientStateDocument {
  ClientStateDocument({
    required this.schemaVersion,
    required this.collection,
    Map<String, Object?> content = const <String, Object?>{},
  }) : content = Map<String, Object?>.unmodifiable(content) {
    _validate();
  }

  factory ClientStateDocument.fromJson(Map<String, Object?> json) {
    final collection = ClientStateCollection.fromWire(json['collection']);
    if (collection == ClientStateCollection.unknown) {
      throw const FormatException('invalid_collection');
    }
    final content = Map<String, Object?>.from(json)
      ..remove('schemaVersion')
      ..remove('collection');
    return ClientStateDocument(
      schemaVersion: json['schemaVersion'] is String
          ? json['schemaVersion']! as String
          : '',
      collection: collection,
      content: content,
    );
  }

  final String schemaVersion;
  final ClientStateCollection collection;
  final Map<String, Object?> content;

  void _validate() {
    if (schemaVersion.trim().isEmpty ||
        collection == ClientStateCollection.unknown) {
      throw const FormatException('invalid_document');
    }
    try {
      if (utf8.encode(jsonEncode(toJson())).length >
          clientStateMaxDocumentBytes) {
        throw const FormatException('invalid_document');
      }
    } on JsonUnsupportedObjectError {
      throw const FormatException('invalid_document');
    }
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'schemaVersion': schemaVersion,
    'collection': collection.wireName,
    ...content,
  };
}

final class ClientStateGetRequest {
  const ClientStateGetRequest({required this.collection});
  final ClientStateCollection collection;
  Map<String, Object?> toJson() => <String, Object?>{
    'collection': collection.wireName,
  };
}

final class ClientStateSetRequest {
  ClientStateSetRequest({required this.collection, required this.document}) {
    if (collection == ClientStateCollection.unknown ||
        collection != document.collection) {
      throw const FormatException('invalid_document');
    }
  }
  final ClientStateCollection collection;
  final ClientStateDocument document;
  Map<String, Object?> toJson() => <String, Object?>{
    'collection': collection.wireName,
    'document': document.toJson(),
  };
}

final class ClientStateGetResult {
  const ClientStateGetResult({
    required this.collection,
    required this.document,
  });

  factory ClientStateGetResult.fromJson(Map<String, Object?> json) {
    final collection = ClientStateCollection.fromWire(json['collection']);
    final rawDocument = json['document'];
    if (json['ok'] != true ||
        collection == ClientStateCollection.unknown ||
        rawDocument is! Map) {
      throw const FormatException('invalid_state_response');
    }
    final document = ClientStateDocument.fromJson(
      Map<String, Object?>.from(rawDocument),
    );
    if (collection != document.collection) {
      throw const FormatException('invalid_state_response');
    }
    return ClientStateGetResult(collection: collection, document: document);
  }

  final ClientStateCollection collection;
  final ClientStateDocument document;
}

final class ClientStateActivity {
  const ClientStateActivity({
    required this.schemaVersion,
    required this.eventId,
    required this.type,
    required this.target,
    required this.createdAt,
  });

  factory ClientStateActivity.fromJson(Map<String, Object?> json) {
    String requiredString(String key) {
      final value = json[key];
      if (value is! String || value.isEmpty) {
        throw const FormatException('invalid_state_response');
      }
      return value;
    }

    final schemaVersion = requiredString('schemaVersion');
    if (schemaVersion.trim().isEmpty) {
      throw const FormatException('invalid_state_response');
    }
    return ClientStateActivity(
      schemaVersion: schemaVersion,
      eventId: requiredString('eventId'),
      type: requiredString('type'),
      target: requiredString('target'),
      createdAt: requiredString('createdAt'),
    );
  }

  final String schemaVersion;
  final String eventId;
  final String type;
  final String target;
  final String createdAt;
}

final class ClientStateSetResult {
  const ClientStateSetResult({
    required this.collection,
    required this.document,
    required this.activity,
  });

  factory ClientStateSetResult.fromJson(Map<String, Object?> json) {
    final get = ClientStateGetResult.fromJson(json);
    final rawActivity = json['activity'];
    if (rawActivity is! Map) {
      throw const FormatException('invalid_state_response');
    }
    return ClientStateSetResult(
      collection: get.collection,
      document: get.document,
      activity: ClientStateActivity.fromJson(
        Map<String, Object?>.from(rawActivity),
      ),
    );
  }

  final ClientStateCollection collection;
  final ClientStateDocument document;
  final ClientStateActivity activity;
}

enum ClientStateFailureCode {
  invalidCollection("invalid_collection"),
  invalidDocument("invalid_document"),
  stateOperationFailed("state_operation_failed"),
  unsupportedStateShape("unsupported_state_shape"),
  unknown('');

  const ClientStateFailureCode(this.wireName);
  final String wireName;

  static ClientStateFailureCode fromWire(Object? value) {
    if (value is! String) return ClientStateFailureCode.unknown;
    for (final candidate in ClientStateFailureCode.values) {
      if (candidate != ClientStateFailureCode.unknown &&
          candidate.wireName == value) {
        return candidate;
      }
    }
    return ClientStateFailureCode.unknown;
  }
}

final class ClientStateFailure implements Exception {
  const ClientStateFailure({required this.code});

  factory ClientStateFailure.fromJson(Map<String, Object?> json) =>
      ClientStateFailure(code: ClientStateFailureCode.fromWire(json['code']));

  final ClientStateFailureCode code;

  Map<String, Object> toJson() => <String, Object>{'code': code.wireName};

  @override
  String toString() => 'ClientStateFailure(${code.wireName})';
}
