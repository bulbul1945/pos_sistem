import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

class LaporanSoPage extends StatelessWidget {
  const LaporanSoPage({super.key});

  @override
  Widget build(BuildContext context) {
    final laporanRef = FirebaseFirestore.instance
        .collection('riwayat_export_so')
        .orderBy('timestamp', descending: true);
    final fmt = DateFormat('dd/MM/yyyy');

    return Scaffold(
      appBar: AppBar(title: const Text('Laporan Export SO')),
      body: StreamBuilder<QuerySnapshot>(
        stream: laporanRef.snapshots(),
        builder: (_, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(child: Text('Belum ada laporan export'));
          }

          final docs = snapshot.data!.docs;

          return ListView.builder(
            itemCount: docs.length,
            itemBuilder: (_, i) {
              final m = docs[i].data() as Map<String, dynamic>;
              final start   = (m['start_date'] as Timestamp).toDate();
              final end     = (m['end_date'] as Timestamp).toDate();
              final totalRp = m['total_selisih_rp'] ?? 0;
              final jmlProd = m['jumlah_produk'] ?? 0;

              return ListTile(
                leading: const Icon(Icons.file_copy),
                title: Text('Periode ${fmt.format(start)} – ${fmt.format(end)}'),
                subtitle: Text('Produk: $jmlProd | Selisih: Rp ${NumberFormat('#,###').format(totalRp)}'),
              );
            },
          );
        },
      ),
    );
  }
}
