import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:licoup/src/contracts/generated/package.g.dart';

void main() {
  test('package registration owners round-trip the active bridge schema', () {
    final schema =
        jsonDecode(
              File(
                '../../schemas/client_bridge/package.json',
              ).readAsStringSync(),
            )
            as Map<String, dynamic>;
    final names = (schema['registrationOwners'] as List<dynamic>)
        .cast<String>();
    expect(
      PackageRegistrationOwner.values
          .where((value) => value != PackageRegistrationOwner.unknown)
          .map((value) => value.wireName),
      unorderedEquals(names),
    );
    for (final name in names) {
      expect(PackageRegistrationOwner.fromWire(name).wireName, name);
    }
    expect(
      PackageRegistrationOwner.fromWire('cursor-mcp'),
      PackageRegistrationOwner.unknown,
    );
  });
}
