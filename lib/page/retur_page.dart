import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

class ReturPage extends StatefulWidget {
  final String trxId;
  final List<Map<String, dynamic>> detailItems;

  const ReturPage({
    super.key,
    required this.trxId,
    required this.detailItems,
  });

  @override
  State<ReturPage> createState() => _ReturPageState();
}

class _ReturPageState extends State<ReturPage> {
  final Map<String, int> _jumlahRetur = {};
  final _formatter = NumberFormat.currency(locale: 'id_ID', symbol: 'Rp', decimalDigits: 0);

  Future<void> _simpanRetur() async {
    final db = FirebaseFirestore.instance;
    final batch = db.batch();
    final now = DateTime.now();

    final returRef = db
        .collection('transaksi')
        .doc(widget.trxId)
        .collection('retur')
        .doc();

    final itemsRetur = widget.detailItems
        .where((item) => (_jumlahRetur[item['produk_id']] ?? 0) > 0)
        .map((item) {
          final jumlah = _jumlahRetur[item['produk_id']]!;
          return {
            'produk_id': item['produk_id'],
            'nama_produk': item['nama_produk'],
            'jumlah': jumlah,
            'harga': item['harga'],
            'subtotal': jumlah * item['harga'],
          };
        }).toList();

    if (itemsRetur.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tidak ada item yang diretur.')),
      );
      return;
    }

    final totalRetur = itemsRetur.fold<int>(
      0,
      (a, b) => a + ((b['subtotal'] ?? 0) as num).toInt(),
    );

    batch.set(returRef, {
      'tanggal': now,
      'total': totalRetur,
      'items': itemsRetur,
    });

    for (final item in itemsRetur) {
      final produkRef = db.collection('produk').doc(item['produk_id']);
      batch.update(produkRef, {
        'stok': FieldValue.increment(item['jumlah']),
      });
    }

    await batch.commit();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Retur berhasil disimpan.')),
    );

    Navigator.pop(context);
  }

  int _hitungTotalRetur() {
    return widget.detailItems.fold<int>(0, (total, item) {
      final qty = _jumlahRetur[item['produk_id']] ?? 0;
      final harga = item['harga'] ?? 0;
      return total + (qty * harga).toInt();
    });
  }

  @override
  Widget build(BuildContext context) {
    final totalRetur = _hitungTotalRetur();

    return Scaffold(
      appBar: AppBar(title: const Text('Retur Penjualan')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ...widget.detailItems.map((item) {
            final maxQty = item['jumlah'];
            return ListTile(
              title: Text(item['nama_produk']),
              subtitle: Text('Qty: $maxQty × ${_formatter.format(item['harga'])}'),
              trailing: SizedBox(
                width: 100,
                child: TextFormField(
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Retur'),
                  onChanged: (val) {
                    final qty = int.tryParse(val) ?? 0;
                    if (qty >= 0 && qty <= maxQty) {
                      setState(() {
                        _jumlahRetur[item['produk_id']] = qty;
                      });
                    }
                  },
                ),
              ),
            );
          }),
          const SizedBox(height: 20),
          Text(
            'Total Retur: ${_formatter.format(totalRetur)}',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            onPressed: _simpanRetur,
            icon: const Icon(Icons.save),
            label: const Text('Simpan Retur'),
          ),
        ],
      ),
    );
  }
}
