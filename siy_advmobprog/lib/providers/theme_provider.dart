import 'package:flutter/material.dart';

class ThemeProvider extends ChangeNotifier {
  bool _isDark = false;
  bool get isDark => _isDark;

  // added getters for dark and light theme for cleaner way to manage theming

  ThemeData get lightTheme => ThemeData.light(useMaterial3: true).copyWith(
      );

  ThemeData get darkTheme => ThemeData.dark(useMaterial3: true).copyWith(

      );

  void toggleTheme() {
    _isDark = !_isDark;
    notifyListeners();
  }
}
