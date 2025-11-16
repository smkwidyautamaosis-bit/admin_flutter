import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:excel/excel.dart';
// PERBAIKAN: Menggunakan 'package:' bukan 'package.'
import 'package:admin_portal_absensi/constants/app_constants.dart';
import 'package:file_picker/file_picker.dart';
// untuk kIsWeb

class TahunAjaranService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // Helper untuk mengirim log kembali ke UI
  final Function(String) _onLog;

  TahunAjaranService({required Function(String) onLog}) : _onLog = onLog;

  // --- LANGKAH 1: PROSES KELULUSAN (dari tahun-ajaran.js) ---
  Future<void> processGraduation() async {
    _onLog("Memulai proses kelulusan...");
    final WriteBatch batch = _db.batch();
    int totalSiswaLulus = 0;
    int totalAbsenDiarsip = 0;

    // 1. Ambil daftar kelas XII
    final graduatingClasses = AppConstants.masterKelasList
        .where((k) => k.startsWith('XII_'))
        .toList();
    _onLog("Kelas yang akan diluluskan: ${graduatingClasses.join(', ')}");

    for (final kelas in graduatingClasses) {
      _onLog("Memproses kelas $kelas...");
      final siswaSnapshot =
          await _db.collection('siswa').doc(kelas).collection('data').get();

      if (siswaSnapshot.docs.isEmpty) {
        _onLog("Tidak ada siswa di kelas $kelas. Dilewati.");
        continue;
      }

      for (final siswaDoc in siswaSnapshot.docs) {
        final siswa = siswaDoc.data();
        final String nis = siswa['nis'];
        _onLog("  > Mengarsipkan ${siswa['nama']} ($nis)...");

        // 2. Ambil SEMUA data absensi siswa ini (memerlukan indeks!)
        try {
          // PERBAIKAN: Menggunakan 'isEqualTo:'
          final attendanceSnapshot = await _db
              .collectionGroup('data')
              .where('nis', isEqualTo: nis)
              .get();

          if (attendanceSnapshot.docs.isNotEmpty) {
            for (final attDoc in attendanceSnapshot.docs) {
              // 3. Salin ke koleksi 'arsip_absensi'
              final arsipRef = _db
                  .collection('arsip_absensi')
                  .doc(nis)
                  .collection('riwayat')
                  .doc(attDoc.id);
              batch.set(arsipRef, attDoc.data());
              totalAbsenDiarsip++;
            }
          }
        } catch (e) {
          _onLog("ERROR: Gagal mengambil arsip absensi untuk $nis.");
          _onLog(
              "Pastikan Anda sudah membuat INDEKS Firestore untuk collectionGroup 'data' pada field 'nis'.");
          _onLog("Lihat file: PERBAIKAN_FIREBASE_INDEX_BARU.md");
          throw Exception("Query gagal, perlu indeks Firestore. Lihat log.");
        }

        // 4. Hapus siswa dari koleksi 'siswa'
        batch.delete(siswaDoc.reference);
        totalSiswaLulus++;
      }
    }

    if (totalSiswaLulus == 0) {
      _onLog("Tidak ada siswa kelas XII yang ditemukan untuk diproses.");
      return;
    }

    _onLog("Menyimpan perubahan (Commit)...");
    await batch.commit();
    _onLog(
        "PROSES KELULUSAN SELESAI: $totalSiswaLulus siswa diluluskan, $totalAbsenDiarsip data absensi diarsipkan.");
  }

  // --- LANGKAH 2: PROSES KENAIKAN KELAS (dari tahun-ajaran.js) ---
  Future<void> processPromotion() async {
    _onLog("Memulai proses kenaikan kelas...");

    // PENTING: Definisikan pemetaan kenaikan kelas di sini
    const Map<String, String> promotionMap = {
      // Kelas XI -> XII
      'XI_AP_1': 'XII_AP_1',
      'XI_AP_2': 'XII_AP_2',
      'XI_KULINER': 'XII_KULINER_1', // Asumsi
      'XI_BANK': 'XII_BANK',
      'XI_ULP': 'XII_ULP',
      // Kelas X -> XI
      'X_AP': 'XI_AP_1', // Asumsi
      'X_KULINER': 'XI_KULINER',
      'X_BANK': 'XI_BANK',
      'X_ULP': 'XI_ULP',
    };

    // Tentukan urutan proses (dari tingkat tertinggi dulu agar tidak bentrok)
    final List<String> sourceClasses = promotionMap.keys.toList();
    sourceClasses.sort((a, b) {
      if (a.startsWith('XI_') && b.startsWith('X_')) return -1;
      if (a.startsWith('X_') && b.startsWith('XI_')) return 1;
      return a.compareTo(b);
    });

    _onLog("Urutan proses: ${sourceClasses.join(', ')}");

    int totalSiswaNaik = 0;
    final WriteBatch batch = _db.batch();

    for (final sourceClass in sourceClasses) {
      final targetClass = promotionMap[sourceClass]!;
      _onLog("Memindahkan $sourceClass -> $targetClass...");

      final siswaSnapshot = await _db
          .collection('siswa')
          .doc(sourceClass)
          .collection('data')
          .get();

      if (siswaSnapshot.docs.isEmpty) {
        _onLog("  > Kelas $sourceClass kosong. Dilewati.");
        continue;
      }

      for (final siswaDoc in siswaSnapshot.docs) {
        final siswaData = siswaDoc.data();
        final String nis = siswaData['nis'];

        // 1. Buat data baru dengan kelas yang sudah diupdate
        final Map<String, dynamic> updatedSiswa = {
          ...siswaData,
          'kelas': targetClass,
        };

        // 2. Set (tulis) data baru di lokasi target
        final targetRef = _db
            .collection('siswa')
            .doc(targetClass)
            .collection('data')
            .doc(nis);
        batch.set(targetRef, updatedSiswa);

        // 3. Hapus data dari lokasi lama
        batch.delete(siswaDoc.reference);
        totalSiswaNaik++;
      }
    }

    if (totalSiswaNaik == 0) {
      _onLog("Tidak ada siswa yang ditemukan untuk dinaikkan kelas.");
      return;
    }

    _onLog("Menyimpan $totalSiswaNaik data siswa yang naik kelas...");
    await batch.commit();
    _onLog(
        "PROSES KENAIKAN KELAS SELESAI: $totalSiswaNaik siswa berhasil dipindahkan.");
  }

  // --- LANGKAH 3: PROSES IMPOR SISWA BARU (dari tahun-ajaran.js) ---
  Future<void> processNewStudentImport(PlatformFile file) async {
    _onLog("Memulai impor siswa baru dari file: ${file.name}...");

    if (file.bytes == null) {
      throw Exception("File tidak mengandung data (bytes is null).");
    }
    if (file.extension != 'xlsx') {
      throw Exception("Format file salah. Harap gunakan file .xlsx (Excel).");
    }

    _onLog("Membaca file Excel...");
    var excel = Excel.decodeBytes(file.bytes!);
    var sheet = excel.tables[excel.tables.keys.first]; // Ambil sheet pertama

    if (sheet == null) {
      throw Exception("File Excel tidak memiliki sheet yang valid.");
    }

    // Validasi Header (baris pertama)
    final header = sheet.rows.first;
    final nisIndex = header
        .indexWhere((cell) => cell?.value.toString().toLowerCase() == 'nis');
    final namaIndex = header
        .indexWhere((cell) => cell?.value.toString().toLowerCase() == 'nama');
    final kelasIndex = header
        .indexWhere((cell) => cell?.value.toString().toLowerCase() == 'kelas');

    if (nisIndex == -1 || namaIndex == -1 || kelasIndex == -1) {
      throw Exception(
          "Header file Excel tidak valid. Pastikan memiliki kolom 'nis', 'nama', dan 'kelas'.");
    }
    _onLog("Header file valid.");

    final WriteBatch batch = _db.batch();
    int totalSiswaBaru = 0;

    // Loop data (mulai dari baris kedua, index 1)
    for (int i = 1; i < sheet.rows.length; i++) {
      final row = sheet.rows[i];

      final String nis = row[nisIndex]?.value.toString() ?? '';
      final String nama = row[namaIndex]?.value.toString() ?? '';
      // Format kelas: ubah "X AP" -> "X_AP"
      final String kelas = (row[kelasIndex]?.value.toString() ?? '')
          .toUpperCase()
          .replaceAll(' ', '_');

      if (nis.isEmpty || nama.isEmpty || kelas.isEmpty) {
        _onLog("  > Peringatan: Baris ${i + 1} dilewati (data tidak lengkap).");
        continue;
      }

      if (!kelas.startsWith('X_')) {
        _onLog(
            "  > Peringatan: Baris ${i + 1} dilewati (Kelas '$kelas' tidak valid, harus diawali 'X_').");
        continue;
      }

      final siswaRecord = {
        'nis': nis,
        'nama': nama,
        'kelas': kelas,
      };

      final docRef =
          _db.collection('siswa').doc(kelas).collection('data').doc(nis);
      batch.set(docRef, siswaRecord);
      totalSiswaBaru++;
    }

    if (totalSiswaBaru == 0) {
      _onLog("Tidak ada data siswa baru yang valid untuk diimpor.");
      return;
    }

    _onLog("Menyimpan $totalSiswaBaru siswa baru ke database...");
    await batch.commit();
    _onLog(
        "PROSES IMPOR SELESAI: $totalSiswaBaru siswa baru berhasil diimpor.");
  }
}
