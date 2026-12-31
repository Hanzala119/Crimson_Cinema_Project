import 'package:flutter/material.dart';

import '../data/sample_data.dart';
import '../theme/app_theme.dart';

// Network poster with a gradient fallback for offline use.
class MoviePoster extends StatelessWidget {
  final Movie movie;
  final double? height;
  final double fontSize;
  final BorderRadius? radius;
  final Widget? overlay;

  const MoviePoster({
    super.key,
    required this.movie,
    this.height,
    this.fontSize = 22,
    this.radius,
    this.overlay,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: radius ?? BorderRadius.circular(AppSizes.radius),
      child: Container(
        height: height,
        width: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: movie.colors),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.network(
              movie.posterUrl,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    movie.colors.last.withValues(alpha: .88),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Align(
                    alignment: Alignment.bottomLeft,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(movie.title,
                          maxLines: 1,
                          softWrap: false,
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: fontSize,
                              fontWeight: FontWeight.w800,
                              height: 1.05)),
                    ),
                  ),
                  if (overlay != null)
                    Align(alignment: Alignment.topLeft, child: overlay!),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
