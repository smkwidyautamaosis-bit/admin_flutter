import 'package:admin_portal_absensi/services/auth_service.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

class AdminDashboardShell extends StatefulWidget {
  final Widget child;
  const AdminDashboardShell({super.key, required this.child});

  @override
  State<AdminDashboardShell> createState() => _AdminDashboardShellState();
}

class _AdminDashboardShellState extends State<AdminDashboardShell> {
  int _selectedIndex = 0;

  void _onDestinationSelected(int index) {
    setState(() {
      _selectedIndex = index;
    });
    // Navigasi ke halaman yang sesuai
    switch (index) {
      case 0:
        context.go('/admin');
        break;
      case 1: // <-- PERBAIKAN: Baris ini sudah tidak dikomentari lagi
        context.go('/admin/buat-akun');
        break;
      case 2:
        context.go('/admin/insiden');
        break;
      case 3:
        context.go('/admin/konfirmasi');
        break;
      case 4:
        context.go('/admin/laporan');
        break;
      case 5:
        context.go('/admin/siswa');
        break;
      case 6:
        context.go('/admin/pengaturan');
        break;
      case 7:
        context.go('/admin/tahun-ajaran');
        break;
      default:
        context.go('/admin');
    }
  }

  // Helper untuk membangun item Navigasi (Mobile BottomNav)
  List<BottomNavigationBarItem> _buildNavItems() {
    return const [
      BottomNavigationBarItem(
        icon: Icon(Icons.dashboard_outlined),
        label: 'Dashboard',
      ),
      BottomNavigationBarItem(
        icon: Icon(Icons.person_add_outlined),
        label: 'Buat Akun',
      ),
      BottomNavigationBarItem(
        icon: Icon(Icons.warning_amber_rounded),
        label: 'Insiden',
      ),
      BottomNavigationBarItem(
        icon: Icon(Icons.playlist_add_check_rounded),
        label: 'Konfirmasi',
      ),
      BottomNavigationBarItem(
        icon: Icon(Icons.bar_chart_rounded),
        label: 'Laporan',
      ),
      BottomNavigationBarItem(
        icon: Icon(Icons.people_alt_outlined),
        label: 'Siswa',
      ),
      BottomNavigationBarItem(
        icon: Icon(Icons.settings_outlined),
        label: 'Pengaturan',
      ),
      BottomNavigationBarItem(
        icon: Icon(Icons.calendar_month_outlined),
        label: 'Tahun Ajaran',
      ),
    ];
  }

  // Helper untuk membangun item Navigasi (Desktop/Web Sidebar)
  List<NavigationRailDestination> _buildNavDestinations() {
    return const [
      NavigationRailDestination(
        icon: Icon(Icons.dashboard_outlined), // Perbaikan: outlined
        selectedIcon: Icon(Icons.dashboard),
        label: Text('Dashboard'),
      ),
      NavigationRailDestination(
        icon: Icon(Icons.person_add_outlined), // Perbaikan: outlined
        selectedIcon: Icon(Icons.person_add),
        label: Text('Buat Akun'),
      ),
      NavigationRailDestination(
        icon: Icon(Icons.warning_amber_rounded),
        selectedIcon: Icon(Icons.warning_rounded),
        label: Text('Insiden'),
      ),
      NavigationRailDestination(
        icon: Icon(Icons.playlist_add_check_rounded),
        selectedIcon: Icon(Icons.playlist_add_check_circle_rounded),
        label: Text('Konfirmasi'),
      ),
      NavigationRailDestination(
        icon: Icon(Icons.bar_chart_rounded),
        selectedIcon: Icon(Icons.bar_chart_rounded),
        label: Text('Laporan'),
      ),
      NavigationRailDestination(
        icon: Icon(Icons.people_alt_outlined),
        selectedIcon: Icon(Icons.people_alt_rounded),
        label: Text('Siswa'),
      ),
      NavigationRailDestination(
        icon: Icon(Icons.settings_outlined),
        selectedIcon: Icon(Icons.settings),
        label: Text('Pengaturan'),
      ),
      NavigationRailDestination(
        icon: Icon(Icons.calendar_month_outlined),
        selectedIcon: Icon(Icons.calendar_month_rounded),
        label: Text('Tahun Ajaran'),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    // Ambil AuthService untuk tombol logout
    final authService = Provider.of<AuthService>(context, listen: false);

    // Gunakan LayoutBuilder untuk desain responsif (Sidebar vs BottomNav)
    return LayoutBuilder(
      builder: (context, constraints) {
        // Cek lebar layar
        final bool isDesktop = constraints.maxWidth > 800;

        return Scaffold(
          appBar: AppBar(
            title: const Text("Portal Admin"),
            // Sembunyikan tombol menu jika sidebar terlihat
            leading: isDesktop
                ? null
                : Builder(
                    builder: (context) => IconButton(
                      icon: const Icon(Icons.menu),
                      onPressed: () => Scaffold.of(context).openDrawer(),
                    ),
                  ),
            actions: [
              IconButton(
                icon: const Icon(Icons.logout),
                tooltip: "Logout",
                onPressed: () {
                  authService.signOut();
                },
              ),
            ],
          ),
          // Gunakan Drawer untuk navigasi mobile
          drawer: isDesktop
              ? null
              : Drawer(
                  child: ListView(
                    padding: EdgeInsets.zero,
                    children: [
                      DrawerHeader(
                        decoration: BoxDecoration(
                          color: Theme.of(context).primaryColor,
                        ),
                        child: const Text(
                          'Menu Navigasi',
                          style: TextStyle(color: Colors.white, fontSize: 24),
                        ),
                      ),
                      // Bangun item navigasi dari helper
                      for (int i = 0; i < _buildNavItems().length; i++)
                        ListTile(
                          leading: _buildNavItems()[i].icon,
                          title: Text(_buildNavItems()[i].label ?? ''),
                          selected: _selectedIndex == i,
                          onTap: () {
                            _onDestinationSelected(i);
                            Navigator.pop(context); // Tutup drawer
                          },
                        ),
                    ],
                  ),
                ),
          body: Row(
            children: [
              // Tampilkan NavigationRail (Sidebar) jika desktop
              if (isDesktop)
                NavigationRail(
                  selectedIndex: _selectedIndex,
                  onDestinationSelected: _onDestinationSelected,
                  labelType: NavigationRailLabelType.all,
                  destinations: _buildNavDestinations(),
                  backgroundColor: Colors.white,
                  elevation: 2,
                ),
              // Garis pemisah
              if (isDesktop) const VerticalDivider(thickness: 1, width: 1),
              // Area konten utama
              Expanded(
                child: widget.child, // Tampilkan halaman yang aktif
              ),
            ],
          ),
        );
      },
    );
  }
}
