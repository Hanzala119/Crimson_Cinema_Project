import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import 'sample_data.dart';
import 'showtime.dart';

class FirestoreService {
  FirestoreService._();

  static final instance = FirestoreService._();
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  Future<void> saveUserProfile(User user) async {
    final ref = _db.collection('users').doc(user.uid);
    final displayName =
        user.displayName ?? user.email?.split('@').first ?? 'Guest';
    final profile = <String, dynamic>{
      'uid': user.uid,
      'email': user.email,
      'displayName': displayName,
      'isAnonymous': user.isAnonymous,
    };
    final snapshot = await ref.get();
    if (!snapshot.exists) {
      await ref.set({
        ...profile,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } else {
      await ref.update({
        ...profile,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
  }

  Future<({List<Movie> nowShowing, List<Movie> comingSoon})>
      loadMovies() async {
    final snapshot = await _db.collection('movies').get();
    if (snapshot.docs.isEmpty) {
      return (nowShowing: <Movie>[], comingSoon: <Movie>[]);
    }
    final movies = <Movie>[];
    final failures = <String>[];
    for (final doc in snapshot.docs) {
      try {
        movies.add(Movie.fromFirestore(doc.data(), docId: doc.id));
      } catch (error) {
        failures.add('${doc.id}: $error');
      }
    }
    if (failures.isNotEmpty) {
      debugPrint('Skipped invalid movie documents: ${failures.join('; ')}');
    }
    if (movies.isEmpty) {
      throw StateError(
          'No valid movies found in Firestore. ${failures.join('; ')}');
    }
    return (
      nowShowing: movies.where((movie) => !movie.isComingSoon).toList(),
      comingSoon: movies.where((movie) => movie.isComingSoon).toList(),
    );
  }

  Future<List<Showtime>> loadShowtimes({String? movieId}) async {
    final query = _showtimeQuery(movieId);
    final snapshot = await query.get();
    return _sortShowtimes(
        snapshot.docs.map(Showtime.fromFirestore).toList());
  }

  Stream<List<Showtime>> watchShowtimes({String? movieId}) => _showtimeQuery(movieId)
      .snapshots()
      .map((snapshot) => _sortShowtimes(
          snapshot.docs.map(Showtime.fromFirestore).toList()));

  Query<Map<String, dynamic>> _showtimeQuery(String? movieId) {
    Query<Map<String, dynamic>> query = _db.collection('showtimes');
    if (movieId != null) query = query.where('movieId', isEqualTo: movieId);
    return query;
  }

  List<Showtime> _sortShowtimes(List<Showtime> showtimes) {
    showtimes.sort((a, b) => a.compareTo(b));
    return showtimes;
  }

  String showtimeId(Movie movie, int timeIndex) {
    final date =
        movie.showDateFor(timeIndex).replaceAll(RegExp(r'[^A-Za-z0-9]'), '-');
    return '${movie.id}-$date-${timeIndex % 3}';
  }

  Stream<Set<String>> watchBookedSeats(String showtimeId) => _db
      .collection('showtimes')
      .doc(showtimeId)
      .collection('seats')
      .snapshots()
      .map((snapshot) => snapshot.docs.map((doc) => doc.id).toSet());

  FirebaseFirestore get firestore => _db;
}
