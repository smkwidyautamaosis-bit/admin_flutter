import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';

// Halaman baru untuk profil detail siswa
class ProfilSiswaPage extends StatefulWidget {
  final String nis;
  const ProfilSiswaPage({super.key, required this.nis});

  @override
  State<ProfilSiswaPage> createState() => _ProfilSiswaPageState();
}

class _ProfilSiswaPageState extends State<ProfilSiswaPage> {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // Future untuk data siswa dan absensi
  late Future<Map<String, dynamic>> _dataFuture;

  // State untuk kalender
  DateTime _currentDisplayDate = DateTime.now();

  @override
  void initState() {
    super.initState();
    // Panggil satu fungsi untuk mengambil semua data
    _dataFuture = _fetchAllData();
  }

  // Fungsi untuk mengambil data siswa dan data absensi sekaligus
  Future<Map<String, dynamic>> _fetchAllData() async {
    try {
      // 1. Ambil data siswa dari 'users' (untuk info & reset device)
      final userSnapshot = await _db
          .collection('users')
          .where('nis', isEqualTo: widget.nis) // <-- PERBAIKAN DI SINI
          .limit(1)
          .get();

      Map<String, dynamic>? userData;
      String? userUid;
      if (userSnapshot.docs.isNotEmpty) {
        userData = userSnapshot.docs.first.data();
        userUid = userSnapshot.docs.first.id;
      }

      // 2. Ambil semua data absensi siswa ini dari collectionGroup
      final attendanceSnapshot = await _db
          .collectionGroup('data')
          .where('nis', isEqualTo: widget.nis) // <-- PERBAIKAN DI SINI
          .get();

      // Proses data absensi ke dalam Map
      // Kunci: 'YYYY-MM-DD', Nilai: 'Status Absensi'
      Map<String, String> attendanceData = {};
      for (var doc in attendanceSnapshot.docs) {
        final data = doc.data();
        final timestamp = (data['timestamp'] as Timestamp?)?.toDate();
        if (timestamp != null && data['status'] != null) {
          final dateKey = DateFormat('yyyy-MM-dd').format(timestamp);
          attendanceData[dateKey] = data['status'];
        }
      }

      return {
        'userData': userData,
        'userUid': userUid,
        'attendanceData': attendanceData,
      };
    } catch (e) {
      // Jika gagal, lemparkan error untuk ditangani oleh FutureBuilder
      throw Exception("Gagal memuat data profil: ${e.toString()}");
    }
  }

