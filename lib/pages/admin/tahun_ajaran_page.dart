import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:admin_portal_absensi/services/tahun_ajaran_service.dart';

class TahunAjaranPage extends StatefulWidget {
  const TahunAjaranPage({super.key});

  @override
  State<TahunAjaranPage> createState() => _TahunAjaranPageState();
}

class _TahunAjaranPageState extends State<TahunAjaranPage> {
  late TahunAjaranService _service;
  final List<String> _logMessages = [];
  bool _isGraduating = false;
  bool _isPromoting = false;
  bool _isImporting = false;

  @override
  void initState() {
    super.initState();
    // Inisialisasi service dan teruskan fungsi _addLog sebagai callback
    _service = TahunAjaranService(onLog: _addLog);
  }

  // Callback untuk service agar bisa menulis log ke UI
  void _addLog(String message) {
    setState(() {
      _logMessages.insert(
          0, "[${DateTime.now().toLocal().toString().split(' ')[1]}] $message");
    });
  }

  // --- HANDLER UNTUK TOMBOL-TOMBOL ---

  Future<void> _handleGraduate() async {
    final bool? confirm = await _showConfirmationDialog(
        "Luluskan Siswa Kelas XII",
        "PERINGATAN! Anda akan MENGARSIPKAN SEMUA riwayat absensi siswa KELAS XII dan MENGHAPUS data profil siswa mereka dari daftar aktif. Aksi ini TIDAK DAPAT DIBATALKAN. Lanjutkan?",
        "Ya, Luluskan Sekarang");
    if (confirm != true) return;

    setState(() {
      _isGraduating = true;
      _logMessages.clear();
    });
    try {
      await _service.processGraduation();
    } catch (e) {
      _addLog("ERROR: ${e.toString()}");
    } finally {
      setState(() {
        _isGraduating = false;
      });
    }
  }

  Future<void> _handlePromote() async {
    final bool? confirm = await _showConfirmationDialog(
        "Naikkan Tingkat Kelas",
        "PENTING! Anda akan memindahkan data siswa: Kelas X -> XI dan Kelas XI -> XII. Pastikan proses KELULUSAN (Langkah 1) sudah SELESAI dijalankan SEBELUMNYA. Lanjutkan?",
        "Ya, Naikkan Kelas");
    if (confirm != true) return;

    setState(() {
      _isPromoting = true;
      _logMessages.clear();
    });
    try {
      await _service.processPromotion();
    } catch (e) {
      _addLog("ERROR: ${e.toString()}");
    } finally {
      setState(() {
        _isPromoting = false;
      });
    }
  }

