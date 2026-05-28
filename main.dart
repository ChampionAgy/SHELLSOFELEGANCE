import 'package:flutter/material.dart';
import 'package:smart_elegant/pages/login_page.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  // This widget is the root of your application.
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: .fromSeed(seedColor: Colors.black12),
        iconTheme: IconThemeData(color: Colors.white), // Overrides the back arrow globally to white
      ),
      color: Colors.black12,
      home: const LoginPage(),
    );
  }
}
