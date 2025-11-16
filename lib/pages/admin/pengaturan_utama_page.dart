import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:admin_portal_absensi/constants/app_constants.dart';
import 'package:go_router/go_router.dart';

class PengaturanUtamaPage extends StatefulWidget {
  const PengaturanUtamaPage({super.key});

  @override
  State<PengaturanUtamaPage> createState() => _PengaturanUtamaPageState();
}

class _PengaturanUtamaPageState extends State<PengaturanUtamaPage> {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  Map<String, bool> _kelasStatus = {};
  bool _isLoading = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _loadKelasSettings();
  }

  Future<void> _loadKelasSettings() async {
    setState(() {
      _isLoading = true;
    });
    try {
      final settingsRef = _db.collection('settings').doc('kelas_status');
      final doc = await settingsRef.get();
      final Map<String, bool> statusMap = {};

      final data = doc.exists ? doc.data() as Map<String, dynamic> : {};

      // Loop dari master list untuk memastikan semua kelas ada
      for (String kelas in AppConstants.masterKelasList) {
        // Jika tidak ada di setting, default-nya true (aktif)
        statusMap[kelas] = data[kelas] ?? true;
      }

      setState(() {
        _kelasStatus = statusMap;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text("Gagal memuat status kelas: ${e.toString()}"),
            backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _saveKelasSettings() async {
    setState(() {
      _isSaving = true;
    });
    try {
      final settingsRef = _db.collection('settings').doc('kelas_status');
      // Gunakan 'set' untuk menimpa semua pengaturan dengan yang baru
      await settingsRef.set(_kelasStatus);

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text("Pengaturan status kelas berhasil disimpan!"),
            backgroundColor: Colors.green),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text("Gagal menyimpan pengaturan: ${e.toString()}"),
            backgroundColor: Colors.red),
      );
    } finally {
      setState(() {
        _isSaving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16.0),
      children: [
        // 1. Kartu Info Aplikasi
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: ListTile(
              leading: Icon(Icons.info_outline,
                  color: Theme.of(context).primaryColor),
              title: const Text("Info Aplikasi",
                  style: TextStyle(fontWeight: FontWeight.bold)),
              subtitle: const Text("Versi: ${AppConstants.appVersion}"),
            ),
          ),
        ),
        const SizedBox(height: 16),

        // 2. Kartu Pengaturan Lokasi
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: ListTile(
              leading: Icon(Icons.location_on_outlined,
                  color: Theme.of(context).primaryColor),
              title: const Text("Pengaturan Lokasi Absensi",
                  style: TextStyle(fontWeight: FontWeight.bold)),
              subtitle: const Text(
                  "Atur titik koordinat GPS dan radius untuk absensi siswa."),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                // Navigasi ke halaman pengaturan lokasi
                context.go('/admin/pengaturan/lokasi');
              },
            ),
          ),
        ),
        const SizedBox(height: 16),

        // 3. Kartu Status Kelas
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "Status Kelas Aktif",
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                Text(
                  "Non-aktifkan kelas yang tidak lagi digunakan (misal: sudah lulus) agar tidak muncul di filter.",
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const Divider(height: 24),
                _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : _buildKelasList(),
                const SizedBox(height: 16),
                _isSaving
                    ? const Center(child: CircularProgressIndicator())
                    : ElevatedButton.icon(
                        onPressed: _saveKelasSettings,
                        icon: const Icon(Icons.save),
                        label: const Text("Simpan Status Kelas"),
                      ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildKelasList() {
    // Urutkan kunci (nama kelas) dari map
    final sortedKelas = _kelasStatus.keys.toList()..sort();

    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: sortedKelas.length,
      itemBuilder: (context, index) {
        String kelas = sortedKelas[index];
        bool isActive = _kelasStatus[kelas] ?? true;
        return SwitchListTile(
          title: Text(kelas.replaceAll('_', ' ')),
          value: isActive,
          onChanged: (bool newValue) {
            setState(() {
              _kelasStatus[kelas] = newValue;
            });
          },
        );
      },
    );
  }
}
