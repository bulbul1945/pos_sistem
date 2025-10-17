// lib/history/riwayat_transaksi.dart
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../page/retur_page.dart';

class RiwayatPage extends StatefulWidget {
  const RiwayatPage({super.key});

  @override
  State<RiwayatPage> createState() => _RiwayatPageState();
}

class _RiwayatPageState extends State<RiwayatPage> {
  int selectedMonth = DateTime.now().month;
  int selectedYear = DateTime.now().year;
  DateTime? selectedDate;
  DateTime? exportStartDate;
  DateTime? exportEndDate;
  bool _isExporting = false;

  final years = List<int>.generate(5, (i) => DateTime.now().year - i);
  final _fmtRp = NumberFormat.currency(locale: 'id_ID', symbol: 'Rp', decimalDigits: 0);

  Future<void> _pickSearchDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: selectedDate ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (picked != null) setState(() => selectedDate = picked);
  }

  Future<void> _pickExportDate({required bool isStart}) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: (isStart ? exportStartDate : exportEndDate) ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (picked != null) {
      setState(() {
        if (isStart) {
          exportStartDate = picked;
          if (exportEndDate != null && exportEndDate!.isBefore(picked)) {
            exportEndDate = picked;
          }
        } else {
          exportEndDate = picked;
          if (exportStartDate != null && picked.isBefore(exportStartDate!)) {
            exportStartDate = picked;
          }
        }
      });
    }
  }

  Query<Map<String, dynamic>> _filteredQuery(CollectionReference<Map<String, dynamic>> col) {
    if (selectedDate != null) {
      final start = DateTime(selectedDate!.year, selectedDate!.month, selectedDate!.day);
      final end = start.add(const Duration(days: 1));

      return col
          .orderBy('tanggal', descending: true)
          .where('tanggal', isGreaterThanOrEqualTo: Timestamp.fromDate(start))
          .where('tanggal', isLessThan: Timestamp.fromDate(end));
    }

    final startBulan = DateTime(selectedYear, selectedMonth, 1);
    final endBulan = DateTime(selectedYear, selectedMonth + 1, 1);

    return col
        .orderBy('tanggal', descending: true)
        .where('tanggal', isGreaterThanOrEqualTo: Timestamp.fromDate(startBulan))
        .where('tanggal', isLessThan: Timestamp.fromDate(endBulan));
  }

  Future<void> _generateAndSharePDF(
    Map<String, dynamic> head,
    List<Map<String, dynamic>> det,
    String trxId,
  ) async {
    final pdf = pw.Document();
    final dateFormat = DateFormat('dd MMM yyyy, HH:mm');

    pdf.addPage(
      pw.Page(
        build: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text('Struk Transaksi', style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(height: 10),
            pw.Text('ID Transaksi : $trxId'),
            pw.Text('Tanggal      : ${dateFormat.format((head['tanggal'] as Timestamp).toDate())}'),
            pw.SizedBox(height: 10),
            pw.Text('Detail Produk:', style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(height: 4),
            ...det.map((d) => pw.Text('${d['nama_produk']} - ${d['jumlah']} x ${_fmtRp.format(d['harga'])} = ${_fmtRp.format(d['subtotal'])}')),
            pw.Divider(),
            if ((head['diskon'] ?? 0) > 0)
              pw.Text('Diskon   : ${_fmtRp.format(head['diskon'])}', style: pw.TextStyle(color: PdfColors.red)),
            pw.Text('Total    : ${_fmtRp.format(head['total'])}'),
            pw.Text('Dibayar  : ${_fmtRp.format(head['uang_diterima'])}'),
            pw.Text('Kembalian: ${_fmtRp.format(head['kembalian'])}'),
          ],
        ),
      ),
    );

    await Printing.sharePdf(
      bytes: await pdf.save(),
      filename: 'laporan_transaksi_${DateFormat('yyyyMMdd_HHmmss').format(DateTime.now())}.pdf',
    );
  }

 Future<void> _exportRiwayatPDF(
  List<QueryDocumentSnapshot<Map<String, dynamic>>> docs, {
  required DateTime start,
  required DateTime end,
}) async {
  // Ambil data toko dari site_identity/main
  final tokoDoc = await FirebaseFirestore.instance
      .collection('site_identity')
      .doc('main')
      .get();
  final toko = tokoDoc.data() ?? {};

  final namaToko = toko['nama'] ?? 'Nama Toko';
  final alamatToko = toko['alamat'] ?? 'Alamat belum diatur';
  final nomorHp = toko['nomor_hp'] ?? '-';

  final pdf = pw.Document();
  final dateFormat = DateFormat('dd MMM yyyy');
  final currencyFormat = NumberFormat.currency(locale: 'id_ID', symbol: 'Rp', decimalDigits: 0);

  pdf.addPage(
    pw.MultiPage(
      build: (context) => [
        // Header laporan: nama toko, alamat, nomor HP, judul, periode
        pw.Center(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              pw.Text(
                namaToko,
                style: pw.TextStyle(
                  fontSize: 20,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.blue,
                ),
              ),
              pw.Text(
                alamatToko.toUpperCase(),
                textAlign: pw.TextAlign.center,
                style: pw.TextStyle(fontSize: 10),
              ),
              pw.Text(
                'Phone: $nomorHp',
                textAlign: pw.TextAlign.center,
                style: pw.TextStyle(fontSize: 10),
              ),
              pw.SizedBox(height: 10),
              pw.Text(
                'LAPORAN TRANSAKSI',
                style: pw.TextStyle(
                  fontSize: 16,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.Text(
                'Periode: ${dateFormat.format(start)} - ${dateFormat.format(end)}',
                style: pw.TextStyle(fontSize: 10),
              ),
              pw.SizedBox(height: 12),
            ],
          ),
        ),
        // Tabel laporan transaksi
        pw.TableHelper.fromTextArray(
          headers: ['Tanggal', 'Total', 'Diskon', 'Dibayar', 'Kembalian'],
          headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold),
          headerDecoration: pw.BoxDecoration(color: PdfColors.grey300),
          cellAlignment: pw.Alignment.centerLeft,
          columnWidths: {
            0: const pw.FixedColumnWidth(120),
            1: const pw.FixedColumnWidth(80),
            2: const pw.FixedColumnWidth(80),
            3: const pw.FixedColumnWidth(80),
            4: const pw.FixedColumnWidth(80),
          },
          data: docs.map((doc) {
            final data = doc.data();
            final tanggal = (data['tanggal'] as Timestamp).toDate();
            final total = data['total'] ?? 0;
            final diskon = data['diskon'] ?? 0;
            final dibayar = data['uang_diterima'] ?? 0;
            final kembalian = data['kembalian'] ?? 0;
            
            return [
              DateFormat('dd MMM yyyy, HH:mm').format(tanggal),
              currencyFormat.format(total),
              currencyFormat.format(diskon),
              currencyFormat.format(dibayar),
              currencyFormat.format(kembalian),
            ];
          }).toList(),
        ),
        if (docs.isEmpty)
          pw.Padding(
            padding: const pw.EdgeInsets.only(top: 20),
            child: pw.Text('Tidak ada transaksi dalam periode ini.'),
          ),
      ],
    ),
  );

  await Printing.sharePdf(
    bytes: await pdf.save(),
    filename: 'laporan_transaksi_${DateFormat('yyyyMMdd_HHmmss').format(DateTime.now())}.pdf',
  );
}


  @override
  Widget build(BuildContext context) {
    final trxCol = FirebaseFirestore.instance.collection('transaksi');

    return Scaffold(
      appBar: AppBar(title: const Text('Riwayat Transaksi')),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Cari Riwayat Transaksi',
                  style: TextStyle(color: Colors.grey, fontSize: 16, fontWeight: FontWeight.w500),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButton<int>(
                        value: selectedMonth,
                        isExpanded: true,
                        items: List.generate(
                          12,
                          (i) => DropdownMenuItem(
                            value: i + 1,
                            child: Text(DateFormat.MMMM().format(DateTime(0, i + 1))),
                          ),
                        ),
                        onChanged: selectedDate != null ? null : (v) => setState(() => selectedMonth = v!),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: DropdownButton<int>(
                        value: selectedYear,
                        isExpanded: true,
                        items: years.map((y) => DropdownMenuItem(value: y, child: Text('$y'))).toList(),
                        onChanged: selectedDate != null ? null : (v) => setState(() => selectedYear = v!),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    ElevatedButton.icon(
                      onPressed: _pickSearchDate,
                      icon: const Icon(Icons.calendar_today),
                      label: Text(selectedDate == null
                          ? 'Pilih Tanggal'
                          : DateFormat('dd MMM yyyy').format(selectedDate!)),
                    ),
                    const SizedBox(width: 8),
                    if (selectedDate != null)
                      TextButton.icon(
                        onPressed: () => setState(() => selectedDate = null),
                        icon: const Icon(Icons.clear),
                        label: const Text('Reset'),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                const Divider(),
                const Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: Text('Export Laporan', style: TextStyle(color: Colors.grey)),
                ),
                Row(
                  children: [
                    ElevatedButton.icon(
                      onPressed: () => _pickExportDate(isStart: true),
                      icon: const Icon(Icons.date_range),
                      label: Text(exportStartDate == null
                          ? 'Dari Tanggal'
                          : DateFormat('dd MMM yyyy').format(exportStartDate!)),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton.icon(
                      onPressed: () => _pickExportDate(isStart: false),
                      icon: const Icon(Icons.date_range),
                      label: Text(exportEndDate == null
                          ? 'Sampai Tanggal'
                          : DateFormat('dd MMM yyyy').format(exportEndDate!)),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    ElevatedButton.icon(
                      icon: const Icon(Icons.picture_as_pdf),
                      label: Text(_isExporting ? 'Memproses...' : 'Export PDF'),
                      onPressed: (exportStartDate != null && exportEndDate != null && !_isExporting)
                          ? () async {
                              setState(() => _isExporting = true);
                              try {
                                final start = DateTime(exportStartDate!.year, exportStartDate!.month, exportStartDate!.day);
                                final end = DateTime(exportEndDate!.year, exportEndDate!.month, exportEndDate!.day, 23, 59, 59);
                                final snap = await trxCol
                                    .where('tanggal', isGreaterThanOrEqualTo: Timestamp.fromDate(start))
                                    .where('tanggal', isLessThanOrEqualTo: Timestamp.fromDate(end))
                                    .orderBy('tanggal', descending: true)
                                    .get();
                                await _exportRiwayatPDF(
                                  snap.docs.cast<QueryDocumentSnapshot<Map<String, dynamic>>>(),
                                  start: start,
                                  end: end,
                                );
                              } finally {
                                if (mounted) setState(() => _isExporting = false);
                              }
                            }
                          : null,
                    ),
                    const SizedBox(width: 8),
                    if (exportStartDate != null || exportEndDate != null)
                      TextButton.icon(
                        onPressed: () => setState(() {
                          exportStartDate = null;
                          exportEndDate = null;
                        }),
                        icon: const Icon(Icons.clear),
                        label: const Text('Reset Export'),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const Divider(),

          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: _filteredQuery(trxCol).snapshots(),
              builder: (_, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (!snap.hasData || snap.data!.docs.isEmpty) {
                  return const Center(child: Text('Tidak ada transaksi.'));
                }

                final trxList = snap.data!.docs;
                return ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: trxList.length,
                  itemBuilder: (_, i) {
                    final trx = trxList[i];
                    final data = trx.data() as Map<String, dynamic>;
                    final tgl = (data['tanggal'] as Timestamp).toDate();
                    final tglStr = DateFormat('dd MMM yyyy HH:mm').format(tgl);
                    final nominalDiskon = data.containsKey('diskon')
                        ? (data['diskon'] ?? 0)
                        : ((data['subtotal'] ?? 0) * (data['diskon_persen'] ?? 0) / 100).round();

                    return Card(
                      margin: const EdgeInsets.only(bottom: 16),
                      child: ExpansionTile(
                        title: Text('Transaksi #${trx.id.substring(0, 6).toUpperCase()}'),
                        subtitle: Text(tglStr),
                        children: [
                          FutureBuilder<QuerySnapshot>(
                            future: trx.reference.collection('detail').get(),
                            builder: (_, detSnap) {
                              if (!detSnap.hasData) {
                                return const Padding(
                                  padding: EdgeInsets.all(16),
                                  child: CircularProgressIndicator(),
                                );
                              }
                              final details = detSnap.data!.docs;
                              final detailItems = details.map((d) => d.data() as Map<String, dynamic>).toList();
                              return Column(
                                children: [
                                  ...details.map((d) {
                                    final m = d.data() as Map<String, dynamic>;
                                    return ListTile(
                                      title: Text(m['nama_produk']),
                                      subtitle: Text(
                                        '${m['jumlah']} × ${_fmtRp.format(m['harga'])} = ${_fmtRp.format(m['subtotal'])}',
                                      ),
                                    );
                                  }),
                                  const Divider(),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        if (nominalDiskon > 0)
                                          Text('Diskon       : ${_fmtRp.format(nominalDiskon)}',
                                              style: const TextStyle(color: Colors.red)),
                                        Text('Total        : ${_fmtRp.format(data['total'])}'),
                                        Text('Uang Diterima: ${_fmtRp.format(data['uang_diterima'])}'),
                                        Text('Kembalian    : ${_fmtRp.format(data['kembalian'])}'),
                                      ],
                                    ),
                                  ),
                                  Align(
                                    alignment: Alignment.centerRight,
                                    child: TextButton.icon(
                                      icon: const Icon(Icons.picture_as_pdf),
                                      label: const Text('Cetak PDF'),
                                      onPressed: () => _generateAndSharePDF(
                                        {...data, 'diskon': nominalDiskon},
                                        detailItems,
                                        trx.id,
                                      ),
                                    ),
                                  ),
                                  TextButton.icon(
                                    icon: const Icon(Icons.undo, color: Colors.orange),
                                    label: const Text('Retur'),
                                    onPressed: () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => ReturPage(trxId: trx.id, detailItems: detailItems),
                                        ),
                                      );
                                    },
                                  ),
                                ],
                              );
                            },
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}