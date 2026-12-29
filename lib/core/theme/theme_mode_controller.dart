import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Escolha de aspecto do utilizador: claro, escuro ou o do telemóvel.
/// Guarda-se só a preferência, nada de sensível.
class ThemeModeController extends Notifier<ThemeMode> {
  static const String storageKey = 'yafika.theme_mode.v1';

  @override
  ThemeMode build() {
    _load();
    return ThemeMode.system;
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final mode = decode(prefs.getString(storageKey));
      if (mode != null && mode != state) state = mode;
    } on Object {
      // Sem acesso ao armazenamento, segue o telemóvel.
    }
  }

  Future<void> set(ThemeMode mode) async {
    state = mode;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(storageKey, mode.name);
    } on Object {
      // A escolha vale para esta sessão mesmo que não fique guardada.
    }
  }

  static ThemeMode? decode(String? value) {
    for (final mode in ThemeMode.values) {
      if (mode.name == value) return mode;
    }
    return null;
  }
}

final themeModeProvider = NotifierProvider<ThemeModeController, ThemeMode>(
  ThemeModeController.new,
);
