import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:fl_chart/fl_chart.dart';

class DashboardCards extends StatelessWidget {
  const DashboardCards({super.key});

  Future<int> _countDocs(String col) async {
    final snap = await FirebaseFirestore.instance.collection(col).count().get();
    return snap.count ?? 0;
  }

  Future<int> _sumField(String col, String field) async {
    final snap = await FirebaseFirestore.instance.collection(col).get();
    return snap.docs.fold<int>(
      0,
      (t, d) => t + ((d[field] ?? 0) as num).toInt(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final fmtRp = NumberFormat.currency(locale: 'id_ID', symbol: 'Rp', decimalDigits: 0);

    return FutureBuilder<List<int>>(
      future: Future.wait<int>([
        _countDocs('produk'),
        _countDocs('kategori'),
        _sumField('transaksi', 'total'),
        _sumField('pengeluaran', 'total'),
        _countDocs('supplier'),
      ]),
      builder: (context, snap) {
        if (!snap.hasData) {
          return const Padding(
            padding: EdgeInsets.all(32),
            child: Center(child: CircularProgressIndicator()),
          );
        }

        final data = snap.data!;
        final produkCnt = data[0];
        final kategoriCnt = data[1];
        final pemasukan = data[2];
        final pengeluaran = data[3];
        final supplierCnt = data[4];

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                _smallCard(context, Colors.blue, Icons.local_offer, 'Produk', produkCnt, '/produk'),
                _smallCard(context, Colors.green, Icons.list_alt, 'Kategori', kategoriCnt, '/kategori'),
                _smallCard(context, Colors.orange, Icons.local_shipping, 'Supplier', supplierCnt, '/supplier'),
              ].map((card) => SizedBox(width: MediaQuery.of(context).size.width / 2 - 24, child: card)).toList(),
            ),
            const SizedBox(height: 16),
            _wideCard(
              color: Colors.indigo.shade400,
              icon: Icons.attach_money,
              title: 'Total Pemasukan',
              valueText: fmtRp.format(pemasukan),
            ),
            const SizedBox(height: 8),
            _wideCard(
              color: Colors.blueGrey.shade900,
              icon: Icons.money_off,
              title: 'Total Pengeluaran',
              valueText: fmtRp.format(pengeluaran),
            ),
            const SizedBox(height: 16),
            LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxWidth > 600) {
                  return Row(
                    children: const [
                      Expanded(child: SalesAreaChart()),
                      SizedBox(width: 16),
                      Expanded(child: TopCategoryPieChart()),
                    ],
                  );
                } else{
                  return Column(
                    children: const[
                      SalesAreaChart(),
                      SizedBox(height: 16),
                      TopCategoryPieChart(),
                    ],
                  );
                }
              }
            ),
          ],
        );
      },
    );
  }

  Widget _smallCard(BuildContext context, Color color, IconData icon, String title, int value, String route) {
    return InkWell(
      onTap: () => Navigator.pushNamed(context, route),
      child: Card(
        color: color,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Stack(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('$value', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.white)),
                  Text(title, style: const TextStyle(color: Colors.white)),
                ],
              ),
              Positioned(
                right: 0,
                top: 0,
                child: Icon(icon, color: Colors.white.withAlpha(180), size: 30),
              ),
              Positioned(
                bottom: 0,
                right: 0,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: const [
                    Text('More info', style: TextStyle(color: Colors.white, fontSize: 11)),
                    Icon(Icons.arrow_forward_ios, size: 11, color: Colors.white),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _wideCard({required Color color, required IconData icon, required String title, required String valueText}) {
    return Card(
      color: color,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: SizedBox(
        height: 70,
        child: ListTile(
          leading: Icon(icon, color: Colors.white),
          title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
          subtitle: Text(valueText, style: const TextStyle(color: Colors.white, fontSize: 12)),
        ),
      ),
    );
  }
}

class SalesAreaChart extends StatelessWidget {
  const SalesAreaChart({super.key});

  Future<Map<String, double>> _fetchMonthlySales() async {
    final now = DateTime.now();
    final firestore = FirebaseFirestore.instance;
    final data = <String, double>{};

    for (int i = 5; i >= 0; i--) {
      final date = DateTime(now.year, now.month - i, 1);
      final label = DateFormat.MMM().format(date);

      final snapshot = await firestore
          .collection('transaksi')
          .where('tanggal', isGreaterThanOrEqualTo: Timestamp.fromDate(date), isLessThan: Timestamp.fromDate(DateTime(date.year, date.month + 1, 1)))
          .get();

      final total = snapshot.docs.fold<double>(
        0,
        (acc, doc) => acc + ((doc['total'] ?? 0) as num).toDouble(),
      );

      data[label] = total;
    }

    return data;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, double>>(
      future: _fetchMonthlySales(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final data = snapshot.data!;
        final spots = data.entries.toList().asMap().entries.map((e) => FlSpot(e.key.toDouble(), e.value.value,)).toList();

        return Card(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                const Text('Perkembangan Penjualan Bulanan', style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),
                SizedBox(
                  height: 150,
                  child: LineChart(
                    LineChartData(
                      gridData: FlGridData(show: true),
                      titlesData: FlTitlesData(
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            getTitlesWidget: (value, meta) {
                              final index = value.toInt();
                              if (index >= 0 && index < data.length) {
                                return Text(data.keys.elementAt(index), style: const TextStyle(fontSize: 10));
                              }
                              return const Text('');
                            },
                          ),
                        ),
                      ),
                      lineBarsData: [
                        LineChartBarData(
                          spots: spots,
                          isCurved: true,
                          color: Colors.blue,
                          barWidth: 3,
                          dotData: FlDotData(show: true),
                          belowBarData: BarAreaData(
                            show: true,
                            color: Colors.blue.withAlpha((0.7 * 255).round()),
                          ),
                        ),
                      ],
                    ),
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

class TopCategoryPieChart extends StatefulWidget {
  const TopCategoryPieChart({super.key});

  @override
  State<TopCategoryPieChart> createState() => _TopCategoryPieChartState();
}

class _TopCategoryPieChartState extends State<TopCategoryPieChart> {
  Future<Map<String, dynamic>> _fetchCategorySales() async {
    final firestore = FirebaseFirestore.instance;

    final kategoriSnapshot = await firestore.collection('kategori').get();
    final kategoriMap = <String, String>{}; // id => nama
    for (var doc in kategoriSnapshot.docs) {
      kategoriMap[doc.id] = doc['nama'] ?? 'Tanpa Nama';
    }

    final produkSnapshot = await firestore.collection('produk').get();
    final Map<String, int> categorySales = {}; // nama => terjual

    for (var doc in produkSnapshot.docs) {
      final data = doc.data();
      final kategoriId = data['kategori_id'];
      final terjual = data['terjual'] ?? 0;

      if (kategoriId != null && kategoriMap.containsKey(kategoriId)) {
        final kategoriNama = kategoriMap[kategoriId]!;
        categorySales[kategoriNama] = (categorySales[kategoriNama] ?? 0) + (terjual as int);
      }
    }

    return {
      'sales': categorySales,
      'mapping': kategoriMap.map((k, v) => MapEntry(v, k)), // nama => id
    };
  }

  void _navigateToKategoriProduk(String kategoriId) {
    Navigator.pushNamed(
      context,
      '/produk-by-kategori',
      arguments: {'kategori_id': kategoriId},
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: _fetchCategorySales(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final sales = snapshot.data!['sales'] as Map<String, int>;
        final namaToId = snapshot.data!['mapping'] as Map<String, String>;
        final total = sales.values.fold<int>(0, (a, b) => a + b);
        final colorList = Colors.primaries;
        final entries = sales.entries.toList();

        return Card(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                const Text(
                  'Kategori Terlaris',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 200,
                  child: PieChart(
                    PieChartData(
                      centerSpaceRadius: 0,
                      sectionsSpace: 2,
                      sections: List.generate(entries.length, (i) {
                        final entry = entries[i];
                        final percentage = total > 0
                            ? ((entry.value / total) * 100).toStringAsFixed(1)
                            : '0.0';
                        return PieChartSectionData(
                          value: entry.value.toDouble(),
                          title: '$percentage%',
                          color: colorList[i % colorList.length],
                          radius: 50,
                          titleStyle: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        );
                      }),
                     pieTouchData: PieTouchData(
                        touchCallback: (event, response) {
                          if (event is FlTapUpEvent) {
                            if (response == null || response.touchedSection == null) return;

                            final touchedIndex = response.touchedSection!.touchedSectionIndex;
                            if (touchedIndex < 0 || touchedIndex >= entries.length) return;

                            final kategoriNama = entries[touchedIndex].key;
                            final kategoriId = namaToId[kategoriNama];

                            if (kategoriId != null) {
                              _navigateToKategoriProduk(kategoriId);
                            }
                          }
                        },
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 4,
                  children: List.generate(entries.length, (i) {
                    final kategoriNama = entries[i].key;
                    return Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 12,
                          height: 12,
                          color: colorList[i % colorList.length],
                        ),
                        const SizedBox(width: 4),
                        Text(kategoriNama),
                      ],
                    );
                  }),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
