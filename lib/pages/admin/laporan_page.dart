import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:admin_portal_absensi/utils/dropdown_helper.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:admin_portal_absensi/services/excel_export_service.dart'; // <-- 1. IMPORT SERVICE BARU

class LaporanPage extends StatefulWidget {
  const LaporanPage({super.key});

  @override
  State<LaporanPage> createState() => _LaporanPageState();
}

class _LaporanPageState extends State<LaporanPage> {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // State untuk filter
  String _selectedPeriode = 'bulanan';
  String? _selectedTahun;
  String? _selectedBulan;
  String? _selectedKelas;

  // State untuk hasil
  bool _isLoading = false;
  bool _isDownloading = false; // <-- 2. TAMBAHKAN STATE UNTUK DOWNLOAD
  Map<String, Map<String, dynamic>>? _rekapData;
  String _kelasNama = "";
  String _periodeNama = "";

  @override
  void initState() {
    super.initState();
    // Set default filter
    _selectedTahun = DateTime.now().year.toString();
    _selectedBulan = DateFormat('MM').format(DateTime.now());
  }

  // --- LOGIKA UTAMA PENGAMBILAN LAPORAN ---

  Future<void> _generateLaporan() async {
    if (_selectedKelas == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text("Silakan pilih kelas terlebih dahulu."),
            backgroundColor: Colors.orange),
      );
      return;
    }

    setState(() {
      _isLoading = true;
      _rekapData = null; // Kosongkan hasil sebelumnya
    });

    try {
      final String tahun = _selectedTahun!;
      final String? bulan =
          _selectedPeriode == 'bulanan' ? _selectedBulan : null;
      final String kelas = _selectedKelas!;

      // 1. Ambil Hari Libur
      final holidays = await _getNationalHolidays(tahun);

      // 2. Ambil Daftar Siswa
      final siswaList = await _getSiswaList(kelas);
      if (siswaList.isEmpty) {
        throw Exception("Tidak ada data siswa ditemukan untuk kelas $kelas.");
      }

      // 3. Ambil Data Absensi
      final attendanceData = await _getAttendanceData(kelas, tahun, bulan);

      // 4. Hitung Hari Efektif
      final totalHariSekolah =
          _hitungHariSekolah(tahun, bulan, kelas, holidays);

      // Simpan nama filter untuk judul tabel
      // Ambil child (widget Text) lalu ambil datanya (string)
      final textWidgetKelas = (DropdownHelper.getKelasDropdownItems()
          .firstWhere((item) => item.value == kelas)
          .child as Text);
      _kelasNama = textWidgetKelas.data ?? kelas; // "XI AP 1"

      if (bulan != null) {
        final textWidgetBulan = (DropdownHelper.getBulanDropdownItems()
            .firstWhere((item) => item.value == bulan)
            .child as Text);
        _periodeNama = "${textWidgetBulan.data ?? bulan} $tahun";
      } else {
        _periodeNama = "Tahun $tahun";
      }

      // 5. Proses & Hitung Rekap
      Map<String, Map<String, dynamic>> rekapHasil = {};
      for (var nis in siswaList.keys) {
        final siswa = siswaList[nis]!;
        int hadir = 0;
        int telat = 0;
        int sakitIzin = 0;
        int alpha = 0;

        // Cek data absensi untuk siswa ini
        if (attendanceData.containsKey(nis)) {
          for (var status in attendanceData[nis]!) {
            if (status == 'Hadir') {
              hadir++;
            } else if (status == 'Hadir (Telat)') {
              hadir++; // Tetap dihitung hadir
              telat++;
            } else if (status == 'Sakit' || status == 'Izin') {
              sakitIzin++;
            } else if (status == 'Alpha') {
              alpha++;
            }
          }
        }

        // Hitung persentase
        String persentase = "N/A";
        if (totalHariSekolah > 0) {
          persentase = ((hadir / totalHariSekolah) * 100).toStringAsFixed(1);
        }

        rekapHasil[nis] = {
          'nama': siswa['nama'],
          'hadir': hadir,
          'telat': telat,
          'sakitIzin': sakitIzin,
          'alpha': alpha,
          'persentase': persentase,
        };
      }

      setState(() {
        _rekapData = rekapHasil;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text("Gagal membuat laporan: ${e.toString()}"),
            backgroundColor: Colors.red),
      );
    }
  }

  // --- HELPER 1: Ambil Hari Libur (dari rekap.js) ---
  Future<Set<String>> _getNationalHolidays(String year) async {
    // API dari rekap.js
    final url = Uri.parse('https://api-harilibur.vercel.app/api?year=$year');
    try {
      final response = await http.get(url);
      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        final Set<String> holidays = {};
        for (var item in data) {
          if (item is Map && item['is_national_holiday'] == true) {
            holidays
                .add(item['holiday_date'].split('T')[0]); // Format YYYY-MM-DD
          }
        }
        return holidays;
      }
    } catch (e) {
      debugPrint(
          "Gagal mengambil hari libur, proses lanjut tanpa data libur. Error: $e");
    }
    return {}; // Kembalikan set kosong jika gagal
  }

  // --- HELPER 2: Ambil Daftar Siswa (dari rekap.js) ---
  Future<Map<String, Map<String, dynamic>>> _getSiswaList(String kelas) async {
    final siswaSnapshot =
        await _db.collection('siswa').doc(kelas).collection('data').get();
    Map<String, Map<String, dynamic>> siswaMap = {};
    for (var doc in siswaSnapshot.docs) {
      siswaMap[doc.id] = doc.data(); // doc.id adalah NIS
    }
    return siswaMap;
  }

  // --- HELPER 3: Ambil Data Absensi (dari rekap.js) ---
  Future<Map<String, List<String>>> _getAttendanceData(
      String kelas, String tahun, String? bulan) async {
    DateTime startDate, endDate;
    if (bulan != null) {
      // Bulanan
      startDate = DateTime(int.parse(tahun), int.parse(bulan), 1);
      endDate = DateTime(int.parse(tahun), int.parse(bulan) + 1, 0, 23, 59,
          59); // Hari terakhir bulan itu
    } else {
      // Tahunan
      startDate = DateTime(int.parse(tahun), 1, 1);
      endDate = DateTime(int.parse(tahun), 12, 31, 23, 59, 59);
    }

    final query = _db
        .collectionGroup('data')
        .where('kelas', isEqualTo: kelas)
        .where('timestamp',
            isGreaterThanOrEqualTo: Timestamp.fromDate(startDate))
        .where('timestamp', isLessThanOrEqualTo: Timestamp.fromDate(endDate));

    final absensiSnapshot = await query.get();

    // Kelompokkan status berdasarkan NIS
    Map<String, List<String>> attendanceMap = {};
    for (var doc in absensiSnapshot.docs) {
      final data = doc.data();
      final String nis = data['nis'];
      final String status = data['status'];

      if (!attendanceMap.containsKey(nis)) {
        attendanceMap[nis] = [];
      }
      attendanceMap[nis]!.add(status);
    }
    return attendanceMap;
  }

  // --- HELPER 4: Hitung Hari Sekolah Efektif (dari rekap.js) ---
  int _hitungHariSekolah(
      String tahun, String? bulan, String kelas, Set<String> holidays) {
    // Aturan dari rekap.js: Kelas X masuk Sabtu, kelas lain tidak.
    final bool isKelasX = kelas.startsWith('X_');
    final List<int> workDays =
        isKelasX ? [1, 2, 3, 4, 5, 6] : [1, 2, 3, 4, 5]; // 1=Senin, 6=Sabtu

    int totalEffectiveDays = 0;
    final int yearNum = int.parse(tahun);

    if (bulan != null) {
      // Bulanan
      final int monthNum = int.parse(bulan);
      final int daysInMonth = DateTime(yearNum, monthNum + 1, 0).day;

      for (int d = 1; d <= daysInMonth; d++) {
        final currentDate = DateTime(yearNum, monthNum, d);
        final dayOfWeek = currentDate.weekday; // 1=Senin, 7=Minggu
        final formattedDate = DateFormat('yyyy-MM-dd').format(currentDate);

        if (workDays.contains(dayOfWeek) && !holidays.contains(formattedDate)) {
          totalEffectiveDays++;
        }
      }
    } else {
      // Tahunan
      for (int m = 1; m <= 12; m++) {
        final int daysInMonth = DateTime(yearNum, m + 1, 0).day;
        for (int d = 1; d <= daysInMonth; d++) {
          final currentDate = DateTime(yearNum, m, d);
          final dayOfWeek = currentDate.weekday;
          final formattedDate = DateFormat('yyyy-MM-dd').format(currentDate);

          if (workDays.contains(dayOfWeek) &&
              !holidays.contains(formattedDate)) {
            totalEffectiveDays++;
          }
        }
      }
    }
    return totalEffectiveDays;
  }

  // --- 3. FUNGSI BARU UNTUK DOWNLOAD ---
  Future<void> _downloadExcel() async {
    if (_rekapData == null || _rekapData!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text("Tidak ada data untuk di-download."),
            backgroundColor: Colors.orange),
      );
      return;
    }

    setState(() {
      _isDownloading = true;
    });

    try {
      await ExcelExportService.exportRekapToExcel(
          _rekapData!, _kelasNama, _periodeNama);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text("File Excel berhasil di-download!"),
              backgroundColor: Colors.green),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text("Gagal download Excel: ${e.toString()}"),
              backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isDownloading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16.0),
      children: [
        _buildFilterCard(),
        const SizedBox(height: 16),
        _buildResultCard(),
      ],
    );
  }

  // Widget untuk kartu filter
  Widget _buildFilterCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("Filter Laporan",
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 16),
            // Gunakan Wrap agar responsif
            Wrap(
              spacing: 16.0,
              runSpacing: 16.0,
              children: [
                // Filter Periode
                SizedBox(
                  width: 200,
                  child: DropdownButtonFormField<String>(
                    initialValue: _selectedPeriode,
                    items: const [
                      DropdownMenuItem(
                          value: 'bulanan', child: Text("Bulanan")),
                      DropdownMenuItem(
                          value: 'tahunan', child: Text("Tahunan")),
                    ],
                    onChanged: (value) {
                      setState(() {
                        _selectedPeriode = value!;
                      });
                    },
                    decoration: const InputDecoration(labelText: "Periode"),
                  ),
                ),
                // Filter Tahun
                SizedBox(
                  width: 200,
                  child: DropdownButtonFormField<String>(
                    initialValue: _selectedTahun,
                    items: DropdownHelper.getTahunDropdownItems(),
                    onChanged: (value) {
                      setState(() {
                        _selectedTahun = value;
                      });
                    },
                    decoration: const InputDecoration(labelText: "Tahun"),
                  ),
                ),
                // Filter Bulan (tampil/sembunyi)
                if (_selectedPeriode == 'bulanan')
                  SizedBox(
                    width: 200,
                    child: DropdownButtonFormField<String>(
                      initialValue: _selectedBulan,
                      items: DropdownHelper.getBulanDropdownItems(),
                      onChanged: (value) {
                        setState(() {
                          _selectedBulan = value;
                        });
                      },
                      decoration: const InputDecoration(labelText: "Bulan"),
                    ),
                  ),
                // Filter Kelas
                SizedBox(
                  width: 200,
                  child: DropdownButtonFormField<String>(
                    initialValue: _selectedKelas,
                    hint: const Text("Pilih Kelas"),
                    items: DropdownHelper.getKelasDropdownItems(),
                    onChanged: (value) {
                      setState(() {
                        _selectedKelas = value;
                      });
                    },
                    decoration: const InputDecoration(labelText: "Kelas"),
                  ),
                ),
                // Tombol Tampilkan
                ElevatedButton(
                  onPressed: _isLoading ? null : _generateLaporan,
                  child: const Text('Tampilkan Laporan'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // Widget untuk kartu hasil
  Widget _buildResultCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_isLoading)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(32.0),
                  child: SpinKitFadingCircle(
                    color: Color(0xFF800000),
                    size: 50.0,
                  ),
                ),
              )
            else if (_rekapData == null)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(32.0),
                  child: Text(
                      "Silakan pilih filter dan klik 'Tampilkan Laporan'."),
                ),
              )
            else
              // Tampilkan hasil
              _buildResultTable(),
          ],
        ),
      ),
    );
  }

  // Widget untuk tabel hasil
  Widget _buildResultTable() {
    if (_rekapData!.isEmpty) {
      return const Center(
          child: Text("Tidak ada data siswa untuk ditampilkan."));
    }

    // Urutkan NIS
    final sortedNis = _rekapData!.keys.toList()..sort();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          "Hasil Rekapitulasi - $_kelasNama", // <-- PERBAIKAN: Hapus .replaceAll
          style: Theme.of(context).textTheme.titleLarge,
        ),
        Text(
          _periodeNama, // <-- PERBAIKAN: Hapus .replaceAll
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 16),
        // --- 4. PERBARUI TOMBOL DOWNLOAD ---
        ElevatedButton.icon(
          onPressed: _isDownloading ? null : _downloadExcel,
          icon: _isDownloading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: Colors.white))
              : const Icon(Icons.download_for_offline),
          label: Text(_isDownloading ? "Memproses..." : "Download Excel"),
          style: ElevatedButton.styleFrom(backgroundColor: Colors.grey[700]),
        ),
        const SizedBox(height: 16),
        // Tabel data
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            columns: const [
              DataColumn(label: Text('NIS')),
              DataColumn(label: Text('Nama')),
              DataColumn(label: Text('Hadir')),
              DataColumn(label: Text('Telat')),
              DataColumn(label: Text('Sakit/Izin')),
              DataColumn(label: Text('Alpha')),
              DataColumn(label: Text('Kehadiran (%)')),
            ],
            rows: sortedNis.map((nis) {
              final data = _rekapData![nis]!;
              return DataRow(cells: [
                DataCell(Text(nis)),
                DataCell(Text(data['nama'])),
                DataCell(Text(data['hadir'].toString())),
                DataCell(Text(data['telat'].toString())),
                DataCell(Text(data['sakitIzin'].toString())),
                DataCell(Text(data['alpha'].toString())),
                DataCell(Text(
                  "${data['persentase']}%",
                  style: const TextStyle(fontWeight: FontWeight.bold),
                )),
              ]);
            }).toList(),
          ),
        ),
      ],
    );
  }
}
