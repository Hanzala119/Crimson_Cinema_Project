import 'package:flutter/material.dart';

// Local catalogue data. Posters are loaded from TMDB's public image CDN.
class Movie {
  final String title;
  final String genre;
  final String duration;
  final String rating;
  final String story;
  final int price;
  final List<Color> colors;
  final String posterUrl;
  final bool bookingAvailable;
  final bool isComingSoon;
  final List<String> showDates;
  final List<List<String>> showTimesByDate;
  final String? idOverride;

  String get id => idOverride ?? _normalizeId(title);

  static String _normalizeId(String title) => title
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-|-$'), '');

  const Movie({
    required this.title,
    required this.genre,
    required this.duration,
    required this.rating,
    required this.story,
    required this.price,
    required this.colors,
    required this.posterUrl,
    this.bookingAvailable = true,
    this.isComingSoon = false,
    this.showDates = const ['16 Jan 2027'],
    this.showTimesByDate = const [
      ['5:30 PM', '7:00 PM', '9:00 PM'],
      ['5:30 PM', '7:00 PM', '9:00 PM'],
    ],
    this.idOverride,
  });

  String showDateFor(int slotIndex) => showDates[slotIndex ~/ 3];

  String showTimeFor(int slotIndex) =>
      showTimesByDate[slotIndex ~/ 3][slotIndex % 3];

  Map<String, Object?> toFirestore() => {
        'id': id,
        'title': title,
        'genre': genre,
        'duration': duration,
        'rating': rating,
        'story': story,
        'price': price,
        'colors': colors.map((color) => color.toARGB32()).toList(),
        'posterUrl': posterUrl,
        'bookingAvailable': bookingAvailable,
        'isComingSoon': isComingSoon,
        'showDates': List<String>.from(showDates),
        // Firestore client SDKs (including Android) reject nested arrays.
        // Store the 2D schedule as an indexed map of string lists instead.
        'showTimesByDate': {
          for (var i = 0; i < showTimesByDate.length; i++)
            '$i': List<String>.from(showTimesByDate[i]),
        },
      };

  static List<List<String>> _parseShowTimesByDate(Object? raw) {
    if (raw is List) {
      return raw
          .map((value) => value is List
              ? value.map((item) => item.toString()).toList()
              : <String>[])
          .toList();
    }
    if (raw is Map) {
      final entries = raw.entries.toList()
        ..sort((a, b) {
          final aIndex = int.tryParse(a.key.toString());
          final bIndex = int.tryParse(b.key.toString());
          if (aIndex != null && bIndex != null) {
            return aIndex.compareTo(bIndex);
          }
          return a.key.toString().compareTo(b.key.toString());
        });
      return entries
          .map((entry) => entry.value is List
              ? (entry.value as List).map((item) => item.toString()).toList()
              : <String>[])
          .toList();
    }
    return const [
      ['5:30 PM', '7:00 PM', '9:00 PM'],
      ['5:30 PM', '7:00 PM', '9:00 PM'],
    ];
  }

  factory Movie.fromFirestore(Map<String, dynamic> data,
      {String? docId}) {
    final rawColors = data['colors'];
    final parsedColors = rawColors is List && rawColors.isNotEmpty
        ? rawColors.map((value) => Color((value as num).toInt())).toList()
        : const [Color(0xFFE50914), Color(0xFF3D0509)];
    final rawShowDates = data['showDates'];
    final parsedShowDates = rawShowDates is List
        ? rawShowDates.map((value) => value.toString()).toList()
        : const ['16 Jan 2027'];
    return Movie(
      idOverride: docId ?? (data['id'] as String?),
      title: data['title'] as String,
      genre: data['genre'] as String? ?? '',
      duration: data['duration'] as String? ?? '',
      rating: data['rating'] as String? ?? '',
      story: data['story'] as String? ?? '',
      price: (data['price'] as num?)?.toInt() ?? 0,
      colors: parsedColors,
      posterUrl: data['posterUrl'] as String? ?? '',
      bookingAvailable: data['bookingAvailable'] as bool? ?? true,
      isComingSoon: data['isComingSoon'] as bool? ?? false,
      showDates: parsedShowDates,
      showTimesByDate: _parseShowTimesByDate(data['showTimesByDate']),
    );
  }
}

