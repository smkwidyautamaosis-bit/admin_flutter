import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:admin_portal_absensi/utils/dropdown_helper.dart';
import 'package:go_router/go_router.dart';

class SiswaPage extends StatefulWidget {
  const SiswaPage({super.key});

  @override
  State<SiswaPage> createState() => _SiswaPageState();
}

class _SiswaPageState extends State<SiswaPage> {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  String? _selectedKelas;
  Stream<QuerySnapshot>? _siswaStream;

  @override
  void initState() {
    super.initState();
    // Set kelas pertama sebagai default
    // Ambil dari helper, pastikan helper sudah di-load
    _selectedKelas = DropdownHelper.getKelasDropdownItems().first.value;
    _loadSiswaStream();
  }

  void _loadSiswaStream() {
    if (_selectedKelas != null) {
      setState(() {
        _siswaStream = _db
            .collection('siswa')
            .doc(_selectedKelas)
            .collection('data')
            .orderBy('nis') // Urutkan berdasarkan NIS
            .snapshots();
      });
    }
  }

  void _onKelasChanged(String? newValue) {
    if (newValue != null) {
      setState(() {
        _selectedKelas = newValue;
        _loadSiswaStream();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16.0),
      children: [
        // TODO: Kartu Aksi Cepat (akan diimplementasikan nanti)
        // Card( ... ),

        // Kartu Daftar Siswa
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text("Daftar Siswa",
                    style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 16),
                // Filter Kelas
                SizedBox(
                  width: 300, // Batasi lebar dropdown
                  child: DropdownButtonFormField<String>(
                    initialValue: _selectedKelas,
                    hint: const Text("Pilih Kelas"),
                    items: DropdownHelper.getKelasDropdownItems(),
                    onChanged: _onKelasChanged,
                    decoration:
                        const InputDecoration(labelText: "Filter Kelas"),
                  ),
                ),
                const SizedBox(height: 24),
                // Tabel Siswa (Real-time)
                StreamBuilder<QuerySnapshot>(
                  stream: _siswaStream,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (snapshot.hasError) {
                      return Center(
                          child: Text("Error: ${snapshot.error.toString()}"));
                    }
                    if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                      return Center(
                          child: Text(
                              "Tidak ada data siswa untuk kelas $_selectedKelas."));
                    }

                    // Tampilkan data
                    final docs = snapshot.data!.docs;
                    return SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: DataTable(
                        columns: const [
                          DataColumn(label: Text('NIS')),
                          DataColumn(label: Text('Nama')),
                          DataColumn(label: Text('Kelas')),
                          DataColumn(label: Text('Email Akun')),
                        ],
                        rows: docs.map((doc) {
                          final data = doc.data() as Map<String, dynamic>;
                          final nis = data['nis'] ?? '-';
                          final nama = data['nama'] ?? '-';
                          return DataRow(
                            cells: [
                              DataCell(Text(nis)),
                              DataCell(
                                // Nama bisa diklik
                                TextButton(
                                  style: TextButton.styleFrom(
                                    padding: EdgeInsets.zero,
                                    alignment: Alignment.centerLeft,
                                  ),
                                  onPressed: () {
                                    // Navigasi ke halaman profil
                                    context.go('/admin/siswa/$nis');
                                  },
                                  child: Text(nama),
                                ),
                              ),
                              DataCell(Text(
                                  (data['kelas'] ?? '-').replaceAll('_', ' '))),
                              DataCell(Text('$nis@smkwu.sch.id')),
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
