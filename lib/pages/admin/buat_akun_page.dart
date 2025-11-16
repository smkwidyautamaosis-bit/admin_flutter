import 'package:flutter/material.dart';
// HAPUS: import 'package:cloud_functions/cloud_functions.dart';
import 'package:admin_portal_absensi/services/buat_akun_service.dart'; // <-- GANTI DENGAN SERVICE BARU
import 'package:flutter_spinkit/flutter_spinkit.dart';

class BuatAkunPage extends StatefulWidget {
  const BuatAkunPage({super.key});

  @override
  State<BuatAkunPage> createState() => _BuatAkunPageState();
}

class _BuatAkunPageState extends State<BuatAkunPage> {
  // HAPUS: final FirebaseFunctions _functions = ...
  late BuatAkunService _service; // <-- BUAT INSTANCE SERVICE

  final TextEditingController _passwordController =
      TextEditingController(text: 'smkwu2025');
  final List<String> _logMessages = [];
  bool _isProcessing = false;

  @override
  void initState() {
    super.initState();
    // Inisialisasi service dengan callback _addLog
    _service = BuatAkunService(onLog: _addLog);
  }

  void _addLog(String message) {
    setState(() {
      _logMessages.insert(
          0, "[${DateTime.now().toLocal().toString().split(' ')[1]}] $message");
    });
  }

  Future<void> _startGenerationProcess() async {
    final password = _passwordController.text;
    if (password.length < 6) {
      _addLog("ERROR: Password default harus minimal 6 karakter.");
      return;
    }

    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Konfirmasi Pembuatan Akun Massal'),
          content: Text(
              'Anda akan membuat akun untuk SEMUA siswa di koleksi "siswa" yang belum memiliki akun. Akun yang sudah ada akan DILEWATI.\n\nPassword default yang akan digunakan: "$password"\n\nAksi ini tidak dapat dibatalkan. Lanjutkan?'),
          actions: <Widget>[
            TextButton(
              child: const Text('Batal'),
              onPressed: () => Navigator.of(context).pop(false),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(context).pop(true),
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red[700]),
              child: const Text('Ya, Buat Akun'),
            ),
          ],
        );
      },
    );

    if (confirm != true) return;

    setState(() {
      _isProcessing = true;
      _logMessages.clear();
      _addLog("Memulai proses... (Ini mungkin perlu waktu beberapa menit)");
    });

    try {
      // Panggil SERVICE lokal, bukan Cloud Function
      final result = await _service.processMassUserCreation(password);

      // Tangkap hasil dari service
      _addLog("------------------------------------");
      _addLog("PROSES PEMBUATAN AKUN SELESAI");
      _addLog("Berhasil dibuat: ${result['successCount']}");
      _addLog("Gagal dibuat: ${result['failCount']}");
      _addLog("Dilewati (akun sudah ada): ${result['skippedCount']}");
      _addLog("------------------------------------");

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text("Proses pembuatan akun massal selesai."),
            backgroundColor: Colors.green),
      );
    } catch (e) {
      _addLog("ERROR: ${e.toString()}");
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text("Gagal memanggil service: ${e.toString()}"),
            backgroundColor: Colors.red),
      );
    } finally {
      setState(() {
        _isProcessing = false;
      });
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
                Text("Generator Akun Siswa",
                    style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                Text(
                  "Fitur ini akan membaca data dari koleksi 'siswa', lalu membuat akun login (Firebase Auth) dan data 'users' secara otomatis untuk siswa yang belum terdaftar.",
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const Divider(height: 24),
                TextFormField(
                  controller: _passwordController,
                  decoration: const InputDecoration(
                    labelText: "Password Default untuk Semua Siswa",
                  ),
                  validator: (value) {
                    if (value == null || value.length < 6) {
                      return 'Password harus minimal 6 karakter.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 24),
                _isProcessing
                    ? const Center(
                        child: SpinKitFadingCircle(
                          color: Color(0xFF800000),
                          size: 50.0,
                        ),
                      )
                    : ElevatedButton.icon(
                        onPressed: _startGenerationProcess,
                        icon: const Icon(Icons.people_alt_rounded),
                        label: const Text("Mulai Proses Pembuatan Akun"),
                      ),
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
