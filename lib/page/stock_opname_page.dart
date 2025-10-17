import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'package:pos_system/history/riwayat_so.dart';

class StockOpnamePage extends StatefulWidget {
  const StockOpnamePage({super.key});

  @override
  State<StockOpnamePage> createState() => _StockOpnamePageState();
}

class Product {
  String id;
  String nama;
  int stok;
  int stokFisik;
  int harga;
  String kategori; 

  Product({
    required this.id,
    required this.nama,
    required this.stok,
    required this.stokFisik,
    required this.harga,
    required this.kategori,
  });

  int get selisih => stokFisik - stok;
  int get selisihRp => selisih * harga;

  factory Product.fromFirestore(
    DocumentSnapshot doc,
    Map<String, String> kategoriMap,
  ) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    final kategoriId = data['kategori_id'];
    final kategoriNama = kategoriMap[kategoriId] ?? 'Lainnya';

    return Product(
      id: doc.id,
      nama: data['nama_produk'] ?? '',
      stok: data['stok'] ?? 0,
      stokFisik: data['stok'] ?? 0,
      harga: data['hargaJual'] ?? 0,
      kategori: kategoriNama,
    );
  }
}

class _StockOpnamePageState extends State<StockOpnamePage> {
  final _produkRef   = FirebaseFirestore.instance.collection('produk');
  final _kategoriRef = FirebaseFirestore.instance.collection('kategori');
  final _soRef       = FirebaseFirestore.instance.collection('stock_opname');
  final _uid         = FirebaseAuth.instance.currentUser?.uid ?? '';

  final TextEditingController _searchC = TextEditingController();

  List<Product> _produk   = [];
  List<Product> _filtered = [];
  Map<String, String> _kategoriMap = {};
  List<String> _kategoriList = ['Semua'];

  String _selectedKategori = 'Semua';

  final _fmtRp = NumberFormat.currency(locale: 'id', symbol: 'Rp', decimalDigits: 0);

  @override
  void initState() {
    super.initState();
    _initData();
    _searchC.addListener(_applyFilter);
  }

  Future<void> _initData() async {
    await _loadKategori();
    await _loadProduk();
  }

  Future<void> _loadKategori() async {
    final snap = await _kategoriRef.get();
    final map = <String, String>{};
    for (var doc in snap.docs) {
      map[doc.id] = doc['nama'];
    }

    final namaKategori = map.values.toSet().toList()..sort((a, b) => a.compareTo(b));

    setState(() {
      _kategoriMap  = map;
      _kategoriList = ['Semua', ...namaKategori, 'Lainnya'];
    });
  }

  Future<void> _loadProduk() async {
    final snap = await _produkRef.get();
    final list = snap.docs.map((d) => Product.fromFirestore(d, _kategoriMap)).toList();

    setState(() {
      _produk = list;
      _applyFilter();
    });
  }

  void _applyFilter() {
    final key = _searchC.text.toLowerCase();
    setState(() {
      _filtered = _produk.where((p) {
        final matchCat  = _selectedKategori == 'Semua' || p.kategori == _selectedKategori;
        final matchName = p.nama.toLowerCase().contains(key);
        return matchCat && matchName;
      }).toList();
    });
  }

  Future<void> _simpan(Product p) async {
    final now = Timestamp.now();
    await _soRef.add({
      'produk_id'  : p.id,
      'nama_produk': p.nama,
      'stok_sistem': p.stok,
      'stok_fisik' : p.stokFisik,
      'selisih'    : p.selisih,
      'selisih_rp' : p.selisihRp,
      'kategori'   : p.kategori,
      'tanggal'    : now,
      'uid'        : _uid,
      'created_at' : now,
    });
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Opname "${p.nama}" disimpan')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Stock Opname'),
      actions: [
        IconButton(
            icon:const Icon(Icons.view_stream),
            onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const RiwayatSoPage())),
          )
      ]),
      body: Column(
        children: [
          _buildFilterSection(),
          const Divider(height: 0),
          Expanded(child: _buildList()),
        ],
      ),
    );
  }

  Widget _buildFilterSection() {
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          TextField(
            controller: _searchC,
            decoration: const InputDecoration(
              labelText: 'Cari Produk',
              prefixIcon: Icon(Icons.search),
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          DropdownButton<String>(
            isExpanded: true,
            value: _selectedKategori,
            items: _kategoriList
                .map((k) => DropdownMenuItem(value: k, child: Text(k)))
                .toList(),
            onChanged: (v) {
              if (v == null) return;
              setState(() {
                _selectedKategori = v;
              });
              _applyFilter();
            },
          ),
        ],
      ),
    );
  }

  Widget _buildList() {
    if (_filtered.isEmpty) {
      return const Center(child: Text('Tidak ada produk'));
    }

    return ListView.builder(
      itemCount: _filtered.length,
      itemBuilder: (_, i) {
        final p = _filtered[i];
        return Card(
          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(p.nama, style: const TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Stok Sistem: ${p.stok}'),
                    Text('Harga: ${_fmtRp.format(p.harga)}'),
                  ],
                ),
                const SizedBox(height: 8),
                TextFormField(
                  initialValue: p.stokFisik.toString(),
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Stok Fisik'),
                  onChanged: (val) => setState(() => p.stokFisik = int.tryParse(val) ?? 0),
                ),
                const SizedBox(height: 6),
                Text(
                  'Selisih: ${p.selisih} (${_fmtRp.format(p.selisihRp)})',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: p.selisih < 0 ? Colors.red : Colors.green,
                  ),
                ),
                const SizedBox(height: 6),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    icon: const Icon(Icons.save),
                    label: const Text('Simpan Opname'),
                    onPressed: () => _simpan(p),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
