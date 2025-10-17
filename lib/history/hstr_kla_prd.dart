import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

class RiwayatStokProdukPage extends StatelessWidget {
  const RiwayatStokProdukPage({super.key});

  @override
  Widget build(BuildContext context) {
    final logRef = FirebaseFirestore.instance
        .collection('produk_stok_log')
        .orderBy('tanggal', descending: true);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Riwayat Stok Produk'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            Navigator.pop(context); 
          },
        ),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: logRef.snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final docs = snapshot.data?.docs ?? [];

          if (docs.isEmpty) {
            return const Center(child: Text('Belum ada riwayat stok.'));
          }

          return ListView.builder(
            itemCount: docs.length,
            itemBuilder: (context, index) {
              final data = docs[index].data() as Map<String, dynamic>;
              final tanggal = (data['tanggal'] as Timestamp).toDate();
              final jenis = data['jenis'] ?? '';
              final jumlah = data['jumlah'] ?? 0;
              final sumber = data['sumber'] ?? '-';
              final harga = data['hargaBeli'] ?? 0;
              final produkId = data['produk_id'] ?? '-';

              return ListTile(
                leading: Icon(
                  jenis == 'masuk' ? Icons.add : Icons.remove,
                  color: jenis == 'masuk' ? Colors.green : Colors.red,
                ),
                title: Text('$jenis — $jumlah unit'),
                subtitle: Text(
                  'Tanggal: ${DateFormat('dd/MM/yyyy').format(tanggal)}\n'
                  'Sumber: $sumber\nProduk ID: $produkId',
                ),
                trailing: jenis == 'masuk'
                    ? Text('Rp${harga.toString()}', style: const TextStyle(fontSize: 12))
                    : null,
              );
            },
          );
        },
      ),
    );
  }
}
