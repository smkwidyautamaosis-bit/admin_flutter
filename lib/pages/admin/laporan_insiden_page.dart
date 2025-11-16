import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class LaporanInsidenPage extends StatelessWidget {
  const LaporanInsidenPage({super.key});

  @override
  Widget build(BuildContext context) {
    // Stream untuk mengambil data dari koleksi 'insiden'
    final Stream<QuerySnapshot> insidenStream = FirebaseFirestore.instance
        .collection('insiden')
        .orderBy('timestamp', descending: true) // Terbaru di atas
        .snapshots();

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
                  "Laporan Insiden",
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                Text(
                  "Catatan kejadian yang dilaporkan oleh petugas jaga (OSIS).",
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 16),
                // Gunakan StreamBuilder untuk data real-time
                StreamBuilder<QuerySnapshot>(
                  stream: insidenStream,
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
                        child: Text("Belum ada laporan insiden yang tercatat."),
                      ));
                    }

                    // Tampilkan sebagai daftar
                    return ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: snapshot.data!.docs.length,
                      separatorBuilder: (context, index) => const Divider(),
                      itemBuilder: (context, index) {
                        final doc = snapshot.data!.docs[index];
                        final data = doc.data() as Map<String, dynamic>;

                        // Format tanggal dan waktu
                        String formattedDate = "Tanggal tidak valid";
                        final timestamp =
                            (data['timestamp'] as Timestamp?)?.toDate();
                        if (timestamp != null) {
                          // Format: 16 Nov 2025, 10:30
                          formattedDate =
                              DateFormat('d MMM yyyy, HH:mm', 'id_ID')
                                  .format(timestamp);
                        } else {
                          // Fallback jika timestamp tidak ada
                          formattedDate = "${data['tanggal']} ${data['waktu']}";
                        }

                        return ListTile(
                          title:
                              Text(data['deskripsi'] ?? 'Tidak ada deskripsi'),
                          subtitle: Text(
                              "Pelapor: ${data['pelapor'] ?? '?'}\nPada: $formattedDate"),
                          isThreeLine: true,
                          leading: const Icon(Icons.warning_amber_rounded,
                              color: Colors.orange),
                        );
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
}
