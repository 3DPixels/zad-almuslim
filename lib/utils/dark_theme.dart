import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_fonts.dart';

ThemeData darkTheme() {
  return ThemeData(
    brightness: Brightness.dark,
    scaffoldBackgroundColor: AppColors.darkPageBG,
    colorScheme: const ColorScheme.dark(
      primary: AppColors.primary,
      secondary: AppColors.secondary,
      onSecondary: Colors.white,
      surface: AppColors.darkGreenSurface,
      // outline: AppColors.darkGreenBorder,
    ),
    fontFamily: AppFonts.ibmPlex,
    textTheme: const TextTheme(
      headlineLarge: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
      titleLarge: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
      titleMedium: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
      titleSmall: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),

      labelLarge: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
      labelMedium: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
      labelSmall: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
      bodyLarge: TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
      bodyMedium: TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
      bodySmall: TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
    ).apply(bodyColor: Colors.white, displayColor: Colors.white),
    textSelectionTheme: const TextSelectionThemeData(
      cursorColor: AppColors.primary,
      selectionColor: AppColors.secondary,
      selectionHandleColor: AppColors.primary,
    ),
    // navigationBarTheme: NavigationBarThemeData(
    //   backgroundColor: AppColors.darkGreenNavBarBG,
    //   // indicatorColor: AppColors.primary.withAlpha(100), // Toned down primary
    //   // iconTheme: WidgetStateProperty.all(
    //   //   const IconThemeData(color: Colors.white),
    //   // ),
    // ),
    // pageTransitionsTheme: PageTransitionsTheme(
    //   builders: {
    //     TargetPlatform.android: CupertinoPageTransitionsBuilder(),
    //     TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
    //   },
    // ),
    appBarTheme: AppBarTheme(
      centerTitle: true,
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.darkSurface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: AppColors.darkBorder),
      ),
      titleTextStyle: const TextStyle(
        fontFamily: AppFonts.ibmPlex,
        fontSize: 18,
        fontWeight: FontWeight.bold,
        color: Colors.white,
      ),
      contentTextStyle: const TextStyle(
        fontFamily: AppFonts.ibmPlex,
        fontSize: 14,
        height: 1.6,
        color: Colors.white70,
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      dragHandleColor: Color.fromARGB(70, 255, 255, 255),
      dragHandleSize: Size(60, 5),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: AppColors.darkSurface,
      behavior: SnackBarBehavior.floating,
      actionTextColor: AppColors.primary,
      contentTextStyle: const TextStyle(
        fontFamily: AppFonts.ibmPlex,
        fontSize: 14,
        color: Colors.white,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: AppColors.darkBorder),
      ),
    ),
  );
}
