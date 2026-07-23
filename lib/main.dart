import 'package:flutter/material.dart';
import 'package:whizpad_controller_test/core/app_theme.dart';
import 'package:whizpad_controller_test/navigation/main_screen.dart';

void main() {
  runApp(MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Controller App',
      theme: AppTheme.lightTheme, // Moved to app_theme.dart
      home: MainScreen(),
      debugShowCheckedModeBanner: false,
    );
  }
}
