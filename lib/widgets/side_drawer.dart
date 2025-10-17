import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:pos_system/history/hstr_kla_prd.dart';
import 'package:pos_system/history/riwayat_so.dart';
import 'package:pos_system/history/riwayat_transaksi.dart';
import 'package:pos_system/page/identystrs_page.dart';
import 'package:pos_system/page/supplier_page.dart';
import 'package:pos_system/page/transaksi_page.dart';
import '../page/kategori_page.dart';
import '../page/produk_page.dart';
import '../page/stock_opname_page.dart';
import 'home_page.dart';

Widget buildDrawer(BuildContext context) {
  return Drawer(
    child: ListView(
      padding: EdgeInsets.zero,
      children: [
        const DrawerHeader(
          decoration: BoxDecoration(color: Color(0xFF1976D2)),
          child: Text(
            'POS Menu',
            style: TextStyle(color: Colors.white, fontSize: 24),
          ),
        ),
        ListTile(
          leading: const Icon(Icons.dashboard),
          title: const Text('Dashboard'),
          onTap: () {
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(builder: (_) => const HomePage()),
            );
          },
        ),
        ExpansionTile(
          leading: const Icon(Icons.folder),
          title: const Text('Master Data'),
          children: [
            ListTile(
              leading: const Icon(Icons.category),
              title: const Text('Kategori'),
              onTap: () {
                Navigator.push(context, MaterialPageRoute(builder: (_) => const KategoriPage()));
              },
            ),
            ListTile(
              leading: const Icon(Icons.shopping_bag),
              title: const Text('Produk'),
              onTap: () {
                Navigator.push(context, MaterialPageRoute(builder: (_) => const ProdukPage()));
              },
            ),
            ListTile(
              leading: const Icon(Icons.local_shipping),
              title: const Text('Supplier'),
              onTap: () {
                Navigator.push(context, MaterialPageRoute(builder: (_) => const SupplierPage()));
              },
            ),
          ],
        ),
        ListTile(
          leading: const Icon(Icons.point_of_sale),
          title: const Text('Kasir/Transaksi'),
          onTap: () {
            Navigator.push(context, MaterialPageRoute(builder: (_) => const TransaksiPage()));
          },
        ),
        ListTile(
          leading: const Icon(Icons.warehouse),
          title: const Text('Stok Opname'),
          onTap: () {
            Navigator.push(context, MaterialPageRoute(builder: (_) => const StockOpnamePage()));
          },
        ),
        ListTile(
          leading: const Icon(Icons.store),
          title: const Text('Toko'),
          onTap: () {
            Navigator.push(context, MaterialPageRoute(builder: (_) => const SiteIdentityPage()));
          },
        ),
        ExpansionTile(
          leading: const Icon(Icons.history),
          title: const Text('History'),
          children: [
            ListTile(
              leading: const Icon(Icons.history),
              title: const Text('History Transaksi'),
              onTap: () {
                Navigator.push(context, MaterialPageRoute(builder: (_) => const RiwayatPage()));
              },
            ),
            ListTile(
              leading: const Icon(Icons.history),
              title: const Text('History Stock Opname'),
              onTap: () {
                Navigator.push(context, MaterialPageRoute(builder: (_) => const RiwayatSoPage()));
              },
            ),
            ListTile(
              leading: const Icon(Icons.history),
              title: const Text('History Kelola Produk'),
              onTap: () {
                Navigator.push(context, MaterialPageRoute(builder: (_) => const RiwayatStokProdukPage()));
              },
            ),
          ],
        ),
        ListTile(
          leading: const Icon(Icons.logout),
          title: const Text('Logout'),
          onTap: () async {
            final confirm = await showDialog<bool>(
              context: context,
              builder: (context) => AlertDialog(
                title: const Text('Konfirmasi Logout'),
                content: const Text('Apakah Anda yakin ingin logout?'),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('Batal'),
                  ),
                  ElevatedButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('Logout'),
                  ),
                ],
              ),
            );
            if (confirm == true) {
              await FirebaseAuth.instance.signOut();
            }
          },
        ),
      ],
    ),
  );
}