const List<Movie> sampleMovies = [
  Movie(
    title: 'Inception',
    genre: 'Action',
    duration: '2h 28m',
    rating: '8.8',
    story:
        'A skilled extractor who steals secrets through shared dreams is offered a chance to erase his past by planting an idea in the mind of a powerful heir.',
    price: 900,
    colors: [Color(0xFFE50914), Color(0xFF3D0509)],
    posterUrl:
        'https://image.tmdb.org/t/p/w500/9gk7adHYeDvHkCSEqAvQNLV5Uge.jpg',
    showDates: ['16 Jan 2027', '23 Jan 2027'],
  ),
  Movie(
    title: 'Joker',
    genre: 'Crime',
    duration: '2h 02m',
    rating: '8.4',
    story:
        'A troubled comedian begins a downward spiral that transforms him into Gotham City\'s most notorious criminal.',
    price: 800,
    colors: [Color(0xFFFF3B44), Color(0xFF5C0308)],
    posterUrl:
        'https://image.tmdb.org/t/p/w500/udDclJoHjfjb8Ekgsd4FDteOkCU.jpg',
    showDates: ['17 Jan 2027', '24 Jan 2027'],
  ),
  Movie(
    title: 'Interstellar',
    genre: 'Science Fiction',
    duration: '2h 49m',
    rating: '8.7',
    story:
        'A team of explorers travels through a wormhole in space in search of a new home for humanity.',
    price: 850,
    colors: [Color(0xFFFF6B73), Color(0xFF7A0A10)],
    posterUrl:
        'https://image.tmdb.org/t/p/w500/gEU2QniE6E77NI6lCU6MxlNBvIx.jpg',
    showDates: ['18 Jan 2027', '25 Jan 2027'],
  ),
  Movie(
    title: 'Matrix',
    genre: 'Science Fiction',
    duration: '2h 16m',
    rating: '8.7',
    story:
        'A computer hacker discovers that the world he knows is an elaborate simulation and joins a rebellion against its creators.',
    price: 800,
    colors: [Color(0xFF2C8B57), Color(0xFF031A12)],
    posterUrl:
        'https://image.tmdb.org/t/p/w500/f89U3ADr1oiB1s9GkdPOEpXUk5H.jpg',
    showDates: ['19 Jan 2027', '26 Jan 2027'],
  ),
  Movie(
    title: 'Gravity',
    genre: 'Thriller',
    duration: '1h 31m',
    rating: '7.7',
    story:
        'Two astronauts fight to survive after a disaster leaves them drifting alone in space.',
    price: 780,
    colors: [Color(0xFF6A9BC4), Color(0xFF07111D)],
    posterUrl: 'https://flxt.tmsimg.com/assets/p9248657_p_v8_ak.jpg',
    showDates: ['20 Jan 2027', '27 Jan 2027'],
  ),
  Movie(
    title: 'Tenet',
    genre: 'Action',
    duration: '2h 30m',
    rating: '7.3',
    story:
        'An agent travels through a twilight world of international espionage to prevent a global catastrophe.',
    price: 820,
    colors: [Color(0xFF4D697D), Color(0xFF081117)],
    posterUrl:
        'https://image.tmdb.org/t/p/w500/4ISu3R5OQQ39aWCzWWYrB9reSQD.jpg',
    showDates: ['21 Jan 2027', '28 Jan 2027'],
  ),
];

