import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class ProdukByKategoriPage extends StatelessWidget {
  const ProdukByKategoriPage({super.key});

  @override
  Widget build(BuildContext context) {
    final args = ModalRoute.of(context)!.settings.arguments as Map<String, dynamic>;
    final kategoriId = args['kategori_id'] as String;

    return Scaffold(
      appBar: AppBar(
        title: const Text("Produk per Kategori"),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('produk')
            .where('kategori_id', isEqualTo: kategoriId)
            .snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final docs = snapshot.data!.docs;

          if (docs.isEmpty) {
            return const Center(child: Text("Tidak ada produk untuk kategori ini."));
          }

          return ListView.builder(
            itemCount: docs.length,
            itemBuilder: (context, index) {
              final doc = docs[index];
              final data = doc.data() as Map<String, dynamic>;

              final nama = (data['nama_produk'] ?? '').toString().trim();
              final harga = data['hargaJual'] ?? 0;
              final terjual = data['terjual'] ?? 0;

              return ListTile(
                leading: const Icon(Icons.shopping_bag),
                title: Text(nama.isNotEmpty ? nama : 'Tanpa Nama'),
                subtitle: Text('Harga: Rp$harga | Terjual: $terjual'),
              );
            },
          );
        },
      ),
    );
  }
}