  // Fungsi untuk reset device (migrasi dari profil.js)
  Future<void> _handleResetDevice(String uid) async {
    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Konfirmasi Reset"),
        content: const Text(
            "Anda yakin ingin mereset perangkat terdaftar siswa ini? Siswa harus mendaftarkan perangkatnya lagi saat login berikutnya."),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text("Batal")),
          TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text("Ya, Reset")),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      final userRef = _db.collection('users').doc(uid);
      await userRef.update({
        'registeredDeviceId': FieldValue.delete(),
      });

      // Refresh data
      setState(() {
        _dataFuture = _fetchAllData();
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text("Perangkat berhasil direset."),
              backgroundColor: Colors.green),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text("Gagal mereset perangkat: ${e.toString()}"),
              backgroundColor: Colors.red),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: _dataFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: SpinKitFadingCircle(
              color: Color(0xFF800000),
              size: 50.0,
            ),
          );
        }
        if (snapshot.hasError) {
          return Center(child: Text(snapshot.error.toString()));
        }
        if (!snapshot.hasData || snapshot.data!['userData'] == null) {
          return const Center(child: Text("Data pengguna tidak ditemukan."));
        }

        // Jika data sukses dimuat
        final data = snapshot.data!;
        final userData = data['userData'] as Map<String, dynamic>;
        final userUid = data['userUid'] as String?;
        final attendanceData = data['attendanceData'] as Map<String, String>;

        // Hitung statistik untuk bulan ini
        final stats = _calculateMonthlyStats(attendanceData);

        return ListView(
          padding: const EdgeInsets.all(16.0),
          children: [
            // 1. Kartu Info Siswa
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      userData['name'] ?? 'Nama Siswa',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    Text(
                      "${(userData['kelas'] ?? 'Kelas').replaceAll('_', ' ')} - ${userData['nis'] ?? 'NIS'}",
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // 2. Kartu Admin (Reset Device)
            if (userUid != null) // Hanya tampilkan jika UID ditemukan
              Card(
                color: Colors.amber[50],
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text("Panel Admin",
                          style: Theme.of(context).textTheme.titleLarge),
                      const SizedBox(height: 8),
                      Text("ID Perangkat Terdaftar:",
                          style: Theme.of(context)
                              .textTheme
                              .bodyMedium
                              ?.copyWith(fontWeight: FontWeight.bold)),
                      SelectableText(userData['registeredDeviceId'] ??
                          'Belum ada perangkat terdaftar.'),
                      const SizedBox(height: 16),
                      ElevatedButton.icon(
                        onPressed: () => _handleResetDevice(userUid),
                        icon: const Icon(Icons.smartphone_rounded),
                        label: const Text("Reset Perangkat Terdaftar"),
                        style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.red[700]),
                      )
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 16),

            // 3. Kartu Statistik (migrasi dari profil.js)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  children: [
                    Text("Statistik Bulan Ini",
                        style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _buildStatItem(
                            "Hadir", stats['hadir'].toString(), Colors.green),
                        _buildStatItem(
                            "Telat", stats['telat'].toString(), Colors.orange),
                        _buildStatItem("Sakit/Izin",
                            stats['sakitIzin'].toString(), Colors.blue),
                        _buildStatItem(
                            "Alpha", stats['alpha'].toString(), Colors.red),
                      ],
                    )
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // 4. Kartu Kalender (migrasi dari profil.js)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  children: [
                    _buildCalendarHeader(attendanceData),
                    const SizedBox(height: 16),
                    _buildCalendarGrid(attendanceData),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  // --- WIDGET HELPER UNTUK STATISTIK ---
  Widget _buildStatItem(String title, String count, Color color) {
    return Column(
      children: [
        Text(count,
            style: TextStyle(
                fontSize: 28, fontWeight: FontWeight.bold, color: color)),
        Text(title, style: const TextStyle(fontSize: 16)),
      ],
    );
  }

  // --- LOGIKA & WIDGET HELPER UNTUK KALENDER ---

  // Hitung statistik untuk bulan yang sedang ditampilkan
  Map<String, int> _calculateMonthlyStats(Map<String, String> attendanceData) {
    int hadir = 0, telat = 0, izin = 0, alpha = 0;

    attendanceData.forEach((dateKey, status) {
      final date = DateTime.parse(dateKey);
      // Cek apakah di bulan dan tahun yang sama dengan _currentDisplayDate
      if (date.year == _currentDisplayDate.year &&
          date.month == _currentDisplayDate.month) {
        if (status == 'Hadir') {
          hadir++;
        } else if (status == 'Hadir (Telat)') {
          hadir++; // Tetap dihitung hadir
          telat++;
        } else if (status == 'Sakit' || status == 'Izin') {
          izin++;
        } else if (status == 'Alpha') {
          alpha++;
        }
      }
    });
    return {'hadir': hadir, 'telat': telat, 'sakitIzin': izin, 'alpha': alpha};
  }

  // Header Kalender (Tombol & Nama Bulan)
  Widget _buildCalendarHeader(Map<String, String> attendanceData) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        IconButton(
          icon: const Icon(Icons.chevron_left),
          onPressed: () {
            setState(() {
              _currentDisplayDate = DateTime(
                  _currentDisplayDate.year, _currentDisplayDate.month - 1);
              // Perbarui future data agar statistik ter-update
              _dataFuture = _fetchAllData();
            });
          },
        ),
        Text(
          DateFormat('MMMM yyyy', 'id_ID').format(_currentDisplayDate),
          style: Theme.of(context).textTheme.titleLarge,
        ),
        IconButton(
          icon: const Icon(Icons.chevron_right),
          onPressed: () {
            setState(() {
              _currentDisplayDate = DateTime(
                  _currentDisplayDate.year, _currentDisplayDate.month + 1);
              _dataFuture = _fetchAllData();
            });
          },
        ),
      ],
    );
  }

  // Grid Kalender
  Widget _buildCalendarGrid(Map<String, String> attendanceData) {
    final List<String> daysOfWeek = [
      'Sen',
      'Sel',
      'Rab',
      'Kam',
      'Jum',
      'Sab',
      'Min'
    ];
    final year = _currentDisplayDate.year;
    final month = _currentDisplayDate.month;

    final firstDayOfMonth = DateTime(year, month, 1);
    // .weekday mengembalikan 1=Senin, 7=Minggu.
    // Kita kurangi 1 agar 0=Senin, 6=Minggu, sesuai index list daysOfWeek
    int firstWeekday = firstDayOfMonth.weekday - 1;

    final daysInMonth = DateTime(year, month + 1, 0).day;

    List<Widget> calendarDays = [];

    // Tambahkan header hari
    calendarDays.addAll(daysOfWeek.map((day) => Center(
        child:
            Text(day, style: const TextStyle(fontWeight: FontWeight.bold)))));

    // Tambahkan sel kosong untuk hari sebelum tanggal 1
    for (int i = 0; i < firstWeekday; i++) {
      calendarDays.add(Container());
    }

    // Tambahkan sel hari
    for (int i = 1; i <= daysInMonth; i++) {
      final dateKey = DateFormat('yyyy-MM-dd').format(DateTime(year, month, i));
      final status = attendanceData[dateKey];

      calendarDays.add(
        Container(
          decoration: BoxDecoration(
            color: Colors.grey[100],
            shape: BoxShape.circle,
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Text(i.toString()),
              if (status != null) // Jika ada status, tambahkan titik
                Positioned(
                  bottom: 6,
                  child: Container(
                    height: 8,
                    width: 8,
                    decoration: BoxDecoration(
                      color: _getStatusColor(status),
                      shape: BoxShape.circle,
                    ),
                  ),
                )
            ],
          ),
        ),
      );
    }

    return GridView.count(
      crossAxisCount: 7,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 8.0,
      crossAxisSpacing: 8.0,
      children: calendarDays,
    );
  }

  // Helper warna untuk titik status
  Color _getStatusColor(String status) {
    switch (status) {
      case 'Hadir':
        return Colors.green;
      case 'Hadir (Telat)':
        return Colors.orange;
      case 'Sakit':
      case 'Izin':
        return Colors.blue;
      case 'Alpha':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }
}
