import 'package:admin_portal_absensi/services/auth_service.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class WaliKelasDashboard extends StatelessWidget {
  const WaliKelasDashboard({super.key});

  @override
  Widget build(BuildContext context) {
    final authService = Provider.of<AuthService>(context, listen: false);

    return Scaffold(
      appBar: AppBar(
        title: Text("Dasbor Wali Kelas (${authService.role})"),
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
      body: Center(
        child:
            Text("Selamat datang, ${authService.user?.email ?? 'Wali Kelas'}!"),
      ),
    );
  }
}
