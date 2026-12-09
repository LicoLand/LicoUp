import 'package:flutter_test/flutter_test.dart';
import 'package:licoup/src/contracts/presentation/semantic_destination.dart';
import 'package:licoup/src/presentation/search/search_projection.dart';
import 'package:licoup/src/projections/search/search_ranking.dart';

void main() {
  test(
    'catalog ranking keeps name hits ahead of keyword hits and skips misses',
    () {
      SearchCatalogEntry feature(
        String id,
        String label,
        List<String> keywords,
      ) => SearchCatalogEntry(id: id, label: label, keywords: keywords);
      final ranked = rankSearchCatalog(
        destination: ClientSection.settings,
        query: '  KEY  ',
        features: [],
        agentFeatures: [],
        pluginFeatures: [],
        skills: [],
        conversations: [],
        skillScore: (_, _) => throw StateError('unused'),
        settingsFeatures: [
          feature('keyword', 'Preferences', ['key']),
          feature('name', 'Keyboard', []),
          feature('miss', 'Volume', []),
        ],
      );
      expect(ranked.primary.map((entry) => entry.id), ['name', 'keyword']);
      expect(ranked.resultCount, 2);
    },
  );
}
