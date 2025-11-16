import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class KonfirmasiPage extends StatefulWidget {
  const KonfirmasiPage({super.key});

  @override
  State<KonfirmasiPage> createState() => _KonfirmasiPageState();
}

class _KonfirmasiPageState extends State<KonfirmasiPage> {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final String _today = DateFormat('yyyy-MM-dd').format(DateTime.now());

  Future<void> _handleConfirmation(
    String docId,
    String newStatus,
    Map<String, dynamic> pendingData,
  ) async {
    // Tampilkan loading dialog
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(child: CircularProgressIndicator()),
    );

    try {
      final String nis = pendingData['nis'];
      final String tanggal = pendingData['tanggal'];

      // 1. Tentukan data absensi final
      String finalStatus = newStatus;
      String waktu = '-';
      final now = DateTime.now();

      if (newStatus == 'Hadir') {
        final lateThreshold = DateTime(now.year, now.month, now.day, 6, 30);
        finalStatus = now.isAfter(lateThreshold) ? 'Hadir (Telat)' : 'Hadir';
        waktu = DateFormat('HH:mm').format(now);
      }

      final attendanceRecord = {
        'nis': nis,
        'nama': pendingData['nama'],
        'kelas': pendingData['kelas'],
        'status': finalStatus,
        'waktu': waktu,
        'timestamp': FieldValue.serverTimestamp(), // Selalu gunakan server time
        'metode': 'konfirmasi_admin',
      };

      // 2. Siapkan batch write
      final WriteBatch batch = _db.batch();

      // 3. Set data di koleksi 'absensi'
      final attendanceRef =
          _db.collection('absensi').doc(tanggal).collection('data').doc(nis);
      batch.set(attendanceRef, attendanceRecord);

      // 4. Hapus data dari koleksi 'pending_confirmations'
      final pendingRef = _db.collection('pending_confirmations').doc(docId);
      batch.delete(pendingRef);

      // 5. Commit batch
      await batch.commit();

      if (mounted) {
        Navigator.of(context).pop(); // Tutup loading dialog
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
                'Siswa ${pendingData['nama']} berhasil dikonfirmasi sebagai $finalStatus.'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        Navigator.of(context).pop(); // Tutup loading dialog
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal menyimpan konfirmasi: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16.0),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "Siswa Menunggu Konfirmasi Hari Ini ($_today)",
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                Text(
                  "Siswa yang belum absen hari ini. Harap konfirmasi status mereka.",
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 16),
                // Data real-time dari 'pending_confirmations'
                StreamBuilder<QuerySnapshot>(
                  stream: _db
                      .collection('pending_confirmations')
                      .where('tanggal', isEqualTo: _today)
                      // .orderBy('kelas') // <-- Dikomen untuk menghindari error indeks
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
                          child: Padding(
                        padding: EdgeInsets.all(16.0),
                        child: Text(
                            "Tidak ada siswa yang perlu dikonfirmasi hari ini."),
                      ));
                    }

                    // Tampilkan sebagai daftar
                    return ListView.builder(
                      shrinkWrap: true, // Agar bisa di dalam ListView
                      physics:
                          const NeverScrollableScrollPhysics(), // Nonaktifkan scroll internal
                      itemCount: snapshot.data!.docs.length,
                      itemBuilder: (context, index) {
                        final doc = snapshot.data!.docs[index];
                        final data = doc.data() as Map<String, dynamic>;
                        return _buildPendingStudentTile(doc.id, data);
                      },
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

  // Widget untuk satu baris siswa
  Widget _buildPendingStudentTile(String docId, Map<String, dynamic> data) {
    // Gunakan StatefulBuilder agar dropdown punya state sendiri
    String currentStatus = 'Alpha'; // Default

    return StatefulBuilder(
      builder: (context, setTileState) {
        return Card(
          elevation: 2,
          margin: const EdgeInsets.symmetric(vertical: 8.0),
          child: Padding(
            padding: const EdgeInsets.all(12.0),
            // Gunakan Wrap untuk responsivitas di layar sempit
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              runSpacing: 12.0, // Jarak jika wrap
              spacing: 12.0,
              children: [
                // Info Siswa
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      data['nama'] ?? 'Nama?',
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    Text(
                        '${data['nis'] ?? 'NIS?'} - ${(data['kelas'] ?? 'Kelas?').replaceAll('_', ' ')}'),
                  ],
                ),
                // Aksi (Dropdown & Tombol)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Dropdown Status
                    DropdownButton<String>(
                      value: currentStatus,
                      items: ['Alpha', 'Sakit', 'Izin', 'Hadir']
                          .map((status) => DropdownMenuItem(
                                value: status,
                                child: Text(status),
                              ))
                          .toList(),
                      onChanged: (value) {
                        if (value != null) {
                          setTileState(() {
                            currentStatus = value;
                          });
                        }
                      },
                    ),
                    const SizedBox(width: 12),
                    // Tombol Simpan
                    ElevatedButton(
                      onPressed: () {
                        _handleConfirmation(docId, currentStatus, data);
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Theme.of(context).primaryColor,
                        foregroundColor: Colors.white,
                      ),
                      child: const Text('Simpan'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
