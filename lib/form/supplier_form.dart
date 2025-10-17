import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class SupplierForm extends StatefulWidget {
  final String? id;
  final Map<String, dynamic>? initialData;

  const SupplierForm({super.key, this.id, this.initialData});

  @override
  State<SupplierForm> createState() => _SupplierFormState();
}

class _SupplierFormState extends State<SupplierForm> {
  final _formKey = GlobalKey<FormState>();
  final _namaController = TextEditingController();
  final _alamatController = TextEditingController();
  final _teleponController = TextEditingController();
  final _emailController = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (widget.initialData != null) {
      _namaController.text = widget.initialData!['nama'] ?? '';
      _alamatController.text = widget.initialData!['alamat'] ?? '';
      _teleponController.text = widget.initialData!['telepon'] ?? '';
      _emailController.text = widget.initialData!['email'] ?? '';
    }
  }

  @override
  void dispose() {
    _namaController.dispose();
    _alamatController.dispose();
    _teleponController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.id != null;
    final supplierRef = FirebaseFirestore.instance.collection('supplier');

    return Scaffold(
      appBar: AppBar(title: Text(isEdit ? 'Edit Supplier' : 'Tambah Supplier')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: ListView(
            children: [
              TextFormField(
                controller: _namaController,
                decoration: const InputDecoration(labelText: 'Nama Supplier'),
                validator: (v) => v == null || v.isEmpty ? 'Nama wajib diisi' : null,
              ),
              TextFormField(
                controller: _alamatController,
                decoration: const InputDecoration(labelText: 'Alamat'),
              ),
              TextFormField(
                controller: _teleponController,
                decoration: const InputDecoration(labelText: 'No. Telepon'),
              ),
              TextFormField(
                controller: _emailController,
                decoration: const InputDecoration(labelText: 'Email'),
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: () async {
                  if (!_formKey.currentState!.validate()) return;

                  final data = {
                    'nama': _namaController.text.trim(),
                    'alamat': _alamatController.text.trim(),
                    'telepon': _teleponController.text.trim(),
                    'email': _emailController.text.trim(),
                  };

                  try {
                    if (isEdit) {
                      await supplierRef.doc(widget.id).update(data);
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Supplier diperbarui')),
                      );
                    } else {
                      await supplierRef.add(data);
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Supplier ditambahkan')),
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