const List<Movie> comingSoonMovies = [
  Movie(
    title: 'Oppenheimer',
    genre: 'Drama',
    duration: '3h 00m',
    rating: '8.6',
    story:
        'The story of J. Robert Oppenheimer and the scientific team whose work created the first atomic bomb.',
    price: 750,
    colors: [Color(0xFFE50914), Color(0xFF8F0710)],
    posterUrl:
        'https://image.tmdb.org/t/p/w500/8Gxv8gSFCU0XGDykEGv7zR1n2ua.jpg',
    showDates: ['22 Jan 2027', '29 Jan 2027'],
    isComingSoon: true,
    bookingAvailable: false,
  ),
  Movie(
    title: 'Frozen',
    genre: 'Animation',
    duration: '1h 42m',
    rating: '7.4',
    story:
        'When a newly crowned queen accidentally unleashes an eternal winter, her sister sets out to bring her home and save the kingdom.',
    price: 800,
    colors: [Color(0xFFFF4A52), Color(0xFFA30811)],
    posterUrl:
        'https://image.tmdb.org/t/p/original/2QpwOpRaHm5dpDj23oAzYhIEuQS.jpg',
    showDates: ['23 Jan 2027', '30 Jan 2027'],
    isComingSoon: true,
    bookingAvailable: false,
  ),
  Movie(
    title: 'Dune',
    genre: 'Science Fiction',
    duration: '2h 46m',
    rating: '8.6',
    story:
        'Paul Atreides unites with Chani and the Fremen while seeking revenge against the conspirators who destroyed his family.',
    price: 850,
    colors: [Color(0xFFE59B3A), Color(0xFF4A1706)],
    posterUrl:
        'https://image.tmdb.org/t/p/w500/1pdfLvkbY9ohJlCjQH2CZjjYVvJ.jpg',
    showDates: ['24 Jan 2027', '31 Jan 2027'],
    isComingSoon: true,
  ),
  Movie(
    title: 'Avatar',
    genre: 'Adventure',
    duration: '3h 12m',
    rating: '7.6',
    story:
        'Jake Sully and Neytiri protect their family while exploring the oceans and clans of Pandora.',
    price: 900,
    colors: [Color(0xFF2A9FD6), Color(0xFF062C4D)],
    posterUrl:
        'https://image.tmdb.org/t/p/w500/t6HIqrRAclMCA60NsSmeqe9RmNV.jpg',
    showDates: ['25 Jan 2027', '15 Jan 2027'],
    isComingSoon: true,
  ),
  Movie(
    title: 'Memento',
    genre: 'Mystery',
    duration: '1h 53m',
    rating: '8.4',
    story:
        'A man with short-term memory loss hunts for the person responsible for a devastating crime.',
    price: 800,
    colors: [Color(0xFF2C8B57), Color(0xFF031A12)],
    posterUrl:
        'https://moviepostermexico.com/cdn/shop/products/memento_xxlg_530x%402x.jpg?v=1579537209',
    showDates: ['26 Jan 2027', '16 Jan 2027'],
    isComingSoon: true,
    bookingAvailable: false,
  ),
  Movie(
    title: 'Whiplash',
    genre: 'Drama',
    duration: '1h 47m',
    rating: '8.5',
    story:
        'An ambitious young drummer enters a demanding music conservatory and clashes with an intense instructor.',
    price: 780,
    colors: [Color(0xFF6A9BC4), Color(0xFF07111D)],
    posterUrl:
        'https://image.tmdb.org/t/p/w500/7fn624j5lj3xTme2SgiLCeuedmO.jpg',
    showDates: ['27 Jan 2027', '17 Jan 2027'],
    isComingSoon: true,
  ),
  Movie(
    title: 'Alien',
    genre: 'Horror',
    duration: '1h 57m',
    rating: '8.5',
    story:
        'The crew of a commercial spacecraft encounters a deadly lifeform after answering a mysterious distress signal.',
    price: 820,
    colors: [Color(0xFF4D697D), Color(0xFF081117)],
    posterUrl:
        'https://image.tmdb.org/t/p/w500/vfrQk5IPloGg1v9Rzbh2Eg3VGyM.jpg',
    showDates: ['28 Jan 2027', '18 Jan 2027'],
    isComingSoon: true,
  ),
];

const List<String> showTimes = [
  '5:30 PM',
  '7:00 PM',
  '9:00 PM',
];

const List<String> seatRows = ['A', 'B', 'C', 'D', 'E', 'F'];
const int seatsPerRow = 8;

// Seats that are already booked (sample data).
const Set<String> bookedSeats = {
  'A2',
  'A3',
  'B5',
  'B6',
  'C1',
  'C2',
  'D4',
  'D7',
  'E3',
  'E8',
  'F5',
  'F6',
};
