import 'package:admin_portal_absensi/pages/admin/admin_home_page.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:admin_portal_absensi/services/auth_service.dart';
import 'package:admin_portal_absensi/pages/login_page.dart';
import 'package:admin_portal_absensi/pages/admin_dashboard_shell.dart';
import 'package:admin_portal_absensi/pages/admin/konfirmasi_page.dart';
import 'package:admin_portal_absensi/pages/admin/laporan_insiden_page.dart';
import 'package:admin_portal_absensi/pages/admin/laporan_page.dart';
import 'package:admin_portal_absensi/pages/admin/siswa_page.dart';
import 'package:admin_portal_absensi/pages/admin/profil_siswa_page.dart';
import 'package:admin_portal_absensi/pages/admin/pengaturan_utama_page.dart';
import 'package:admin_portal_absensi/pages/admin/pengaturan_lokasi_page.dart';
import 'package:admin_portal_absensi/pages/admin/tahun_ajaran_page.dart';
import 'package:admin_portal_absensi/pages/admin/buat_akun_page.dart'; // <-- Rute ini diimpor

// Import halaman placeholder untuk peran lain
import 'package:admin_portal_absensi/pages/walikelas_dashboard.dart';
import 'package:admin_portal_absensi/pages/piket_dashboard.dart';
import 'package:admin_portal_absensi/pages/osis_dashboard.dart';

class AppRouter {
  final AuthService authService;
  late final GoRouter router;

  AppRouter(this.authService) {
    router = GoRouter(
      refreshListenable: authService,
      initialLocation: '/login',
      routes: [
        GoRoute(
          path: '/login',
          name: 'login',
          builder: (context, state) => const LoginPage(),
        ),

        // Rute untuk Admin (menggunakan ShellRoute)
        ShellRoute(
          builder: (context, state, child) {
            return AdminDashboardShell(child: child);
          },
          routes: [
            GoRoute(
              path: '/admin',
              name: 'admin',
              builder: (context, state) => const AdminHomePage(),
              routes: [
                GoRoute(
                  path: 'buat-akun', // <-- Rute ini didefinisikan
                  name: 'buat-akun',
                  builder: (context, state) => const BuatAkunPage(),
                ),
                GoRoute(
                  path: 'insiden',
                  name: 'insiden',
                  builder: (context, state) => const LaporanInsidenPage(),
                ),
                GoRoute(
                  path: 'konfirmasi',
                  name: 'konfirmasi',
                  builder: (context, state) => const KonfirmasiPage(),
                ),
                GoRoute(
                  path: 'laporan',
                  name: 'laporan',
                  builder: (context, state) => const LaporanPage(),
                ),
                GoRoute(
                    path: 'siswa',
                    name: 'siswa',
                    builder: (context, state) => const SiswaPage(),
                    routes: [
                      GoRoute(
                        path: ':nis',
                        name: 'profil-siswa',
                        builder: (context, state) {
                          final nis = state.pathParameters['nis']!;
                          return ProfilSiswaPage(nis: nis);
                        },
                      ),
                    ]),
                GoRoute(
                    path: 'pengaturan',
                    name: 'pengaturan',
                    builder: (context, state) => const PengaturanUtamaPage(),
                    routes: [
                      GoRoute(
                        path: 'lokasi',
                        name: 'pengaturan-lokasi',
                        builder: (context, state) =>
                            const PengaturanLokasiPage(),
                      )
                    ]),
                GoRoute(
                  path: 'tahun-ajaran',
                  name: 'tahun-ajaran',
                  builder: (context, state) => const TahunAjaranPage(),
                ),
              ],
            ),
          ],
        ),

        // Rute untuk Wali Kelas
        GoRoute(
          path: '/wali_kelas',
          name: 'wali_kelas',
          builder: (context, state) => const WaliKelasDashboard(),
        ),

        // Rute untuk Guru Piket
        GoRoute(
          path: '/guru_piket',
          name: 'guru_piket',
          builder: (context, state) => const PiketDashboard(),
        ),

        // Rute untuk OSIS
        GoRoute(
          path: '/osis',
          name: 'osis',
          builder: (context, state) => const OsisDashboard(),
        ),
      ],

      // Logika REDIRECT
      redirect: (BuildContext context, GoRouterState state) {
        final authState = authService.authState;
        final role = authService.role;

        final isLoggingIn = state.matchedLocation == '/login';

        if (authState == AuthState.unknown) {
          return null;
        }

        if (authState == AuthState.unauthenticated) {
          return isLoggingIn ? null : '/login';
        }

        if (role == null) {
          authService.signOut();
          return '/login';
        }

        if (isLoggingIn) {
          return _getRedirectPathByRole(role);
        }

        final expectedPath = _getRedirectPathByRole(role);
        // PENTING: Pengecekan ini memastikan /admin/buat-akun diizinkan
        if (!state.matchedLocation.startsWith(expectedPath)) {
          return expectedPath;
        }

        return null;
      },
    );
  }

  // Helper untuk mendapatkan path berdasarkan peran
  String _getRedirectPathByRole(String role) {
    switch (role) {
      case 'admin':
        return '/admin';
      case 'wali_kelas':
        return '/wali_kelas';
      case 'guru_piket':
        return '/guru_piket';
      case 'osis':
        return '/osis';
      default:
        return '/login'; // Fallback
    }
  }
}
