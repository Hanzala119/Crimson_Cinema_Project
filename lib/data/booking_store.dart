import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import 'firestore_service.dart';
import 'sample_data.dart';
import 'showtime.dart';

class CinemaTicket {
  final String id;
  final String token;
  final String customerName;
  final String phoneNumber;
  final Movie movie;
  final String showtimeId;
  final String hall;
  final int timeIndex;
  final String showDate;
  final String showTime;
  final List<String> seats;
  final int total;
  final DateTime bookedAt;
  final DateTime showAt;

  CinemaTicket({
    required this.id,
    required this.token,
    required this.customerName,
    required this.phoneNumber,
    required this.movie,
    this.showtimeId = '',
    this.hall = 'Hall 2',
    required this.timeIndex,
    required this.showDate,
    required this.showTime,
    required List<String> seats,
    required this.total,
    required this.bookedAt,
    required this.showAt,
  }) : seats = List.unmodifiable(seats);

  factory CinemaTicket.fromFirestore(
      QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data();
    final showDate = data['showDate'] as String;
    final showTime = data['showTime'] as String;
    final movieSnapshot = data['movieSnapshot'];
    Movie movie;
    if (movieSnapshot is Map && movieSnapshot.isNotEmpty) {
      movie = Movie.fromFirestore(
          Map<String, dynamic>.from(movieSnapshot));
    } else {
      // Fallback: look up movie from sample data by title or movieId
      final movieTitle = data['movieTitle'] as String? ?? '';
      final movieId = data['movieId'] as String? ?? '';
      movie = sampleMovies.firstWhere(
        (m) => m.id == movieId || m.title == movieTitle,
        orElse: () => sampleMovies.first,
      );
    }
    return CinemaTicket(
      id: doc.id,
      token: data['token'] as String,
      customerName: data['customerName'] as String,
      phoneNumber: data['phoneNumber'] as String,
      movie: movie,
      showtimeId: data['showtimeId'] as String? ?? '',
      hall: data['hall'] as String? ?? 'Hall 2',
      timeIndex: (data['timeIndex'] as num).toInt(),
      showDate: showDate,
      showTime: showTime,
      seats: (data['seats'] as List<dynamic>).cast<String>(),
      total: (data['total'] as num).toInt(),
      bookedAt: (data['bookedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      showAt: _showDateTime(showDate, showTime),
    );
  }

  static DateTime _showDateTime(String dateLabel, String timeLabel) {
    final dateMatch =
        RegExp(r'^(\d{1,2})\s+([A-Za-z]{3})\s+(\d{4})$').firstMatch(dateLabel);
    final timeMatch =
        RegExp(r'^(\d{1,2}):(\d{2})\s*(AM|PM)$').firstMatch(timeLabel);
    if (dateMatch == null || timeMatch == null) return DateTime.now();
    const months = {
      'Jan': 1,
      'Feb': 2,
      'Mar': 3,
      'Apr': 4,
      'May': 5,
      'Jun': 6,
      'Jul': 7,
      'Aug': 8,
      'Sep': 9,
      'Oct': 10,
      'Nov': 11,
      'Dec': 12,
    };
    var hour = int.parse(timeMatch.group(1)!);
    if (timeMatch.group(3) == 'PM' && hour != 12) hour += 12;
    if (timeMatch.group(3) == 'AM' && hour == 12) hour = 0;
    return DateTime(
        int.parse(dateMatch.group(3)!),
        months[dateMatch.group(2)!] ?? 1,
        int.parse(dateMatch.group(1)!),
        hour,
        int.parse(timeMatch.group(2)!));
  }
}

class SeatUnavailableException implements Exception {
  final List<String> seats;
  const SeatUnavailableException(this.seats);
  @override
  String toString() => 'These seats were just booked: ${seats.join(', ')}';
}

class ShowtimeUnavailableException implements Exception {
  const ShowtimeUnavailableException();
  @override
  String toString() => 'This showtime is not available. Please choose another time.';
}

const int bookingServiceFee = 50;

int bookingTotal(Movie movie, int seatCount) => movie.price * seatCount + bookingServiceFee;

  String friendlyBookingError(Object error) {
  if (error is SeatUnavailableException) return error.toString();
  if (error is ShowtimeUnavailableException) return error.toString();
  if (error is StateError) return error.message;
  if (error is ArgumentError) return error.message;
  if (error is FirebaseException) {
    debugPrint('Booking FirebaseException: code=${error.code}, message=${error.message}');
    switch (error.code) {
      case 'permission-denied':
        return 'The server denied the booking. Check your sign-in and try again.';
      case 'not-found':
        return 'This showtime or seat could not be found. Please refresh and try again.';
      case 'unavailable':
        return 'The booking service is unavailable. Check your connection and try again.';
      case 'failed-precondition':
        return 'Those seats were just taken. Please choose other seats.';
      case 'already-exists':
        return 'That seat was just booked. Please choose other seats.';
      case 'invalid-argument':
        return 'Some booking details are invalid. Please check them and try again.';
      case 'unauthenticated':
        return 'Your session expired. Sign in again and try booking.';
      case 'deadline-exceeded':
        return 'The booking timed out. Please try again.';
      case 'unknown':
        return 'A network or server error occurred. Check your connection and try again.';
      default:
        return 'Booking failed (${error.code}). Please try again.';
    }
  }
  debugPrint('Booking error: $error');
  return 'Booking failed. Please try again.';
}

class BookingStore extends ChangeNotifier {
  final List<CinemaTicket> _tickets = [];
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _subscription;
  String? _connectedUid;
  String? loadError;
  bool _hasLoaded = false;

  bool get isConnected => _connectedUid != null;
  bool get hasLoaded => _hasLoaded;

  List<CinemaTicket> get tickets {
    final sorted = [..._tickets]..sort((a, b) {
        final showOrder = a.showAt.compareTo(b.showAt);
        return showOrder != 0 ? showOrder : a.bookedAt.compareTo(b.bookedAt);
      });
    return List.unmodifiable(sorted);
  }

  void connect(String uid) {
    if (_connectedUid == uid) return;
    _connectedUid = uid;
    _tickets.clear();
    _subscription?.cancel();
    loadError = null;
    _hasLoaded = false;
    _subscription = FirestoreService.instance.firestore
        .collection('bookings')
        .where('userId', isEqualTo: uid)
        .snapshots()
        .listen((snapshot) {
      _tickets
        ..clear()
        ..addAll(snapshot.docs.map(CinemaTicket.fromFirestore));
      _hasLoaded = true;
      loadError = null;
      notifyListeners();
    }, onError: (Object error) {
      _hasLoaded = true;
      loadError = error.toString();
      notifyListeners();
    });
  }

  void disconnect() {
    _subscription?.cancel();
    _subscription = null;
    _connectedUid = null;
    _tickets.clear();
    loadError = null;
    _hasLoaded = false;
    notifyListeners();
  }

  Set<String> bookedSeatsFor({required Movie movie, required Showtime showtime}) {
    final booked = <String>{};
    for (final ticket in _tickets) {
      final matchesShowtime = ticket.showtimeId.isNotEmpty
          ? ticket.showtimeId == showtime.id
          : (ticket.movie.id == movie.id &&
              ticket.timeIndex == showtime.timeIndex);
      if (matchesShowtime) {
        booked.addAll(ticket.seats);
      }
    }
    return booked;
  }

  Future<CinemaTicket> addTicket({
    required String customerName,
    required String phoneNumber,
    required Movie movie,
    required Showtime showtime,
    required List<String> seats,
  }) async {
    final currentUser = FirebaseAuth.instance.currentUser;
    final uid = currentUser?.uid;
    if (uid == null) {
      throw StateError('Sign in or continue as guest before booking.');
    }
    final trimmedName = customerName.trim();
    final trimmedPhone = phoneNumber.trim();
    if (trimmedName.length < 2) {
      throw ArgumentError('Enter the ticket holder name.');
    }
    if (trimmedPhone.isEmpty) {
      throw ArgumentError('Enter a valid phone number.');
    }
    final uniqueSeats = seats.toSet().toList()..sort();
    if (uniqueSeats.isEmpty || uniqueSeats.length != seats.length) {
      throw ArgumentError('Select one or more different seats.');
    }
    if (!movie.bookingAvailable || !showtime.bookingAvailable) {
      throw StateError('This showtime is not available.');
    }
    if (showtime.movieId != movie.id) {
      throw StateError('This showtime does not match the selected movie.');
    }
    if (showtime.timeIndex < 0) {
      throw StateError('This showtime is not available.');
    }
    final bookedSeats =
        bookedSeatsFor(movie: movie, showtime: showtime);
    final locallyBooked = uniqueSeats.where(bookedSeats.contains).toList();
    if (locallyBooked.isNotEmpty) throw SeatUnavailableException(locallyBooked);

    final db = FirestoreService.instance.firestore;
    // Generate the booking document reference once so transient retries remain
    // idempotent and cannot create duplicate bookings.
    final bookingRef = db.collection('bookings').doc();
    final showtimeRef = db.collection('showtimes').doc(showtime.id);
    final seatRefs = uniqueSeats
        .map((seat) => showtimeRef.collection('seats').doc(seat))
        .toList();
    final showDate = showtime.showDate;
    final showTime = showtime.showTime;
    final now = DateTime.now();
    final total = bookingTotal(movie, uniqueSeats.length);
    final token = 'CC-${bookingRef.id.substring(0, 8).toUpperCase()}';
    final movieSnapshot = movie.toFirestore();
    final isGuest = currentUser?.isAnonymous ?? false;

    const maxAttempts = 3;
    for (var attempt = 1; attempt <= maxAttempts; attempt++) {
      try {
        debugPrint(
          'addTicket: attempt $attempt/$maxAttempts '
          '(showtime=${showtime.id}, seats=${uniqueSeats.length})',
        );
        await db.runTransaction((transaction) async {
          final showtimeSnapshot = await transaction.get(showtimeRef);
          if (!showtimeSnapshot.exists) {
            throw const ShowtimeUnavailableException();
          }

          final takenByOthers = <String>[];
          var ownedByThisBooking = 0;
          for (var i = 0; i < seatRefs.length; i++) {
            final seatSnap = await transaction.get(seatRefs[i]);
            if (seatSnap.exists) {
              final seatData = seatSnap.data();
              if (seatData?['bookingId'] == bookingRef.id &&
                  seatData?['userId'] == uid) {
                ownedByThisBooking++;
              } else {
                takenByOthers.add(uniqueSeats[i]);
              }
            }
          }

          // If a previous retry already committed this exact booking before a
          // transient timeout/disconnect, succeed idempotently without writing again.
          if (ownedByThisBooking == seatRefs.length) {
            debugPrint(
              'addTicket: booking ${bookingRef.id} already committed on server',
            );
            return;
          }
          if (takenByOthers.isNotEmpty) {
            throw SeatUnavailableException(takenByOthers);
          }

          transaction.set(bookingRef, {
            'userId': uid,
            'isGuest': isGuest,
            'customerName': trimmedName,
            'phoneNumber': trimmedPhone,
            'movieId': movie.id,
            'movieTitle': movie.title,
            'movieSnapshot': movieSnapshot,
            'showtimeId': showtime.id,
            'hall': showtime.hall,
            'showDate': showDate,
            'showTime': showTime,
            'timeIndex': showtime.timeIndex,
            'seats': uniqueSeats,
            'total': total,
            'token': token,
            'bookedAt': FieldValue.serverTimestamp(),
          });

          for (var i = 0; i < seatRefs.length; i++) {
            transaction.set(seatRefs[i], {
              'seatId': uniqueSeats[i],
              'bookingId': bookingRef.id,
              'userId': uid,
              'bookedAt': FieldValue.serverTimestamp(),
            });
          }
        });
        debugPrint('addTicket: transaction committed (booking=${bookingRef.id})');
        break;
      } catch (e) {
        debugPrint('addTicket: error on attempt $attempt: $e');
        if (e is SeatUnavailableException ||
            e is ShowtimeUnavailableException ||
            e is StateError ||
            e is ArgumentError) {
          rethrow;
        }
        final isTransient = e is FirebaseException &&
            (e.code == 'unavailable' ||
                e.code == 'deadline-exceeded' ||
                e.code == 'aborted');
        if (!isTransient || attempt == maxAttempts) {
          rethrow;
        }
        final delay = Duration(milliseconds: 500 * (1 << (attempt - 1)));
        debugPrint('addTicket: retrying in ${delay.inMilliseconds}ms');
        await Future<void>.delayed(delay);
      }
    }

    final ticket = CinemaTicket(
      id: bookingRef.id,
      token: token,
      customerName: trimmedName,
      phoneNumber: trimmedPhone,
      movie: movie,
      showtimeId: showtime.id,
      hall: showtime.hall,
      timeIndex: showtime.timeIndex,
      showDate: showDate,
      showTime: showTime,
      seats: uniqueSeats,
      total: total,
      bookedAt: now,
      showAt: CinemaTicket._showDateTime(showDate, showTime),
    );
    if (!_tickets.any((item) => item.id == ticket.id)) _tickets.add(ticket);
    notifyListeners();
    return ticket;
  }

  CinemaTicket? ticketById(String id) {
    for (final ticket in _tickets) {
      if (ticket.id == id) return ticket;
    }
    return null;
  }

  /// Clears the in-memory view. Persisted Firestore bookings are not deleted.
  @visibleForTesting
  void clear() {
    _tickets.clear();
    notifyListeners();
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}

final bookingStore = BookingStore();
