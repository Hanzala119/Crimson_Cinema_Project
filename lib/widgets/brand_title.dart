import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

// "Crimson Cinemas" title used on the login and home screens.
class BrandTitle extends StatelessWidget {
  final double fontSize;

  const BrandTitle({super.key, this.fontSize = 28});

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        children: const [
          TextSpan(text: 'Crimson '),
          TextSpan(text: 'Cinemas', style: TextStyle(color: AppColors.red)),
        ],
      ),
      style: TextStyle(
        fontSize: fontSize,
        fontWeight: FontWeight.w800,
        color: AppColors.ink,
        height: 1.05,
      ),
    );
  }
}
