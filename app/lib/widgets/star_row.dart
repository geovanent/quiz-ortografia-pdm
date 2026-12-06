import 'package:flutter/material.dart';

import '../game_rules.dart';
import '../theme.dart';

/// Cinco estrelas, das quais [stars] aparecem preenchidas.
class StarRow extends StatelessWidget {
  const StarRow({super.key, required this.stars, this.size = 20});

  final int stars;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$stars de $maxStars estrelas',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < maxStars; i++)
            Icon(
              i < stars ? Icons.star_rounded : Icons.star_outline_rounded,
              size: size,
              color: i < stars
                  ? GameColors.star
                  : Theme.of(context).colorScheme.outlineVariant,
            ),
        ],
      ),
    );
  }
}
