import 'package:flutter/material.dart';

import '../data/sample_data.dart';
import '../theme/app_theme.dart';
import '../widgets/movie_card.dart';
import 'movie_details_screen.dart';

class MovieCatalogScreen extends StatelessWidget {
  final String title;
  final List<Movie> movies;

  const MovieCatalogScreen({
    super.key,
    required this.title,
    required this.movies,
  });

  void _openMovie(BuildContext context, Movie movie) {
    if (!movie.bookingAvailable) {
      showDialog<void>(
        context: context,
        builder: (_) => AlertDialog(
          title: const Text('Coming soon'),
          content: const Text('This movie has not premiered in cinemas yet.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('OK'),
            ),
          ],
        ),
      );
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => MovieDetailsScreen(movie: movie)),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(title)),
        body: GridView.builder(
          padding: const EdgeInsets.all(AppSizes.pagePadding),
          itemCount: movies.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 14,
            mainAxisSpacing: 18,
            childAspectRatio: .68,
          ),
          itemBuilder: (context, index) => MovieCard(
            movie: movies[index],
            onTap: () => _openMovie(context, movies[index]),
          ),
        ),
      );
}
