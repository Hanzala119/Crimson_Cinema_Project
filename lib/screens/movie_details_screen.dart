import 'package:flutter/material.dart';

import '../data/firestore_service.dart';
import '../data/sample_data.dart';
import '../data/showtime.dart';
import '../theme/app_theme.dart';
import '../widgets/movie_poster.dart';
import '../widgets/primary_button.dart';
import 'seat_selection_screen.dart';

class MovieDetailsScreen extends StatefulWidget {
  final Movie movie;

  const MovieDetailsScreen({super.key, required this.movie});

  @override
  State<MovieDetailsScreen> createState() => _MovieDetailsScreenState();
}

class _MovieDetailsScreenState extends State<MovieDetailsScreen> {
  List<Showtime> _showtimes = [];
  bool _loadingShowtimes = true;
  Object? _showtimesError;
  Showtime? _selectedShowtime;

  @override
  void initState() {
    super.initState();
    _loadShowtimes();
  }

  Future<void> _loadShowtimes() async {
    try {
      final showtimes =
          await FirestoreService.instance.loadShowtimes(movieId: widget.movie.id);
      if (!mounted) return;
      setState(() {
        _showtimes = showtimes;
        _loadingShowtimes = false;
        _showtimesError = null;
        final upcoming = showtimes.where((showtime) => !showtime.isPast).toList();
        _selectedShowtime =
            upcoming.isEmpty ? null : _initialShowtime(upcoming);
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadingShowtimes = false;
        _showtimesError = error;
      });
    }
  }

  void _retry() {
    setState(() {
      _loadingShowtimes = true;
      _showtimesError = null;
    });
    _loadShowtimes();
  }

  Showtime _initialShowtime(List<Showtime> showtimes) {
    final earliest = showtimes.first;
    for (final showtime in showtimes) {
    if (showtime.showDate == earliest.showDate &&
        showtime.showTime == '5:30 PM') {
        return showtime;
      }
    }
    return earliest;
  }

  @override
  Widget build(BuildContext context) {
    final movie = widget.movie;
    final upcomingShowtimes = _showtimes.where((showtime) => !showtime.isPast).toList();
    final selectedShowtime = _selectedShowtime != null &&
            upcomingShowtimes.any((showtime) => showtime.id == _selectedShowtime!.id)
        ? _selectedShowtime
        : null;
    final dates = <String>[];
    for (final showtime in upcomingShowtimes) {
      if (!dates.contains(showtime.showDate)) dates.add(showtime.showDate);
    }
    final canBook = movie.bookingAvailable &&
        selectedShowtime != null &&
        !_loadingShowtimes &&
        _showtimesError == null;

    return Scaffold(
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          Stack(
            children: [
              MoviePoster(
                movie: movie,
                height: 260,
                fontSize: 40,
                radius:
                    const BorderRadius.vertical(bottom: Radius.circular(28)),
              ),
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: CircleAvatar(
                    backgroundColor: Colors.white,
                    child: IconButton(
                      icon: const Icon(Icons.arrow_back, color: AppColors.ink),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.all(AppSizes.pagePadding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  movie.title,
                  style:
                      const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _Tag('★ ${movie.rating}', highlight: true),
                    _Tag(movie.genre),
                    _Tag(movie.duration),
                    const _Tag('PG-13'),
                  ],
                ),
                const SizedBox(height: 18),
                const Text('Story',
                    style:
                        TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                Text(
                  movie.story,
                  style: const TextStyle(
                      fontSize: 13, height: 1.7, color: AppColors.muted),
                ),
                const SizedBox(height: 20),
                const Text('Choose a date and showtime',
                    style:
                        TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                const SizedBox(height: 10),
                if (_loadingShowtimes) ...[
                  const Center(
                      child: Padding(
                          padding: EdgeInsets.symmetric(vertical: 18),
                          child: CircularProgressIndicator())),
                  const Text('Loading showtimes...',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12, color: AppColors.muted)),
                ] else if (_showtimesError != null) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.redSoft,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Could not load showtimes.',
                          style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppColors.redDark),
                        ),
                        const SizedBox(height: 4),
                        Text('$_showtimesError',
                            style: const TextStyle(
                                fontSize: 12, color: AppColors.redDark)),
                        TextButton(
                          onPressed: _retry,
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                ] else if (upcomingShowtimes.isEmpty) ...[
                  const Text(
                    'No upcoming showtimes are available for this movie.',
                    style: TextStyle(fontSize: 13, color: AppColors.muted),
                  ),
                ] else ...[
                  for (final date in dates) ...[
                    Padding(
                      padding: EdgeInsets.only(
                          top: dates.indexOf(date) == 0 ? 0 : 14, bottom: 6),
                      child: Text(date,
                          style: const TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w600)),
                    ),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final showtime in upcomingShowtimes
                            .where((s) => s.showDate == date))
                          ChoiceChip(
                            label: Text(showtime.showTime),
                            selected: selectedShowtime?.id == showtime.id,
                            selectedColor: AppColors.red,
                            showCheckmark: false,
                            labelStyle: TextStyle(
                              color: selectedShowtime?.id == showtime.id
                                  ? Colors.white
                                  : AppColors.muted,
                              fontSize: 12,
                            ),
                            onSelected: (_) => setState(
                                () => _selectedShowtime = showtime),
                          ),
                      ],
                    ),
                  ],
                ],
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSizes.pagePadding),
          child: PrimaryButton(
            label: 'Book seats · Rs. ${movie.price} each',
            onPressed: !canBook
                ? null
                : () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => SeatSelectionScreen(
                          movie: movie,
                          showtime: selectedShowtime,
                        ),
                      ),
                    );
                  },
          ),
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  final String text;
  final bool highlight;

  const _Tag(this.text, {this.highlight = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: highlight ? AppColors.redSoft : Colors.white,
        borderRadius: BorderRadius.circular(8),
        border:
            Border.all(color: highlight ? AppColors.redSoft : AppColors.line),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          color: highlight ? AppColors.red : AppColors.muted,
        ),
      ),
    );
  }
}