import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';

class PengaturanLokasiPage extends StatefulWidget {
  const PengaturanLokasiPage({super.key});

  @override
  State<PengaturanLokasiPage> createState() => _PengaturanLokasiPageState();
}

class _PengaturanLokasiPageState extends State<PengaturanLokasiPage> {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final _formKey = GlobalKey<FormState>();

  final TextEditingController _latController = TextEditingController();
  final TextEditingController _lonController = TextEditingController();
  final TextEditingController _radController = TextEditingController();

  bool _isSaving = false;

  // Future untuk memuat data awal
  Future<DocumentSnapshot> _loadInitialData() {
    return _db.collection('settings').doc('school_location').get();
  }

  Future<void> _saveLocationSettings() async {
    // Validasi form
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      final latitude = double.parse(_latController.text);
      final longitude = double.parse(_lonController.text);
      final radius = int.parse(_radController.text);

      if (radius <= 0) {
        throw Exception("Radius harus lebih besar dari 0.");
      }

      // Simpan ke Firestore
      await _db.collection('settings').doc('school_location').set({
        'latitude': latitude,
        'longitude': longitude,
        'radius': radius,
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text("Pengaturan lokasi berhasil disimpan!"),
              backgroundColor: Colors.green),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text("Gagal menyimpan: ${e.toString()}"),
              backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<DocumentSnapshot>(
      future: _loadInitialData(),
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
          return Center(child: Text("Error: ${snapshot.error.toString()}"));
        }

        // Set nilai awal jika dokumen ada
        if (snapshot.hasData && snapshot.data!.exists) {
          final data = snapshot.data!.data() as Map<String, dynamic>;
          _latController.text = (data['latitude'] ?? '').toString();
          _lonController.text = (data['longitude'] ?? '').toString();
          _radController.text = (data['radius'] ?? '50').toString();
        } else {
          _radController.text = '50'; // Default radius
        }

        return ListView(
          padding: const EdgeInsets.all(16.0),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text("Konfigurasi Geofencing",
                          style: Theme.of(context).textTheme.titleLarge),
                      const SizedBox(height: 8),
                      Text(
                        "Data ini akan digunakan oleh Aplikasi Siswa untuk validasi absensi.",
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const Divider(height: 24),
                      TextFormField(
                        controller: _latController,
                        decoration: const InputDecoration(
                          labelText: "Latitude Sekolah",
                          hintText: "Contoh: -6.9175",
                        ),
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        validator: (value) {
                          if (value == null ||
                              value.isEmpty ||
                              double.tryParse(value) == null) {
                            return 'Latitude tidak valid.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _lonController,
                        decoration: const InputDecoration(
                          labelText: "Longitude Sekolah",
                          hintText: "Contoh: 107.6191",
                        ),
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        validator: (value) {
                          if (value == null ||
                              value.isEmpty ||
                              double.tryParse(value) == null) {
                            return 'Longitude tidak valid.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _radController,
                        decoration: const InputDecoration(
                          labelText: "Radius Toleransi (dalam meter)",
                          hintText: "Contoh: 50",
                        ),
                        keyboardType: TextInputType.number,
                        validator: (value) {
                          if (value == null ||
                              value.isEmpty ||
                              int.tryParse(value) == null ||
                              int.parse(value) <= 0) {
                            return 'Radius harus angka positif.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 24),
                      _isSaving
                          ? const Center(child: CircularProgressIndicator())
                          : ElevatedButton.icon(
                              onPressed: _saveLocationSettings,
                              icon: const Icon(Icons.save),
                              label: const Text("Simpan Konfigurasi"),
                            ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
