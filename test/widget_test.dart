import 'package:crimson_cinemas/data/booking_store.dart';
import 'package:crimson_cinemas/data/sample_data.dart';
import 'package:crimson_cinemas/screens/login_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('login screen renders the sign-in options', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: LoginScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Sign in to book your seats.'), findsOneWidget);
    expect(find.text('Sign in'), findsOneWidget);
    expect(find.text('Continue as guest'), findsOneWidget);
  });

  test('movie ids are normalized and showtimes stay within the listed dates',
      () {
    expect(sampleMovies.first.id, 'inception');
    expect(sampleMovies.first.showTimeFor(0), '5:30 PM');
    expect(sampleMovies.first.showDateFor(3), '23 Jan 2027');
    expect(() => sampleMovies.first.showTimeFor(6), throwsRangeError);
  });

  test('coming soon flag separates catalogue tabs', () {
    expect(sampleMovies.any((movie) => movie.isComingSoon), isFalse);
    expect(comingSoonMovies.every((movie) => movie.isComingSoon), isTrue);
    final data = Map<String, dynamic>.from(sampleMovies.first.toFirestore());
    expect(Movie.fromFirestore(data, docId: 'inception').isComingSoon, isFalse);
    data['isComingSoon'] = true;
    expect(Movie.fromFirestore(data, docId: 'inception').isComingSoon, isTrue);
  });

  test('booking total includes the service fee', () {
    expect(bookingTotal(sampleMovies.first, 2), 1850);
  });

  test('booking errors map to actionable messages', () {
    expect(friendlyBookingError(ShowtimeUnavailableException()),
        'This showtime is not available. Please choose another time.');
    expect(
        friendlyBookingError(
            StateError('Sign in or continue as guest before booking.')),
        'Sign in or continue as guest before booking.');
  });

  test('Movie.toFirestore produces Firestore-safe data without nested arrays',
      () {
    bool containsNestedList(Object? value, {bool inList = false}) {
      if (value is List) {
        if (inList) return true;
        return value.any((item) => containsNestedList(item, inList: true));
      }
      if (value is Map) {
        return value.values
            .any((item) => containsNestedList(item, inList: false));
      }
      return false;
    }

    for (final movie in [...sampleMovies, ...comingSoonMovies]) {
      final serialized = movie.toFirestore();
      expect(
        containsNestedList(serialized),
        isFalse,
        reason: '${movie.id}.toFirestore() must not contain nested lists',
      );
      expect(serialized['showTimesByDate'], isA<Map>());

      final roundTripped = Movie.fromFirestore(
        Map<String, dynamic>.from(serialized),
        docId: movie.id,
      );
      expect(roundTripped.id, movie.id);
      expect(roundTripped.title, movie.title);
      expect(roundTripped.showDates, equals(movie.showDates));
      expect(roundTripped.showTimesByDate, equals(movie.showTimesByDate));
    }
  });

  test('Movie.fromFirestore still reads legacy nested-list showTimesByDate',
      () {
    final legacyData = Map<String, dynamic>.from(sampleMovies.first.toFirestore())
      ..['showTimesByDate'] = [
        ['5:30 PM', '7:00 PM', '9:00 PM'],
        ['5:30 PM', '7:00 PM', '9:00 PM'],
      ];
    final movie = Movie.fromFirestore(legacyData, docId: 'inception');
    expect(movie.showTimesByDate, equals(sampleMovies.first.showTimesByDate));
  });
}