// Ini adalah file attendance_service.dart Anda yang sudah benar
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:admin_portal_absensi/constants/app_constants.dart';

class AttendanceService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // Mendapatkan daftar kelas yang aktif dari Firestore (mirip di main.js)
  Future<List<String>> _getActiveKelasList() async {
    try {
      final settingsRef = _db.collection('settings').doc('kelas_status');
      final doc = await settingsRef.get();
      if (doc.exists) {
        final settings = doc.data();
        // Filter master list berdasarkan status
        return AppConstants.masterKelasList
            .where((kelas) => settings?[kelas] != false)
            .toList();
      } else {
        // Jika dokumen setting tidak ada, anggap semua kelas aktif
        return AppConstants.masterKelasList;
      }
    } catch (e) {
      debugPrint("Gagal memuat pengaturan kelas: $e");
      return AppConstants.masterKelasList;
    }
  }

  // Fungsi inti untuk 'Selesai Absensi'
  // Mengembalikan String berisi ringkasan hasil
  Future<String> processSelesaiAbsensi() async {
    final String today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    int pendingCount = 0;
    int skippedCount = 0;

    try {
      // 1. Ambil daftar kelas yang aktif
      List<String> activeKelasList = await _getActiveKelasList();
      if (activeKelasList.isEmpty) {
        throw Exception("Tidak ada daftar kelas aktif yang ditemukan.");
      }

      // 2. Ambil NIS semua siswa yang SUDAH absen hari ini
      final attendedSnapshot =
          await _db.collection('absensi').doc(today).collection('data').get();
      // Gunakan Set untuk pencarian cepat (O(1))
      final Set<String> attendedNis =
          Set.from(attendedSnapshot.docs.map((doc) => doc.id));

      // 3. Ambil NIS siswa yang SUDAH ADA di pending hari ini
      final pendingSnapshot = await _db
          .collection('pending_confirmations')
          .where('tanggal', isEqualTo: today)
          .get();
      final Set<String> alreadyPendingNis = Set.from(
        pendingSnapshot.docs.map((doc) {
          final data = doc.data();
          return data['nis'];
        }),
      );

      final WriteBatch batch = _db.batch();

      // 4. Loop melalui setiap kelas aktif untuk mencari siswa
      for (String kelas in activeKelasList) {
        final allSiswaSnapshot =
            await _db.collection('siswa').doc(kelas).collection('data').get();

        for (var doc in allSiswaSnapshot.docs) {
          final siswa = doc.data();
          final String nis = siswa['nis'] ?? '';

          // Cek apakah siswa (NIS) valid
          if (nis.isEmpty || siswa['nama'] == null) {
            debugPrint(
                "Data siswa tidak lengkap dilewati: ${doc.id} di $kelas");
            continue;
          }

          // Cek apakah siswa BELUM absen DAN BELUM ada di pending
          if (!attendedNis.contains(nis) && !alreadyPendingNis.contains(nis)) {
            final pendingRecord = {
              'nis': nis,
              'nama': siswa['nama'],
              'kelas': siswa['kelas'],
              'tanggal': today,
              'status': 'pending',
            };

            final docRef =
                _db.collection('pending_confirmations').doc('${today}_$nis');
            batch.set(docRef, pendingRecord);
            pendingCount++;
          } else {
            skippedCount++;
          }
        }
      }

      // 5. Commit batch jika ada siswa yang perlu ditambahkan
      if (pendingCount > 0) {
        await batch.commit();
        return "Proses selesai! $pendingCount siswa dikirim ke konfirmasi. $skippedCount siswa dilewati (sudah absen/pending).";
      } else {
        return "Proses selesai. Tidak ada siswa baru yang perlu dikonfirmasi. ($skippedCount siswa dilewati).";
      }
    } catch (e) {
      debugPrint("Error saat proses selesai absensi: $e");
      return Future.error("Gagal memproses: ${e.toString()}");
    }
  }
}
