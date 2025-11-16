import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:admin_portal_absensi/firebase_options.dart';
import 'package:admin_portal_absensi/services/app_router.dart';
import 'package:admin_portal_absensi/services/auth_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Inisialisasi Firebase untuk Web menggunakan file firebase_options.dart
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // Inisialisasi format tanggal Indonesia
  await initializeDateFormatting('id_ID', null);

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    // Gunakan ChangeNotifierProvider untuk menyediakan AuthService ke seluruh aplikasi
    return ChangeNotifierProvider(
      create: (context) => AuthService(),
      child: Consumer<AuthService>(
        builder: (context, authService, child) {
          // Buat router dan teruskan authService ke dalamnya
          final appRouter = AppRouter(authService);

          return MaterialApp.router(
            title: 'Portal Admin Absensi',
            theme: ThemeData(
              // Buat tema warna Merah Maroon (#800000)
              primarySwatch: createMaterialColor(const Color(0xFF800000)),
              scaffoldBackgroundColor: Colors.grey[100],
              cardTheme: CardThemeData(
                // <-- DIPERBAIKI: CardTheme -> CardThemeData
                elevation: 1,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              elevatedButtonTheme: ElevatedButtonThemeData(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF800000),
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
              inputDecorationTheme: InputDecorationTheme(
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: Colors.grey),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide:
                      const BorderSide(color: Color(0xFF800000), width: 2),
                ),
              ),
            ),
            debugShowCheckedModeBanner: false,
            // Gunakan routerConfig dari go_router
            routerConfig: appRouter.router, // Perbaikan: Panggil field .router
          );
        },
      ),
    );
  }
}

// Helper function untuk membuat MaterialColor (swatch) dari satu warna
MaterialColor createMaterialColor(Color color) {
  List strengths = <double>[.05];
  Map<int, Color> swatch = {};
  final int r = color.red, g = color.green, b = color.blue;

  for (int i = 1; i < 10; i++) {
    strengths.add(0.1 * i);
  }
  for (var strength in strengths) {
    final double ds = 0.5 - strength;
    swatch[(strength * 1000).round()] = Color.fromRGBO(
      r + ((ds < 0 ? r : (255 - r)) * ds).round(),
      g + ((ds < 0 ? g : (255 - g)) * ds).round(),
      b + ((ds < 0 ? b : (255 - b)) * ds).round(),
      1,
    );
  }
  return MaterialColor(color.value, swatch);
}
