// FILE BARU: Menggantikan logika Cloud Function
// Ini adalah solusi sisi klien (client-side) yang aman

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:admin_portal_absensi/firebase_options.dart';
// HAPUS: import 'package:flutter/foundation.dart'; (karena _onLog menggantikan debugPrint)

class BuatAkunService {
  final FirebaseFirestore _db = FirebaseFirestore.instance; // Database utama

  // Helper untuk mengirim log kembali ke UI
  final Function(String) _onLog;

  BuatAkunService({required Function(String) onLog}) : _onLog = onLog;

  Future<Map<String, int>> processMassUserCreation(
      String defaultPassword) async {
    _onLog("Memulai proses pembuatan akun (Sisi Klien)...");
    int successCount = 0;
    int failCount = 0;
    int skippedCount = 0;

    FirebaseApp? tempApp; // Instance Firebase sementara

    try {
      // 1. Buat instance Firebase App SEMENTARA
      // Kita butuh nama unik setiap kali agar tidak bentrok
      String tempAppName =
          'tempAccountCreator_${DateTime.now().millisecondsSinceEpoch}';
      _onLog("Membuat instance Firebase sementara: $tempAppName");
      tempApp = await Firebase.initializeApp(
        name: tempAppName,
        options: DefaultFirebaseOptions.currentPlatform,
      );

      // 2. Buat instance Auth KHUSUS untuk app sementara
      FirebaseAuth tempAuth = FirebaseAuth.instanceFor(app: tempApp);

      // 3. Ambil semua NIS dari 'users' yang sudah ada (dari DB utama)
      _onLog("Mengambil data 'users' yang ada...");
      final usersSnapshot = await _db.collection("users").get();
      final Set<String> existingNis = {};
      for (var doc in usersSnapshot.docs) {
        final data = doc.data();
        if (data.containsKey('nis') && data['nis'] != null) {
          existingNis.add(data['nis']);
        }
      }
      // PERBAIKAN: Menggunakan .length bukan .size
      _onLog("Ditemukan ${existingNis.length} akun pengguna yang ada.");

      // 4. Ambil semua data siswa dari koleksi 'siswa' (dari DB utama)
      _onLog("Mengambil data dari collection group 'data' (siswa)...");
      final siswaSnapshot = await _db.collectionGroup("data").get();
      // PERBAIKAN: Menggunakan .length bukan .size
      _onLog(
          "Ditemukan ${siswaSnapshot.docs.length} data siswa untuk diproses.");

      // 5. Proses setiap siswa
      for (final doc in siswaSnapshot.docs) {
        final siswa = doc.data();
        final nis = siswa['nis'];
        // PERBAIKAN: Hapus kurung kurawal yang tidak perlu
        final email = "$nis@smkwu.sch.id";

        if (nis == null || siswa['nama'] == null || siswa['kelas'] == null) {
          _onLog(
              "  > Peringatan: Data siswa tidak lengkap, dilewati: ${doc.id}");
          continue;
        }

        // Cek jika sudah ada
        // PERBAIKAN: Menggunakan .contains() bukan .has()
        if (existingNis.contains(nis)) {
          skippedCount++;
          continue;
        }

        try {
          // 6. Buat akun di Firebase Auth (menggunakan app SEMENTARA)
          _onLog("  > Mencoba membuat akun: $email");
          UserCredential userCredential =
              await tempAuth.createUserWithEmailAndPassword(
            email: email,
            password: defaultPassword,
          );

          final User? newUser = userCredential.user;
          if (newUser != null) {
            await newUser.updateDisplayName(siswa['nama']);

            // 7. Buat dokumen di 'users' (menggunakan DB utama)
            await _db.collection("users").doc(newUser.uid).set({
              'name': siswa['nama'],
              'nis': siswa['nis'],
              'kelas': siswa['kelas'],
              'role': 'siswa',
            });

            // 8. PENTING: Logout pengguna baru dari app SEMENTARA
            await tempAuth.signOut();

            successCount++;
            _onLog(
                "  > SUKSES: Akun untuk $email (UID: ${newUser.uid}) dibuat.");
          } else {
            failCount++;
            _onLog("  > GAGAL: $email - createUser mengembalikan user null.");
          }
        } catch (error) {
          failCount++;
          if (error is FirebaseAuthException &&
              error.code == 'email-already-in-use') {
            _onLog(
                "  > GAGAL: $email - Email sudah terdaftar di Auth (akun yatim?).");
            // Tambahkan NIS ini ke existingNis agar tidak dicoba lagi
            existingNis.add(nis);
          } else {
            _onLog("  > GAGAL: $email - Error: ${error.toString()}");
          }
        }
      } // Akhir loop siswa

      _onLog("Proses selesai. Membersihkan instance sementara...");

      // 9. Hapus app sementara
      await tempApp.delete();
      _onLog("Instance sementara dihapus.");
    } catch (e) {
      _onLog("ERROR KRITIS: ${e.toString()}");
      if (tempApp != null) {
        await tempApp.delete(); // Pastikan app dihapus jika terjadi error
        _onLog("Instance sementara dihapus setelah error.");
      }
      // Lemparkan error agar UI bisa menangkapnya
      throw Exception("Gagal menjalankan proses: ${e.toString()}");
    }

    // 10. Kembalikan hasil
    return {
      'successCount': successCount,
      'failCount': failCount,
      'skippedCount': skippedCount,
    };
  }
}
