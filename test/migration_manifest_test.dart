import 'dart:convert';
import 'dart:io';

import 'package:crimson_cinemas/data/sample_data.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('migration manifest preserves every sample movie', () {
    final manifest =
        jsonDecode(File('migration/movies.json').readAsStringSync())
            as Map<String, dynamic>;
    final entries = (manifest['movies'] as List).cast<Map<String, dynamic>>();
    expect(entries, hasLength(13));

    final byId = <String, Map<String, dynamic>>{};
    for (final entry in entries) {
      final id = (entry['path'] as String).split('/').last;
      expect(byId.containsKey(id), isFalse, reason: 'Duplicate movie id $id');
      byId[id] = entry['fields'] as Map<String, dynamic>;
    }

    final all = [...sampleMovies, ...comingSoonMovies];
    expect(all, hasLength(13));
    expect(byId.keys.toSet(), all.map((movie) => movie.id).toSet());

    for (final movie in all) {
      final fields = byId[movie.id]!;
      expect(fields['id'], movie.id);
      expect(fields['title'], movie.title);
      expect(fields['genre'], movie.genre);
      expect(fields['duration'], movie.duration);
      expect(fields['rating'], movie.rating);
      expect(fields['story'], movie.story);
      expect(fields['price'], movie.price);
      expect(
        fields['colors'],
        equals(movie.colors.map((color) => color.toARGB32()).toList()),
      );
      expect(fields['posterUrl'], movie.posterUrl);
      expect(fields['bookingAvailable'], movie.bookingAvailable);
      expect(fields['isComingSoon'], movie.isComingSoon);
      expect(fields['showDates'], equals(movie.showDates));
      expect(fields['showTimesByDate'], equals(movie.showTimesByDate));
    }
  });
}