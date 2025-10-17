import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class KategoriForm extends StatefulWidget {
  final String? id;
  final String? initialNama;

  const KategoriForm({super.key, this.id, this.initialNama});

  @override
  State<KategoriForm> createState() => _KategoriFormState();
}

class _KategoriFormState extends State<KategoriForm> {
  final _formKey = GlobalKey<FormState>();
  final _namaController = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (widget.initialNama != null) {
      _namaController.text = widget.initialNama!;
    }
  }

  Future<void> _tambahKategoriBaru(String nama) async {
    final kategoriRef = FirebaseFirestore.instance.collection('kategori');
    final snapshot = await kategoriRef.get();

    final existingIds = snapshot.docs.map((doc) => doc.id).toSet();
    int index = 1;
    String newId;

    do {
      newId = 'KAT${index.toString().padLeft(2, '0')}';
      index++;
    } while (existingIds.contains(newId));

    await kategoriRef.doc(newId).set({
      'id': newId,
      'nama': nama,
    });
  }

  Future<void> _updateKategori(String id, String nama) async {
    final kategoriRef = FirebaseFirestore.instance.collection('kategori');
    await kategoriRef.doc(id).update({
      'nama': nama,
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.id == null ? 'Tambah Kategori' : 'Edit Kategori'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              TextFormField(
                controller: _namaController,
                decoration: const InputDecoration(labelText: 'Nama Kategori'),
                validator: (val) =>
                    val == null || val.isEmpty ? 'Wajib diisi' : null,
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: () async {
                  if (!_formKey.currentState!.validate()) return;
                  final nama = _namaController.text.trim();

                  if (widget.id == null) {
                    await _tambahKategoriBaru(nama);
                  } else {
                    await _updateKategori(widget.id!, nama);
                  }

                  if (!mounted) return;
                  Navigator.of(context).pop();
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
