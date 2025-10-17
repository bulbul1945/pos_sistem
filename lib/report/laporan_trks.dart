import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

class LaporanTransaksiPage extends StatefulWidget {
  const LaporanTransaksiPage({super.key});

  @override
  State<LaporanTransaksiPage> createState() => _LaporanTransaksiPageState();
}

class _LaporanTransaksiPageState extends State<LaporanTransaksiPage> {
  int selectedMonth = DateTime.now().month;
  int selectedYear = DateTime.now().year;

  final _fmtRp = NumberFormat.currency(locale: 'id_ID', symbol: 'Rp', decimalDigits: 0);
  final years = List<int>.generate(10, (i) => DateTime.now().year - i);

  num _asNum(dynamic v) {
    if (v == null) return 0;
    if (v is num) return v;
    return num.tryParse(v.toString()) ?? 0;
  }

  Future<void> _generateLaporanPDF(List<QueryDocumentSnapshot<Map<String, dynamic>>> docs) async {
    final pdf = pw.Document();
    num totalPendapatan = 0;

    final rows = <pw.TableRow>[
      pw.TableRow(
        decoration: pw.BoxDecoration(color: PdfColors.grey300),
        children: [
          pw.Text('Tanggal', style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
          pw.Text('Subtotal'),
          pw.Text('Diskon'),
          pw.Text('Total'),
        ],
      )
    ];

    for (var doc in docs) {
      final data = doc.data();
      final subtotal = _asNum(data['subtotal']);
      final diskon = _asNum(data['diskon'] ?? (subtotal * _asNum(data['diskon_persen']) / 100));
      final total = subtotal - diskon;
      totalPendapatan += total;

      final tanggal = (data['tanggal'] as Timestamp?)?.toDate() ?? DateTime.now();

      rows.add(
        pw.TableRow(children: [
          pw.Text(DateFormat('dd/MM/yyyy').format(tanggal)),
          pw.Text(_fmtRp.format(subtotal)),
          pw.Text(_fmtRp.format(diskon)),
          pw.Text(_fmtRp.format(total)),
        ]),
      );
    }

    pdf.addPage(
      pw.Page(
        build: (_) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text('LAPORAN TRANSAKSI BULANAN',
                style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(height: 10),
            pw.Text('Periode: ${DateFormat.MMMM('id_ID').format(DateTime(0, selectedMonth))} $selectedYear'),
            pw.SizedBox(height: 10),
            pw.Text('Jumlah Transaksi: ${docs.length}'),
            pw.Text('Total Pendapatan: ${_fmtRp.format(totalPendapatan)}'),
            pw.SizedBox(height: 20),
            pw.Table(
              border: pw.TableBorder.all(),
              defaultVerticalAlignment: pw.TableCellVerticalAlignment.middle,
              children: rows,
            ),
          ],
        ),
      ),
    );

    final filename = 'Laporan_Transaksi_${selectedYear}_${selectedMonth.toString().padLeft(2, '0')}.pdf';
    await Printing.sharePdf(bytes: await pdf.save(), filename: filename);
  }

  @override
  Widget build(BuildContext context) {
    final start = DateTime(selectedYear, selectedMonth, 1);
    final end = DateTime(selectedMonth == 12 ? selectedYear + 1 : selectedYear, (selectedMonth % 12) + 1, 1);

    return Scaffold(
      appBar: AppBar(title: const Text('Laporan Transaksi')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Expanded(
                child: DropdownButton<int>(
                  value: selectedMonth,
                  isExpanded: true,
                  items: List.generate(
                    12,
                    (i) => DropdownMenuItem(
                      value: i + 1,
                      child: Text(DateFormat.MMMM('id_ID').format(DateTime(0, i + 1))),
                    ),
                  ),
                  onChanged: (v) => setState(() => selectedMonth = v!),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DropdownButton<int>(
                  value: selectedYear,
                  isExpanded: true,
                  items: years.map((y) => DropdownMenuItem(value: y, child: Text('$y'))).toList(),
                  onChanged: (v) => setState(() => selectedYear = v!),
                ),
              ),
            ]),
            const SizedBox(height: 16),
            StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: FirebaseFirestore.instance
                  .collection('transaksi')
                  .where('tanggal', isGreaterThanOrEqualTo: start)
                  .where('tanggal', isLessThan: end)
                  .snapshots(),
              builder: (_, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (!snap.hasData || snap.data!.docs.isEmpty) {
                  return const Text('Tidak ada transaksi pada periode ini.');
                }
                final docs = snap.data!.docs;
                num total = 0;
                for (var d in docs) {
                  final data = d.data();
                  final subtotal = _asNum(data['subtotal']);
                  final diskon = _asNum(data['diskon'] ?? (subtotal * _asNum(data['diskon_persen']) / 100));
                  total += subtotal - diskon;
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Jumlah Transaksi: ${docs.length}'),
                    Text('Total Pendapatan: ${_fmtRp.format(total)}'),
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      icon: const Icon(Icons.picture_as_pdf),
                      label: const Text('Export PDF'),
                      onPressed: () => _generateLaporanPDF(docs),
                    )
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
