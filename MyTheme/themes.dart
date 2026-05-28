import 'dart:ui';

import 'package:flutter/material.dart';

class MyColors{
  static const Color mainDark = Color(0xFF242527);
  static const Color lightPurple = Color(0xFFF2ACFE);
  static const Color mainGreen = Color(0xFF05A695);
  ThemeData darkTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,

    // Defining the ColorScheme
    colorScheme: ColorScheme.dark(
      surface: MyColors.mainDark,
      // primary: AppColors.accentGreen,
      secondary: Colors.blueAccent,
      // onSurface: AppColors.textMain,
    ),

    // Customizing specific components
    scaffoldBackgroundColor: MyColors.mainDark,

    appBarTheme: const AppBarTheme(
      backgroundColor: MyColors.mainDark,
      elevation: 0,
      centerTitle: true,
    ),

    // cardTheme: CardTheme(
    //   color: AppColors.softGrey,
    //   shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    // ),
  );
}