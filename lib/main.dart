import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:pos_system/page/produktgr.dart';
import 'firebase_options.dart';
import 'page/wrapper_page.dart';
import 'page/produk_page.dart';
import 'page/supplier_page.dart';
import 'page/kategori_page.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'POS System',
      debugShowCheckedModeBanner: false,
      home: const WrapperPage(),
      routes: {
        '/produk': (context) => const ProdukPage(),
        '/kategori': (context) => const KategoriPage(),
        '/supplier': (context) => const SupplierPage(),
        '/produk-by-kategori': (context) => const ProdukByKategoriPage(),
      },
    );
  }
}
