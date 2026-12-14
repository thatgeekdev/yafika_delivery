import 'package:flutter/material.dart';

/// Ponto de entrada provisório. Os pontos de entrada reais
/// (`main_cliente.dart` e `main_entregador.dart`) chegam no commit seguinte.
void main() => runApp(const PlaceholderApp());

class PlaceholderApp extends StatelessWidget {
  const PlaceholderApp();

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      home: Scaffold(body: Center(child: Text('Yafika'))),
    );
  }
}
