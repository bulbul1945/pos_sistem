import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:logger/logger.dart';
import '../widgets/main_layout.dart';
import '../widgets/side_drawer.dart'; 

class SiteIdentityPage extends StatefulWidget {
  const SiteIdentityPage({super.key});

  @override
  State<SiteIdentityPage> createState() => _SiteIdentityPageState();
}

class _SiteIdentityPageState extends State<SiteIdentityPage> {
  final _namaController = TextEditingController();
  final _nomorHpController = TextEditingController();
  final _alamatController = TextEditingController();
  final Logger logger = Logger();

  bool _isLoading = true;

  Future<void> _muatData() async {
    try {
      final doc = await FirebaseFirestore.instance.collection('site_identity').doc('main').get();
      if (doc.exists) {
        final data = doc.data()!;
        _namaController.text = data['nama'] ?? '';
        _nomorHpController.text = data['nomor_hp'] ?? '';
        _alamatController.text = data['alamat'] ?? '';
      }
    } catch (e) {
      logger.e('Gagal memuat data', error: e);
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _simpanData() async {
    try {
      await FirebaseFirestore.instance.collection('site_identity').doc('main').set({
        'nama': _namaController.text.trim(),
        'nomor_hp': _nomorHpController.text.trim(),
        'alamat': _alamatController.text.trim(),
        'logo_icon': 'store',
        'updated_at': FieldValue.serverTimestamp(),
      });

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Data berhasil disimpan')),
      );
    } catch (e) {
      logger.e('Gagal menyimpan data', error: e);
    }
  }

  @override
  void initState() {
    super.initState();
    _muatData();
  }

  @override
  void dispose() {
    _namaController.dispose();
    _nomorHpController.dispose();
    _alamatController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MainLayout(
      title: 'Identitas Toko',
      drawer: buildDrawer(context), 
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text("Logo", style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Container(
                    height: 120,
                    width: 120,
                    color: Colors.grey[300],
                    child: const Icon(Icons.store, size: 64),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _namaController,
                    decoration: const InputDecoration(labelText: "Nama Toko"),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _nomorHpController,
                    decoration: const InputDecoration(labelText: "Nomor HP"),
                    keyboardType: TextInputType.phone,
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _alamatController,
                    decoration: const InputDecoration(labelText: "Alamat"),
                    maxLines: 2,
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      ElevatedButton(
                        onPressed: _simpanData,
                        child: const Text("Simpan"),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton(
                        onPressed: () {
                          _namaController.clear();
                          _nomorHpController.clear();
                          _alamatController.clear();
                        },
                        child: const Text("Reset"),
                      ),
                    ],
                  ),
                ],
              ),
            ),
    );
  }
}
