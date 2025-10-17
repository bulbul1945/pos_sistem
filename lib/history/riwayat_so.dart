import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:pdf/pdf.dart';
import 'package:firebase_auth/firebase_auth.dart';

class RiwayatSoPage extends StatefulWidget {
  const RiwayatSoPage({super.key});

  @override
  State<RiwayatSoPage> createState() => _RiwayatSoPageState();
}

class _RiwayatSoPageState extends State<RiwayatSoPage> {
  DateTime? startDate;
  DateTime? endDate;

  Future<void> _selectDateRange(BuildContext context) async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 5),
      lastDate: DateTime(now.year + 1),
      initialDateRange: startDate != null && endDate != null
          ? DateTimeRange(start: startDate!, end: endDate!)
          : null,
    );

    if (picked != null) {
      setState(() {
        startDate = picked.start;
        endDate = picked.end;
      });
    }
  }

  Future<void> _exportAndSync(BuildContext context, List<QueryDocumentSnapshot> docs) async {
  final fmtRp = NumberFormat.currency(locale: 'id', symbol: 'Rp', decimalDigits: 0);

  final filteredDocs = docs.where((doc) {
    final tgl = (doc['tanggal'] as Timestamp).toDate();
    if (startDate != null && tgl.isBefore(startDate!)) return false;
    if (endDate != null && tgl.isAfter(endDate!)) return false;
    return true;
  }).toList();

  if (filteredDocs.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Tidak ada data dalam periode yang dipilih')),
    );
    return;
  }

  final siteDoc = await FirebaseFirestore.instance
      .collection('site_identity')
      .doc('main')
      .get();

  final namaToko = siteDoc.data()?['nama']?.toString().replaceAll(' ', '_') ?? 'Toko';
  final namaTokoDisplay = siteDoc.data()?['nama']?.toString() ?? 'Toko';
  final alamatToko = siteDoc.data()?['alamat']?.toString() ?? '-';
  final nomorHp = siteDoc.data()?['nomor_hp']?.toString() ?? '-';

  final ok = await showDialog<bool>(
    context: context,
    builder: (_) => AlertDialog(
      title: const Text('Export PDF & Update Stok'),
      content: Text(
        'Lanjutkan export PDF dan update stok produk dari periode '
        '${DateFormat('dd MMM yyyy').format(startDate!)} hingga ${DateFormat('dd MMM yyyy').format(endDate!)}?'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
        ElevatedButton(onPressed: () => Navigator.pop(context, true), child: const Text('Lanjut')),
      ],
    ),
  );
  if (ok != true) return;

  final pdf = pw.Document();
    final refCode = 'SO${DateTime.now().millisecondsSinceEpoch}';

  int totalSelisihRp = 0;
  int totalSelisihQty = 0;
  int lebih = 0;
  int kurang = 0;
  final List<Map<String, dynamic>> dataProduk = [];

  for (final doc in filteredDocs) {
    final data = doc.data() as Map<String, dynamic>;
    final produkId = data['produk_id'];
    final stokFisikRaw = data['stok_fisik'];
    final selisih = (data['selisih'] ?? 0) as int;

    totalSelisihRp += (data['selisih_rp'] ?? 0) as int;
    totalSelisihQty += selisih;
    if (selisih > 0) lebih++;
    if (selisih < 0) kurang++;

    dataProduk.add({
      'produk_id': data['produk_id'],
      'nama_produk': data['nama_produk'],
      'stok_sistem': data['stok_sistem'],
      'stok_fisik': data['stok_fisik'],
      'selisih': data['selisih'],
      'selisih_rp': data['selisih_rp'],
    });

    if (produkId != null && stokFisikRaw != null) {
      final stokFisik = stokFisikRaw is int
          ? stokFisikRaw
          : int.tryParse(stokFisikRaw.toString());
      if (stokFisik != null) {
        final ref = FirebaseFirestore.instance.collection('produk').doc(produkId);
        FirebaseFirestore.instance.runTransaction((transaction) async {
          transaction.update(ref, {'stok': stokFisik});
        });
      }
    }
  }


