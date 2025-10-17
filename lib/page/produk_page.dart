import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../form/produk_form.dart';
import '../form/kelola_stok.dart';
import '../history/hstr_kla_prd.dart';

class ProdukPage extends StatefulWidget {
  const ProdukPage({super.key});

  @override
  State<ProdukPage> createState() => _ProdukPageState();
}

class _ProdukPageState extends State<ProdukPage> {
  final produkRef = FirebaseFirestore.instance.collection('produk');
  final kategoriRef = FirebaseFirestore.instance.collection('kategori');
  final uid = FirebaseAuth.instance.currentUser?.uid;

  Map<String, String> kategoriMap = {};
  bool showLowOnly = false;

  @override
  void initState() {
    super.initState();
    loadKategori();
  }

  Future<void> loadKategori() async {
    final snapshot = await kategoriRef.get();
    final map = <String, String>{};
    for (var doc in snapshot.docs) {
      map[doc.id] = doc['nama'];
    }
    setState(() {
      kategoriMap = map;
    });
  }

  int toInt(dynamic val) {
    if (val == null) return 0;
    if (val is int) return val;
    if (val is String) return int.tryParse(val) ?? 0;
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Produk'),
        actions: [
          IconButton(
            tooltip: showLowOnly ? 'Tampilkan Semua' : 'Filter Stok Rendah',
            icon: Icon(showLowOnly ? Icons.filter_alt : Icons.filter_alt_off),
            onPressed: () => setState(() => showLowOnly = !showLowOnly),
          ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: produkRef.where('uid', isEqualTo: uid).snapshots(),
        builder: (context, snap) {
          if (snap.hasError) return const Center(child: Text('Terjadi error'));
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());

          final allDocs = snap.data!.docs;

          final filteredDocs = showLowOnly
              ? allDocs.where((d) {
                  final m = d.data() as Map<String, dynamic>;
                  return toInt(m['stok']) < toInt(m['minStok']);
                }).toList()
              : allDocs;

          final lowStockDocs = allDocs.where((d) {
            final m = d.data() as Map<String, dynamic>;
            return toInt(m['stok']) < toInt(m['minStok']);
          }).toList();

          if (filteredDocs.isEmpty) {
            return const Center(child: Text("Tidak ada produk ditampilkan"));
          }

          filteredDocs.sort((a, b) {
            final m1 = a.data() as Map<String, dynamic>;
            final m2 = b.data() as Map<String, dynamic>;
            return (m1['nama_produk'] ?? '').compareTo(m2['nama_produk'] ?? '');
          });

          return Column(
            children: [
              if (!showLowOnly && lowStockDocs.isNotEmpty)
                Container(
                  color: Colors.amber.shade100,
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      const Icon(Icons.warning_amber, color: Colors.orange),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Ada ${lowStockDocs.length} produk dengan stok di bawah minimum!',
                          style: const TextStyle(color: Colors.black87),
                        ),
                      ),
                    ],
                  ),
                ),
              Expanded(
                child: ListView.builder(
                  itemCount: filteredDocs.length,
                  itemBuilder: (context, index) {
                    final doc = filteredDocs[index];
                    final data = doc.data() as Map<String, dynamic>;
                    final kategoriNama = kategoriMap[data['kategori_id']] ?? '-';
                    final stok = toInt(data['stok']);
                    final minStok = toInt(data['minStok']);
                    final isLowStock = stok < minStok;
                    final terjual = toInt(data['terjual']);

                    return ListTile(
                      tileColor: isLowStock ? Colors.red.shade50 : null,
                      leading: isLowStock
                          ? const Icon(Icons.warning_amber_rounded, color: Colors.red)
                          : null,
                      title: Text(
                        data['nama_produk'] ?? '-',
                        style: TextStyle(
                          color: isLowStock ? Colors.red : null,
                          fontWeight: isLowStock ? FontWeight.bold : FontWeight.normal,
                        ),
                      ),
                      subtitle: Text(
                        'Kategori: $kategoriNama\n'
                        'Harga Beli: Rp${data['hargaBeli']} | '
                        'Harga Jual: Rp${data['hargaJual']} | '
                        'Stok: $stok | Terjual: $terjual',
                        style: TextStyle(
                          color: isLowStock ? Colors.red : null,
                        ),
                      ),
                      isThreeLine: true,
                      onTap: () => showDialog(
                        context: context,
                        builder: (_) => AlertDialog(
                          title: Text(data['nama_produk']),
                          content: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Kategori: $kategoriNama'),
                              Text('Stok: $stok'),
                              Text('Minimum Stok: $minStok'),
                              Text('Harga Beli: Rp${data['hargaBeli']}'),
                              Text('Harga Jual: Rp${data['hargaJual']}'),
                            ],
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(context),
                              child: const Text('Tutup'),
                            ),
                          ],
                        ),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.edit),
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => ProdukForm(
                                    id: doc.id,
                                    initialData: data,
                                  ),
                                ),
                              );
                            },
                          ),
                          IconButton(
                            icon: const Icon(Icons.inventory),
                            tooltip: 'Kelola Stok',
                            onPressed: () {
                              showDialog(
                                context: context,
                                builder: (_) => KelolaStokDialog(
                                  produkId: doc.id,
                                  produkData: data,
                                ),
                              );
                            },
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete),
                            onPressed: () async {
                              final confirm = await showDialog<bool>(
                                context: context,
                                builder: (_) => AlertDialog(
                                  title: const Text('Konfirmasi'),
                                  content:
                                      const Text('Yakin ingin menghapus produk ini?'),
                                  actions: [
                                    TextButton(
                                      onPressed: () => Navigator.pop(context, false),
                                      child: const Text('Batal'),
                                    ),
                                    TextButton(
                                      onPressed: () => Navigator.pop(context, true),
                                      child: const Text('Hapus',
                                          style: TextStyle(color: Colors.red)),
                                    ),
                                  ],
                                ),
                              );
                              if (confirm == true) {
                                await produkRef.doc(doc.id).delete();
                                if (!mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Produk berhasil dihapus')),
                                );
                              }
                            },
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
      floatingActionButton: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          FloatingActionButton.small(
            heroTag: 'fab_riwayat',
            child: const Icon(Icons.history),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const RiwayatStokProdukPage()),
              );
            },
          ),
          const SizedBox(height: 12),
          FloatingActionButton(
            heroTag: 'fab_tambah',
            child: const Icon(Icons.add),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const ProdukForm()),
              );
            },
          ),
        ],
      ),
    );
  }
}
