import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class ProdukForm extends StatefulWidget {
  final String? id;
  final Map<String, dynamic>? initialData;

  const ProdukForm({super.key, this.id, this.initialData});

  @override
  State<ProdukForm> createState() => _ProdukFormState();
}

class _ProdukFormState extends State<ProdukForm> {
  final _formKey = GlobalKey<FormState>();
  final _namaController = TextEditingController();
  final _stokController = TextEditingController();
  final _hargaBeliController = TextEditingController();
  final _hargaJualController = TextEditingController();
  final _diskonController = TextEditingController();
  final _minStokController = TextEditingController();

  String? selectedKategoriId;

  @override
  void initState() {
    super.initState();
    if (widget.initialData != null) {
      _namaController.text = widget.initialData!['nama_produk'] ?? '';
      _stokController.text = widget.initialData!['stok']?.toString() ?? '';
      _hargaBeliController.text = widget.initialData!['hargaBeli']?.toString() ?? '';
      _hargaJualController.text = widget.initialData!['hargaJual']?.toString() ?? '';
      _diskonController.text = widget.initialData!['diskonPersen']?.toString() ?? '';
      _minStokController.text = widget.initialData!['minStok']?.toString() ?? '';
      selectedKategoriId = widget.initialData!['kategori_id'];
    }
  }

  @override
  void dispose() {
    _namaController.dispose();
    _stokController.dispose();
    _hargaBeliController.dispose();
    _hargaJualController.dispose();
    _diskonController.dispose();
    _minStokController.dispose();
    super.dispose();
  }

  Future<String> _generateNewProdukId() async {
    final snapshot = await FirebaseFirestore.instance
        .collection('produk')
        .orderBy('id', descending: true)
        .limit(1)
        .get();

    if (snapshot.docs.isEmpty) return 'PRD01';

    final lastId = snapshot.docs.first.data()['id'] as String? ?? '';
    final lastNumber = int.tryParse(lastId.replaceAll('PRD', '')) ?? 0;
    final newNumber = lastNumber + 1;
    return 'PRD${newNumber.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.id != null;
    final produkRef = FirebaseFirestore.instance.collection('produk');
    final kategoriRef = FirebaseFirestore.instance.collection('kategori');

    return Scaffold(
      appBar: AppBar(title: Text(isEdit ? 'Edit Produk' : 'Tambah Produk')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: ListView(
            children: [
              TextFormField(
                controller: _namaController,
                decoration: const InputDecoration(labelText: 'Nama Produk'),
                validator: (v) => v == null || v.isEmpty ? 'Wajib diisi' : null,
              ),
              TextFormField(
                controller: _stokController,
                decoration: const InputDecoration(labelText: 'Stok'),
                keyboardType: TextInputType.number,
                validator: (v) => v == null || v.isEmpty ? 'Wajib diisi' : null,
              ),
              TextFormField(
                controller: _minStokController,
                decoration: const InputDecoration(labelText: 'Minimum Stok'),
                keyboardType: TextInputType.number,
                validator: (v) => v == null || v.isEmpty ? 'Wajib diisi' : null,
              ),
              TextFormField(
                controller: _hargaBeliController,
                decoration: const InputDecoration(labelText: 'Harga Beli'),
                keyboardType: TextInputType.number,
                validator: (v) => v == null || v.isEmpty ? 'Masukkan harga beli' : null,
              ),
              TextFormField(
                controller: _hargaJualController,
                decoration: const InputDecoration(labelText: 'Harga Jual'),
                keyboardType: TextInputType.number,
                validator: (v) => v == null || v.isEmpty ? 'Masukkan harga jual' : null,
              ),
              TextFormField(
                controller: _diskonController,
                decoration: const InputDecoration(labelText: 'Diskon (%)'),
                keyboardType: TextInputType.number,
                validator: (v) {
                  if (v == null || v.isEmpty) return null;
                  final val = int.tryParse(v);
                  if (val == null || val < 0 || val > 100) return 'Diskon harus antara 0–100';
                  return null;
                },
              ),
              const SizedBox(height: 16),
              StreamBuilder<QuerySnapshot>(
                stream: kategoriRef.orderBy('id').snapshots(),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                    return const Text("Kategori belum tersedia.");
                  }

                  final items = snapshot.data!.docs.map((doc) {
                    final data = doc.data() as Map<String, dynamic>;
                    return DropdownMenuItem<String>(
                      value: doc.id,
                      child: Text(data['nama'] ?? '-'),
                    );
                  }).toList();

                  return DropdownButtonFormField<String>(
                    value: selectedKategoriId,
                    hint: const Text('Pilih Kategori'),
                    items: items,
                    onChanged: (v) => setState(() => selectedKategoriId = v),
                    validator: (v) => v == null ? 'Wajib pilih kategori' : null,
                  );
                },
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: () async {
                  if (!_formKey.currentState!.validate()) return;
                  if (selectedKategoriId == null) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Pilih kategori terlebih dahulu')),
                    );
                    return;
                  }

                  final data = {
                    'nama_produk': _namaController.text.trim(),
                    'stok': int.parse(_stokController.text),
                    'minStok': int.parse(_minStokController.text),
                    'hargaBeli': int.parse(_hargaBeliController.text),
                    'hargaJual': int.parse(_hargaJualController.text),
                    'diskonPersen': int.tryParse(_diskonController.text) ?? 0,
                    'kategori_id': selectedKategoriId,
                    'uid': FirebaseAuth.instance.currentUser?.uid,
                    'terjual': widget.initialData?['terjual'] ?? 0,
                  };

                  try {
                    if (isEdit) {
                      await produkRef.doc(widget.id).update(data);
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Produk berhasil diperbarui!')),
                      );
                    } else {
                      final newId = await _generateNewProdukId();
                      await produkRef.doc(newId).set({'id': newId, ...data});
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Produk berhasil ditambahkan!')),
                      );
                    }

                    if (!mounted) return;
                    Navigator.pop(context);
                  } catch (e) {
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Gagal menyimpan data: $e')),
                    );
                  }
                },
                child: const Text('Simpan'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
