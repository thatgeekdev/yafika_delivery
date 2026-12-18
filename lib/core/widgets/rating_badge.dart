import 'package:flutter/material.dart';

/// "4,3 (12)" with a star, or "Novo" while the store has no ratings.
class RatingBadge extends StatelessWidget {
  const RatingBadge({super.key, required this.average, required this.count});

  final double? average;
  final int count;

  /// Mozambican Portuguese uses the decimal comma.
  static String format(double value) => value.toStringAsFixed(1).replaceAll('.', ',');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (average == null || count == 0) {
      return Text('Novo', key: const Key('rating-new'), style: theme.textTheme.bodySmall);
    }

    return Row(
      key: const Key('rating-badge'),
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.star_rounded, size: 16, color: Colors.amber),
        const SizedBox(width: 2),
        Text('${format(average!)} ($count)', style: theme.textTheme.bodySmall),
      ],
    );
  }
}