pdf.addPage(
  pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    build: (ctx) => [
      pw.Text(namaTokoDisplay, style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
      pw.Text(alamatToko, style: pw.TextStyle(fontSize: 10)),
      pw.Text('Phone: $nomorHp', style: pw.TextStyle(fontSize: 10)),
      pw.SizedBox(height: 12),
      pw.Text('Laporan Stock Opname', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
      pw.SizedBox(height: 6),
      pw.Text('Periode: ${DateFormat('dd MMM yyyy').format(startDate!)} - ${DateFormat('dd MMM yyyy').format(endDate!)}'),
      pw.Text('Ref: $refCode'),
      pw.SizedBox(height: 12),

      /// === TABEL DATA ===
      pw.Table(
        border: pw.TableBorder.all(width: 0.5),
        columnWidths: {
          0: const pw.FixedColumnWidth(20),   // No
          1: const pw.FlexColumnWidth(3),     // Nama Produk
          2: const pw.FlexColumnWidth(1.5),   // Harga
          3: const pw.FlexColumnWidth(1.2),   // Stok Sistem
          4: const pw.FlexColumnWidth(1.2),   // Stok Fisik
          5: const pw.FlexColumnWidth(1.2),   // Selisih Qty
          6: const pw.FlexColumnWidth(1.7),   // Selisih Rp
        },
        children: [
          /// HEADER
          pw.TableRow(
            decoration: const pw.BoxDecoration(color: PdfColors.grey300),
            children: [
              for (final h in ['No', 'Nama Produk', 'Harga', 'Stok Sistem', 'Stok Fisik', 'Selisih Qty', 'Selisih Rp'])
                pw.Padding(
                  padding: const pw.EdgeInsets.all(4),
                  child: pw.Text(h, style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold)),
                ),
            ],
          ),

          /// ISI TABEL
          ...List.generate(filteredDocs.length, (index) {
            final d = filteredDocs[index].data() as Map<String, dynamic>;
            final harga = d['harga'] ?? 0;
            final stokSistem = d['stok_sistem'] ?? 0;
            final stokFisik = d['stok_fisik'] ?? 0;
            final selisihQty = d['selisih'] ?? 0;
            final selisihRp = d['selisih_rp'] ?? 0;

            final row = [
              '${index + 1}',
              '${d['nama_produk'] ?? '-'}',
              fmtRp.format(harga),
              '$stokSistem',
              '$stokFisik',
              '$selisihQty',
              fmtRp.format(selisihRp),
            ];

            return pw.TableRow(
              children: row.map((cell) => pw.Padding(
                padding: const pw.EdgeInsets.all(3),
                child: pw.Text(cell, style: const pw.TextStyle(fontSize: 8)),
              )).toList(),
            );
          }),
        ],
      ),

      pw.SizedBox(height: 12),
      pw.Text('Total Selisih Qty: $totalSelisihQty'),
      pw.Text('Total Selisih Rp: ${fmtRp.format(totalSelisihRp)}'),
      pw.SizedBox(height: 24),
      pw.Text('Lebih: $lebih | Kurang: $kurang'),
      pw.SizedBox(height: 24),
      pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Column(children: [
            pw.Text('Disetujui'),
            pw.SizedBox(height: 40),
            pw.Text('Pemilik'),
          ]),
          pw.Column(children: [
            pw.Text('Diketahui'),
            pw.SizedBox(height: 40),
            pw.Text('Kepala Toko'),
          ]),
        ],
      ),
    ],
  ),
);


  await Printing.sharePdf(bytes: await pdf.save(), filename: 'laporan_so_${namaToko}_$refCode.pdf');

  final uid = FirebaseAuth.instance.currentUser?.uid;
  await FirebaseFirestore.instance.collection('riwayat_export_so').add({
    'timestamp': Timestamp.now(),
    'start_date': Timestamp.fromDate(startDate!),
    'end_date': Timestamp.fromDate(endDate!),
    'jumlah_produk': dataProduk.length,
    'total_selisih_rp': totalSelisihRp,
    'total_selisih_qty': totalSelisihQty,
    'data_produk': dataProduk,
    'uid': uid,
    'ref': refCode,
    'nama_toko': namaTokoDisplay,
  });

  final deleteBatch = FirebaseFirestore.instance.batch();
  for (final doc in docs) {
    deleteBatch.delete(doc.reference);
  }
  await deleteBatch.commit();

  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Export berhasil & stok produk diperbarui')),
    );
  }
}


  @override
  Widget build(BuildContext context) {
    final formatter = DateFormat('dd MMM yyyy HH:mm');
    final soRef = FirebaseFirestore.instance
        .collection('stock_opname')
        .orderBy('tanggal', descending: true);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Riwayat Stock Opname'),
        actions: [
          IconButton(
            icon: const Icon(Icons.date_range),
            tooltip: 'Pilih Periode',
            onPressed: () => _selectDateRange(context),
          ),
          StreamBuilder<QuerySnapshot>(
            stream: soRef.snapshots(),
            builder: (context, snapshot) {
              final docs = snapshot.data?.docs ?? [];
              return IconButton(
                icon: const Icon(Icons.picture_as_pdf),
                tooltip: 'Export PDF & Sync',
                onPressed: (docs.isEmpty || startDate == null || endDate == null)
                    ? null
                    : () => _exportAndSync(context, docs),
              );
            },
          ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: soRef.snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(child: Text('Belum Ada Data Opname'));
          }

          final data = snapshot.data!.docs;

          return ListView.builder(
            itemCount: data.length,
            itemBuilder: (_, i) {
              final d = data[i].data() as Map<String, dynamic>;
              final tgl = (d['tanggal'] as Timestamp).toDate();

              if (startDate != null && tgl.isBefore(startDate!)) return const SizedBox.shrink();
              if (endDate != null && tgl.isAfter(endDate!)) return const SizedBox.shrink();

              return ListTile(
                title: Text(d['nama_produk'] ?? '_'),
                subtitle: Text(
                  'Kategori: ${d['kategori'] ?? '_'}\n'
                  'Sistem: ${d['stok_sistem']} | Fisik: ${d['stok_fisik']}\n'
                  'Selisih: ${d['selisih']} | ${formatter.format(tgl)}',
                ),
                trailing: Text(
                  NumberFormat.currency(locale: 'id', symbol: 'Rp', decimalDigits: 0)
                      .format(d['selisih_rp'] ?? 0),
                  style: TextStyle(
                    color: (d['selisih_rp'] ?? 0) < 0 ? Colors.red : Colors.green,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
