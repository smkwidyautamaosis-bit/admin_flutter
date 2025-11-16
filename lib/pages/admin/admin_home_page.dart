import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:admin_portal_absensi/services/attendance_service.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:admin_portal_absensi/constants/app_constants.dart';

class AdminHomePage extends StatefulWidget {
  const AdminHomePage({super.key});

  @override
  State<AdminHomePage> createState() => _AdminHomePageState();
}

class _AdminHomePageState extends State<AdminHomePage> {
  // Tambahkan state untuk loading tombol
  bool _isProcessingSelesai = false;
  final AttendanceService _attendanceService = AttendanceService();

  // Fungsi untuk menangani klik tombol "Selesai Absensi"
  void _handleSelesaiAbsensi() async {
    // Tampilkan dialog konfirmasi
    final bool? shouldProcess = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Konfirmasi Selesai Absensi'),
          content: const Text(
              'Anda yakin? Siswa yang belum hadir akan dikirim ke halaman konfirmasi untuk ditinjau statusnya (Alpha?).'),
          actions: <Widget>[
            TextButton(
              child: const Text('Batal'),
              onPressed: () {
                Navigator.of(context).pop(false); // Kembalikan false
              },
            ),
            TextButton(
              child: const Text('Ya, Lanjutkan'),
              onPressed: () {
                Navigator.of(context).pop(true); // Kembalikan true
              },
            ),
          ],
        );
      },
    );

    // Jika user menekan "Batal" (shouldProcess adalah null atau false)
    if (shouldProcess != true) {
      return;
    }

    // Tampilkan loading
    setState(() {
      _isProcessingSelesai = true;
    });

    try {
      // Panggil service
      final String result = await _attendanceService.processSelesaiAbsensi();

      // Tampilkan dialog hasil sukses
      if (mounted) {
        await showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Proses Selesai'),
            content: Text(result),
            actions: [
              TextButton(
                child: const Text('OK'),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      // Tampilkan dialog hasil error
      if (mounted) {
        await showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Error'),
            content: Text(e.toString()),
            actions: [
              TextButton(
                child: const Text('OK'),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        );
      }
    } finally {
      // Hentikan loading
      if (mounted) {
        setState(() {
          _isProcessingSelesai = false;
        });
      }
    }
  }

  // Fungsi baru untuk menampilkan dialog QR Code
  void _showQrDialog() {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text("QR Code Absensi Sekolah"),
          content: SizedBox(
            width: 250, // Tentukan ukuran
            height: 250,
            child: QrImageView(
              // Widget dari package qr_flutter
              data:
                  AppConstants.schoolQrCodeContent, // Ambil data dari konstanta
              version: QrVersions.auto,
              size: 250.0,
            ),
          ),
          actions: [
            TextButton(
              child: const Text("Tutup"),
              onPressed: () => Navigator.of(context).pop(),
            ),
            const ElevatedButton(
              onPressed: null,
              child: Text(
                  "Klik Kanan untuk Simpan"), // Tombol ini hanya untuk instruksi
            )
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    // Dapatkan tanggal hari ini dalam format YYYY-MM-DD
    final String today = DateFormat('yyyy-MM-dd').format(DateTime.now());

    return ListView(
      padding: const EdgeInsets.all(16.0),
      children: [
        // 1. Kartu Aksi Cepat
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "Aksi Cepat",
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 12.0,
                  runSpacing: 12.0,
                  children: [
                    // Tombol Selesai Absensi
                    ElevatedButton.icon(
                      onPressed: _isProcessingSelesai
                          ? null
                          : _handleSelesaiAbsensi, // Nonaktifkan saat loading
                      icon: _isProcessingSelesai
                          ? Container(
                              // Tampilkan spinner kecil
                              width: 24,
                              height: 24,
                              padding: const EdgeInsets.all(2.0),
                              child: const CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 3,
                              ),
                            )
                          : const Icon(Icons.check_circle_outline),
                      label: Text(_isProcessingSelesai
                          ? 'Memproses...'
                          : 'Selesai Absensi'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red[700],
                      ),
                    ),
                    // Tombol Download QR
                    ElevatedButton.icon(
                      onPressed: _showQrDialog, // <-- HUBUNGKAN FUNGSI BARU
                      icon: const Icon(Icons.qr_code),
                      label: const Text("Tampilkan QR Absensi"),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.grey[700],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        // 2. Kartu Daftar Kehadiran Hari Ini
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "Daftar Kehadiran Hari Ini ($today)",
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 16),
                // Gunakan StreamBuilder untuk data real-time
                StreamBuilder<QuerySnapshot>(
                  // Stream ke koleksi absensi hari ini
                  stream: FirebaseFirestore.instance
                      .collection('absensi')
                      .doc(today)
                      .collection('data')
                      .orderBy('timestamp', descending: true) // Terbaru di atas
                      .snapshots(),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (snapshot.hasError) {
                      return Center(
                          child: Text("Error: ${snapshot.error.toString()}"));
                    }
                    if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                      return const Center(
                          child: Text("Belum ada data absensi hari ini."));
                    }

                    // Jika ada data, tampilkan sebagai DataTable
                    final docs = snapshot.data!.docs;
                    return SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: DataTable(
                        columns: const [
                          DataColumn(label: Text('NIS')),
                          DataColumn(label: Text('Nama')),
                          DataColumn(label: Text('Kelas')),
                          DataColumn(label: Text('Waktu')),
                          DataColumn(label: Text('Status')),
                        ],
                        rows: docs.map((doc) {
                          final data = doc.data() as Map<String, dynamic>;
                          return DataRow(
                            cells: [
                              DataCell(Text(data['nis'] ?? '-')),
                              DataCell(Text(data['nama'] ?? '-')),
                              DataCell(Text(
                                  (data['kelas'] ?? '-').replaceAll('_', ' '))),
                              DataCell(Text(data['waktu'] ?? '-')),
                              DataCell(
                                Text(
                                  data['status'] ?? '-',
                                  style: TextStyle(
                                    color: (data['status'] ?? '') ==
                                            'Hadir (Telat)'
                                        ? Colors.orange
                                        : (data['status'] ?? '') == 'Hadir'
                                            ? Colors.green
                                            : Colors
                                                .red, // Fallback untuk Alpha dll
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          );
                        }).toList(),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