  Future<void> _handlePickAndImportFile() async {
    final bool? confirm = await _showConfirmationDialog(
        "Impor Siswa Baru (Kelas X)",
        "Anda akan memilih file Excel (.xlsx) untuk mengimpor siswa baru. Pastikan file memiliki kolom 'nis', 'nama', dan 'kelas'. Siswa dengan NIS yang sama akan ditimpa. Lanjutkan?",
        "Pilih File");
    if (confirm != true) return;

    setState(() {
      _isImporting = true;
      _logMessages.clear();
    });
    try {
      // 1. Pilih file
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['xlsx'],
        withData: true, // PENTING: untuk membaca bytes di web
      );

      if (result != null && result.files.first.bytes != null) {
        PlatformFile file = result.files.first;
        _addLog("File dipilih: ${file.name}");
        // 2. Kirim ke service untuk diproses
        await _service.processNewStudentImport(file);
      } else {
        _addLog("Pemilihan file dibatalkan atau file tidak valid.");
      }
    } catch (e) {
      _addLog("ERROR: ${e.toString()}");
    } finally {
      setState(() {
        _isImporting = false;
      });
    }
  }

  // Helper untuk menampilkan dialog konfirmasi
  Future<bool?> _showConfirmationDialog(
      String title, String content, String confirmText) {
    return showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text(title),
          content: Text(content),
          actions: <Widget>[
            TextButton(
              child: const Text('Batal'),
              onPressed: () => Navigator.of(context).pop(false),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(context).pop(true),
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red[700]),
              child: Text(confirmText),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    // Cek apakah ada proses yang sedang berjalan
    final bool isProcessing = _isGraduating || _isPromoting || _isImporting;

    return ListView(
      padding: const EdgeInsets.all(16.0),
      children: [
        // Kartu Peringatan
        Card(
          color: Colors.amber[50],
          child: const Padding(
            padding: EdgeInsets.all(16.0),
            child: ListTile(
              leading:
                  Icon(Icons.warning_rounded, color: Colors.orange, size: 40),
              title: Text("PERHATIAN SANGAT PENTING!",
                  style: TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text(
                  "Fitur di halaman ini mengubah data siswa secara permanen. Lakukan proses ini hanya SATU KALI setiap akhir tahun ajaran baru, dan lakukan secara BERURUTAN dari Langkah 1 ke 3."),
            ),
          ),
        ),
        const SizedBox(height: 16),

        // Langkah 1: Kelulusan
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const ListTile(
                  leading: CircleAvatar(child: Text("1")),
                  title: Text("Arsipkan & Luluskan Siswa Kelas XII"),
                  subtitle: Text(
                      "Mengarsipkan riwayat absensi dan menghapus data siswa Kelas XII."),
                ),
                const SizedBox(height: 16),
                _isGraduating
                    ? const Center(child: CircularProgressIndicator())
                    : ElevatedButton.icon(
                        onPressed: isProcessing ? null : _handleGraduate,
                        icon: const Icon(Icons.school_outlined),
                        label: const Text("Mulai Proses Kelulusan"),
                        style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.red[700]),
                      )
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),

        // Langkah 2: Kenaikan Kelas
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const ListTile(
                  leading: CircleAvatar(child: Text("2")),
                  title: Text("Naikkan Tingkat Kelas XI & X"),
                  subtitle: Text(
                      "Memindahkan siswa X -> XI dan XI -> XII. Lakukan SETELAH Langkah 1."),
                ),
                const SizedBox(height: 16),
                _isPromoting
                    ? const Center(child: CircularProgressIndicator())
                    : ElevatedButton.icon(
                        onPressed: isProcessing ? null : _handlePromote,
                        icon: const Icon(Icons.upgrade_rounded),
                        label: const Text("Mulai Proses Kenaikan Kelas"),
                      )
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),

        // Langkah 3: Impor Siswa Baru
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const ListTile(
                  leading: CircleAvatar(child: Text("3")),
                  title: Text("Impor Siswa Baru (Kelas X)"),
                  subtitle: Text(
                      "Impor data siswa Kelas X baru dari file Excel (.xlsx)."),
                ),
                const SizedBox(height: 16),
                _isImporting
                    ? const Center(child: CircularProgressIndicator())
                    : ElevatedButton.icon(
                        onPressed:
                            isProcessing ? null : _handlePickAndImportFile,
                        icon: const Icon(Icons.upload_file_rounded),
                        label: const Text("Pilih File Excel & Impor"),
                      )
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),

        // Log Viewer
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text("Log Proses",
                    style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 16),
                Container(
                  height: 300,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: Colors.grey[900],
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.grey[700]!),
                  ),
                  padding: const EdgeInsets.all(12.0),
                  child: _logMessages.isEmpty
                      ? const Text("Log proses akan muncul di sini...",
                          style: TextStyle(color: Colors.grey))
                      : ListView.builder(
                          reverse: true, // Tampilkan log terbaru di atas
                          itemCount: _logMessages.length,
                          itemBuilder: (context, index) {
                            final log = _logMessages[index];
                            Color logColor = Colors.white;
                            if (log.contains("ERROR:")) {
                              logColor = Colors.red[300]!;
                            }
                            if (log.contains("SELESAI:")) {
                              logColor = Colors.green[300]!;
                            }
                            return Text(log,
                                style: TextStyle(
                                    color: logColor, fontFamily: 'monospace'));
                          },
                        ),
                )
              ],
            ),
          ),
        )
      ],
    );
  }
}
