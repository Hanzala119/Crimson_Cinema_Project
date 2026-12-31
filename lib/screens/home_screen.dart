import 'package:flutter/material.dart';

import '../data/booking_store.dart';
import '../data/firestore_service.dart';
import '../data/sample_data.dart';
import '../theme/app_theme.dart';
import '../widgets/brand_title.dart';
import '../widgets/movie_card.dart';
import '../widgets/movie_poster.dart';
import 'movie_catalog_screen.dart';
import 'movie_details_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatefulWidget {
  final String userName;
  final String? uid;
  final String? startupError;
  const HomeScreen(
      {super.key, required this.userName, this.uid, this.startupError});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;
  List<Movie> _nowShowing = <Movie>[];
  List<Movie> _comingSoon = <Movie>[];
  bool _loadingCatalog = true;
  Object? _catalogError;

  @override
  void initState() {
    super.initState();
    if (widget.uid != null) {
      bookingStore.connect(widget.uid!);
    } else {
      bookingStore.disconnect();
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (widget.startupError != null && mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(widget.startupError!)));
      }
    });
    _loadCatalog();
  }

  Future<void> _loadCatalog() async {
    if (mounted) {
      setState(() {
        _loadingCatalog = true;
        _catalogError = null;
      });
    }
    try {
      final catalog = await FirestoreService.instance.loadMovies();
      if (!mounted) return;
      setState(() {
        _nowShowing = catalog.nowShowing;
        _comingSoon = catalog.comingSoon;
        _loadingCatalog = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadingCatalog = false;
        _catalogError = error;
      });
    }
  }

  void _openDetails(Movie movie) {
    if (!movie.bookingAvailable && _tab == 1) {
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

  void _openTickets() => Navigator.pushNamed(context, '/ticket');

  @override
  Widget build(BuildContext context) {
    final movies = _tab == 0 ? _nowShowing.skip(1).toList() : _comingSoon;
    final featured = _nowShowing.isNotEmpty
        ? _nowShowing.first
        : (_comingSoon.isNotEmpty ? _comingSoon.first : null);
    return Scaffold(
      body: SafeArea(child: _buildCatalog(movies, featured)),
      bottomNavigationBar: NavigationBar(
        height: 72,
        selectedIndex: 0,
        indicatorColor: AppColors.redSoft,
        onDestinationSelected: (index) {
          if (index == 1) _openTickets();
        },
        destinations: const [
          NavigationDestination(
              icon: Icon(Icons.home_outlined, size: 28),
              selectedIcon: Icon(Icons.home, size: 28, color: AppColors.red),
              label: 'Home'),
          NavigationDestination(
              icon: Icon(Icons.confirmation_number_outlined, size: 28),
              selectedIcon: Icon(Icons.confirmation_number,
                  size: 28, color: AppColors.red),
              label: 'My ticket'),
        ],
      ),
    );
  }

  Widget _buildCatalog(List<Movie> movies, Movie? featured) {
    if (_loadingCatalog) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 12),
            Text('Loading movies...',
                style:
                    TextStyle(fontSize: 12, color: AppColors.muted)),
          ],
        ),
      );
    }
    if (_catalogError != null) {
      return _CatalogState(
        icon: Icons.cloud_off,
        title: 'Could not load movies',
        message: '$_catalogError',
        onRetry: _loadCatalog,
      );
    }
    if (_nowShowing.isEmpty && _comingSoon.isEmpty) {
      return _CatalogState(
        icon: Icons.movie_outlined,
        title: 'No movies available',
        message: 'The movie catalogue is empty. Check your connection and retry.',
        onRetry: _loadCatalog,
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const BrandTitle(fontSize: 25),
                  const SizedBox(height: 5),
                  const Text('⌖ Saddar Branch, Peshawar',
                      style:
                          TextStyle(fontSize: 11, color: AppColors.muted)),
                ],
              ),
            ),
            IconButton(
              onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) =>
                          SettingsScreen(userName: widget.userName))),
              icon: const Icon(Icons.settings_outlined, size: 24),
              style: IconButton.styleFrom(
                  side: const BorderSide(color: AppColors.line),
                  fixedSize: const Size(46, 46)),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _TabChip(
                label: 'Now showing',
                selected: _tab == 0,
                onTap: () => setState(() => _tab = 0)),
            _TabChip(
                label: 'Coming soon',
                selected: _tab == 1,
                onTap: () => setState(() => _tab = 1)),
          ],
        ),
        const SizedBox(height: 18),
        if (featured != null) ...[
          GestureDetector(
            onTap: () => _openDetails(featured),
            child: MoviePoster(
              movie: featured,
              height: 190,
              fontSize: 34,
              overlay: Text('★ ${featured.rating} · Featured',
                  style: const TextStyle(color: Colors.white, fontSize: 11)),
            ),
          ),
          const SizedBox(height: 18),
        ],
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(_tab == 0 ? 'Now showing' : 'Coming soon',
                style:
                    const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
            TextButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => MovieCatalogScreen(
                    title: _tab == 0 ? 'Now showing' : 'Coming soon',
                    movies: _tab == 0 ? _nowShowing : _comingSoon,
                  ),
                ),
              ),
              child: const Text('See all'),
            ),
          ],
        ),
        if (movies.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Text(
              'No movies in this section yet.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: AppColors.muted),
            ),
          )
        else
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: movies.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 14,
                mainAxisSpacing: 18,
                childAspectRatio: .68),
            itemBuilder: (_, i) => MovieCard(
                movie: movies[i], onTap: () => _openDetails(movies[i])),
          ),
      ],
    );
  }
}

class _CatalogState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final VoidCallback? onRetry;

  const _CatalogState({
    required this.icon,
    required this.title,
    required this.message,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 44, color: AppColors.muted),
            const SizedBox(height: 12),
            Text(title,
                textAlign: TextAlign.center,
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, height: 1.5, color: AppColors.muted),
            ),
            if (onRetry != null) ...[
              const SizedBox(height: 12),
              TextButton(onPressed: onRetry, child: const Text('Retry')),
            ],
          ],
        ),
      ),
    );
  }
}

class _TabChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _TabChip(
      {required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
              color: selected ? AppColors.red : Colors.white,
              borderRadius: BorderRadius.circular(10),
              border:
                  Border.all(color: selected ? AppColors.red : AppColors.line)),
          child: Text(label,
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                  color: selected ? Colors.white : AppColors.muted)),
        ),
      );
}
