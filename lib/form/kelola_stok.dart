import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:firebase_auth/firebase_auth.dart';

class KelolaStokDialog extends StatefulWidget {
  final String produkId;
  final Map<String, dynamic> produkData;

  const KelolaStokDialog({super.key, required this.produkId, required this.produkData});

  @override
  State<KelolaStokDialog> createState() => _KelolaStokDialogState();
}

class _KelolaStokDialogState extends State<KelolaStokDialog> {
  final _formKey = GlobalKey<FormState>();
  String jenis = 'masuk';
  int jumlah = 0;
  String sumber = '';
  int hargaBeli = 0;
  DateTime tanggal = DateTime.now();

  @override
  Widget build(BuildContext context) {
    final namaProduk = widget.produkData['nama_produk'] ?? '(Tanpa Nama)';

    return AlertDialog(
      title: Text('Kelola Stok - $namaProduk'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DropdownButtonFormField<String>(
                value: jenis,
                items: const [
                  DropdownMenuItem(value: 'masuk', child: Text('Masuk')),
                  DropdownMenuItem(value: 'keluar', child: Text('Keluar')),
                ],
                onChanged: (val) => setState(() => jenis = val!),
                decoration: const InputDecoration(labelText: 'Jenis Stok'),
              ),
              TextFormField(
                decoration: const InputDecoration(labelText: 'Jumlah'),
                keyboardType: TextInputType.number,
                validator: (val) => val == null || val.isEmpty ? 'Wajib diisi' : null,
                onChanged: (val) => jumlah = int.tryParse(val) ?? 0,
              ),
              if (jenis == 'masuk')
                TextFormField(
                  decoration: const InputDecoration(labelText: 'Harga Beli per unit'),
                  keyboardType: TextInputType.number,
                  onChanged: (val) => hargaBeli = int.tryParse(val) ?? 0,
                ),
              TextFormField(
                decoration: const InputDecoration(labelText: 'Sumber Pembelian'),
                onChanged: (val) => sumber = val,
              ),
              const SizedBox(height: 10),
              Text('Tanggal: ${DateFormat('dd/MM/yyyy').format(tanggal)}'),
              TextButton(
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: tanggal,
                    firstDate: DateTime(2000),
                    lastDate: DateTime(2100),
                  );
                  if (picked != null) setState(() => tanggal = picked);
                },
                child: const Text('Pilih Tanggal'),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        ElevatedButton(
          onPressed: () async {
            if (!_formKey.currentState!.validate()) return;

            final firestore = FirebaseFirestore.instance;
            final stokChange = jenis == 'masuk' ? jumlah : -jumlah;
            final currentStok = widget.produkData['stok'] ?? 0;

            if (jenis == 'keluar' && jumlah > currentStok) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Stok tidak cukup')),
              );
              return;
            }

            try {
              await firestore.collection('produk_stok_log').add({
                'produk_id': widget.produkId,
                'jenis': jenis,
                'jumlah': jumlah,
                'sumber': sumber,
                'tanggal': tanggal,
                'hargaBeli': hargaBeli,
                'created_at': DateTime.now(),
                'uid': FirebaseAuth.instance.currentUser?.uid,
              });

              await firestore.collection('produk').doc(widget.produkId).update({
                'stok': FieldValue.increment(stokChange),
              });

              if (jenis == 'masuk') {
                final total = jumlah * hargaBeli;
                await firestore.collection('pengeluaran').add({
                  'produk_id': widget.produkId,
                  'nama_produk': widget.produkData['nama_produk'] ?? '',
                  'jumlah': jumlah,
                  'hargaBeli': hargaBeli,
                  'total': total,
                  'tanggal': tanggal,
                  'sumber': sumber,
                  'tipe': 'stok_masuk',
                  'created_at': DateTime.now(),
                  'uid': FirebaseAuth.instance.currentUser?.uid,
                });
              }

              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Stok berhasil diperbarui')),
              );
              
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
    );
  }
}
