import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:pos_system/widgets/main_layout.dart';
import 'package:pos_system/widgets/side_drawer.dart';
// import 'package:js/js_util.dart';
import '../form/supplier_form.dart';

class SupplierPage extends StatelessWidget {
  const SupplierPage({super.key});

  @override 
  Widget build(BuildContext context) {
    final supplierRef = FirebaseFirestore.instance.collection('supplier');

    return MainLayout(
        title:'Daftar Supplier',
        drawer: buildDrawer(context),
      body: StreamBuilder<QuerySnapshot>(
        stream: supplierRef.snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) return const Center(child: Text('Terjadi error'));
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());

          final docs = snapshot.data!.docs;
          if (docs.isEmpty) return const Center(child: Text("Belum ada supplier"));

          return ListView.builder(
            itemCount: docs.length,
            itemBuilder: (context, index) {
              final doc = docs[index];
              final data = doc.data() as Map<String, dynamic>;

              return ListTile(
                title: Text(data['nama'] ?? '-'),
                subtitle: Text(data['telepon'] ?? '-'),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => SupplierForm(id: doc.id, initialData: data),
                    ),
                  );
                },
                trailing: IconButton(
                  icon: const Icon(Icons.delete, color: Colors.red),
                  onPressed: () async {
                    final confirm = await showDialog<bool>(
                      context: context,
                      builder: (_) => AlertDialog(
                        title: const Text('Konfirmasi'),
                        content: const Text('Hapus supplier ini?'),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(context, false),
                            child: const Text('Batal'),
                          ),
                          TextButton(
                            onPressed: () => Navigator.pop(context, true),
                            child: const Text('Hapus', style: TextStyle(color: Colors.red)),
                          ),
                        ],
                      ),
                    );

                    if (confirm == true) {
                      await supplierRef.doc(doc.id).delete();
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Supplier dihapus')),
                      );
                    }
                  },
                ),
              );
            },
          );
        },
      ),

      floatingActionButton: FloatingActionButton(
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const SupplierForm()),
          );
        },
        child: const Icon(Icons.add),
      ),
    );
  }
}