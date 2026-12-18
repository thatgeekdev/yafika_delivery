import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Cabeçalho em degradé vinho com cantos arredondados em baixo e dois círculos
/// de luz ao fundo. Serve de topo ao ecrã inicial e de base a outros destaques.
class BrandHeader extends StatelessWidget {
  const BrandHeader({super.key, required this.child, this.bottomPadding = 24});

  final Widget child;
  final double bottomPadding;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(32)),
      child: DecoratedBox(
        decoration: const BoxDecoration(gradient: AppColors.brandGradient),
        child: Stack(
          children: [
            Positioned(
              right: -50,
              top: -40,
              child: _glow(180, 0.10),
            ),
            Positioned(
              left: -70,
              bottom: -90,
              child: _glow(200, 0.07),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(20, top + 12, 20, bottomPadding),
              child: child,
            ),
          ],
        ),
      ),
    );
  }

  Widget _glow(double size, double opacity) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: Colors.white.withValues(alpha: opacity),
    ),
  );
}

/// Selo redondo com o símbolo da marca (sem texto, para não duplicar rótulos).
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 56, this.onDark = false});

  final double size;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: onDark ? null : AppColors.brandGradient,
        color: onDark ? Colors.white.withValues(alpha: 0.16) : null,
        borderRadius: BorderRadius.circular(size * 0.32),
        boxShadow: onDark ? null : AppColors.softShadow,
      ),
      child: Icon(
        Icons.delivery_dining_rounded,
        color: Colors.white,
        size: size * 0.56,
      ),
    );
  }
}

/// Estado em forma de pílula: ponto de cor e uma única etiqueta de texto.
class StatusPill extends StatelessWidget {
  const StatusPill({super.key, required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: color,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
