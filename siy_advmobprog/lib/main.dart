import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// it starts the app and also provides the theme model for the widget tree.:>
void main() {
  runApp(
    ChangeNotifierProvider(
      create: (context) => ThemeModel(),
      child: const MyApp(),
    ),
  );
}

/// ths is the root widget of the app and that can switch to light and dark mode
class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  /// Builds the Material app using the current theme state.
  Widget build(BuildContext context) {
    final themeModel = Provider.of<ThemeModel>(context);

    return MaterialApp(
      theme: themeModel.isDark ? ThemeData.dark() : ThemeData.light(),
      home: const MyHome(),
    );
  }
}

/// to allow and can listen to changing of themes (dark/default mode)
class ThemeModel with ChangeNotifier {
  bool _isDark = false;

  bool get isDark => _isDark;

  void toggleTheme() {
    _isDark = !_isDark;
    notifyListeners();
  }
}

/// home screen with a switch to change screen and also a button for light and dark mode
class MyHome extends StatelessWidget {
  const MyHome({super.key});

  @override
  /// builds the home screen UI with theme controls and navigation
  Widget build(BuildContext context) {
    final themeModel = Provider.of<ThemeModel>(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('App State Example'),
        actions: [
          Switch(
            value: themeModel.isDark,
            onChanged: (_) => themeModel.toggleTheme(),
          ),
        ],
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text('Toggle the theme using the switch in the app bar.'),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const CounterScreen(),
                  ),
                );
              },
              child: const Text('Switch to Counter Screen :)'),
            ),
          ],
        ),
      ),
    );
  }
}

/// counter screen that shows local state inside the stateful widget
class CounterScreen extends StatefulWidget {
  const CounterScreen({super.key});

  @override
  /// builds the mutable state for counter/other screen
  State<CounterScreen> createState() => _CounterScreenState();
}

/// manager for counter and ui when action was taken by the user when the button is pressed
class _CounterScreenState extends State<CounterScreen> {
  int _counter = 0;

  /// adds counter screen that increments that updates the counter
  void _incrementCounter() {
    setState(() {
      _counter++;
    });
  }

  @override
  /// builds the counter screen and displays the current its number of  value.
  Widget build(BuildContext context) {
    final themeModel = Provider.of<ThemeModel>(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Counter Screen of Ephemeral State'),
        actions: [
          Switch(
            value: themeModel.isDark,
            onChanged: (_) => themeModel.toggleTheme(),
          ),
        ],
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text('You have pushed the button this many times:'),
            const SizedBox(height: 12),
            Text(
              '$_counter',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _incrementCounter,
              child: const Text('Press me'),
            ),
          ],
        ),
      ),
    );
  }
}
