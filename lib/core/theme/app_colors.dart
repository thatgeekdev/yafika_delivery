import 'package:flutter/material.dart';

/// Paleta da Yafika, tirada do protótipo visual (`docs/prototipo/main.dart`).
///
/// É o único sítio onde as cores de marca estão definidas: o tema inteiro
/// deriva destes valores.
abstract final class AppColors {
  /// Cor principal da marca (vinho).
  static const Color wine = Color(0xFF780E22);

  /// Vinho escuro, para estados premidos e superfícies escuras.
  static const Color wineDark = Color(0xFF590A19);

  /// Vinho mais vivo, para o brilho dos degradés.
  static const Color wineLight = Color(0xFFA3243F);

  /// Vinho muito claro, para fundos de destaque.
  static const Color wineSoft = Color(0xFFF7EDEF);

  /// Dourado quente, o toque de luxo (selos, destaques, estrelas).
  static const Color gold = Color(0xFFE9B44C);

  /// Fundo geral dos ecrãs (creme quente, mais suave que o cinzento).
  static const Color background = Color(0xFFFAF6F4);

  /// Texto principal e secundário.
  static const Color text = Color(0xFF222222);
  static const Color textMuted = Color(0xFF767676);

  /// Linhas e contornos.
  static const Color border = Color(0xFFE8E0E2);

  /// Feedback positivo (pedido entregue, pagamento confirmado).
  static const Color success = Color(0xFF3FAE62);

  /// Avisos (pedido atrasado, limite de dinheiro).
  static const Color warning = Color(0xFFF3A11A);

  /// Degradé da marca: cabeçalhos, selos e ecrãs de entrada.
  static const LinearGradient brandGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [wineLight, wine, wineDark],
    stops: [0, 0.55, 1],
  );

  /// Sombra suave dos cartões elevados.
  static List<BoxShadow> get softShadow => [
    BoxShadow(
      color: wine.withValues(alpha: 0.08),
      blurRadius: 24,
      offset: const Offset(0, 8),
    ),
  ];
}
