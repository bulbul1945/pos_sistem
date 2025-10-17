import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import '../history/riwayat_transaksi.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

class TransaksiPage extends StatefulWidget {
  const TransaksiPage({super.key});

  @override
  State<TransaksiPage> createState() => _TransaksiPageState();
}

class _TransaksiPageState extends State<TransaksiPage> {
  final _kodeC           = TextEditingController();
  final _uangC           = TextEditingController();
  final _diskonC         = TextEditingController();
  final _produkRef       = FirebaseFirestore.instance.collection('produk');
  final _trxRef          = FirebaseFirestore.instance.collection('transaksi');

  final _fmtRp           = NumberFormat.currency(locale: 'id', symbol: 'Rp', decimalDigits: 0);
  List<DocumentSnapshot> _produk  = [];
  List<DocumentSnapshot> _kat     = [];
  final List<Map<String, dynamic>> _cart = [];
  String? _katTerpilih;

  int  get _subtotal    => _cart.fold(0,(s,i)=>s+ (i['hargaJual'] as int)*(i['jumlah'] as int));
  double get _discPct   => double.tryParse(_diskonC.text)?.clamp(0,100) ?? 0;
  int  get _total       => (_subtotal * ((100 - _discPct)/100)).round();
  int  get _paid        => int.tryParse(_uangC.text) ?? 0;
  int  get _change      => _paid - _total;

  @override
  void initState() {
    super.initState();
    _loadProduk();
    _loadKategori();
  }

Future<void> _loadProduk() async {
  final snapshot = await _produkRef.get();
  setState(() => _produk = snapshot.docs);
}
Future<void> _loadKategori() async {
  final snapshot = await FirebaseFirestore.instance.collection('kategori').get();
  setState(() => _kat = snapshot.docs);
}

  void _addProduk(Map<String,dynamic> p){
    final i=_cart.indexWhere((e)=>e['id']==p['id']);
    setState(()=> (i!=-1) ? _cart[i]['jumlah']++ : _cart.add({...p,'jumlah':1}));
  }

  void _addByKode(String kode){
    final doc=_produk.cast<DocumentSnapshot?>().firstWhere(
      (d)=>d!.id.toLowerCase()==kode.toLowerCase(), orElse: ()=>null);
    if(doc==null){
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Produk tidak ditemukan')));
    }else{
      _addProduk({...doc.data() as Map<String,dynamic>,'id':doc.id});
    }
    _kodeC.clear();
  }

  Future<void> _sharePdf(String id, Map<String,dynamic> head, List<Map<String,dynamic>> det) async{
    final pdf = pw.Document();
    final tgl = DateFormat('dd MMM yyyy HH:mm').format((head['tanggal'] as Timestamp).toDate());

    pdf.addPage(
      pw.Page(
        build: (_)=>pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children:[
            pw.Text('STRUK TRANSAKSI',style: pw.TextStyle(fontSize:20,fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(height:8),
            pw.Text('ID : ${id.toUpperCase()}'),
            pw.Text('Tanggal : $tgl'),
            pw.SizedBox(height:8),
            pw.Divider(),
            ...det.map((d)=>pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children:[
                pw.Expanded(child: pw.Text('${d['nama_produk']} (${d['jumlah']} x ${_fmtRp.format(d['harga'])})')),
                pw.Text(_fmtRp.format(d['subtotal']))
              ])),
            pw.Divider(),
            if(head['diskon_persen']>0)
              pw.Text('Diskon : ${head['diskon_persen'].toStringAsFixed(0)} %',style: pw.TextStyle(color: PdfColors.red)),
            pw.Text('Total   : ${_fmtRp.format(head['total'])}'),
            pw.Text('Bayar   : ${_fmtRp.format(head['uang_diterima'])}'),
            pw.Text('Kembali : ${_fmtRp.format(head['kembalian'])}'),
            pw.SizedBox(height:10),
            pw.Center(child: pw.Text('Terima kasih!',style: const pw.TextStyle(fontSize:12)))
          ])));

    await Printing.sharePdf(bytes: await pdf.save(), filename: 'Struk_${id.toUpperCase()}.pdf');
  }

  void _showDialog(String id, Map<String,dynamic> head, List<Map<String,dynamic>> det){
    showDialog(
      context: context,
      barrierDismissible:false,
      builder:(_)=>AlertDialog(
        title: const Text('Transaksi Berhasil'),
        content:SizedBox(
          width:double.maxFinite,
          child:SingleChildScrollView(
            child:Column(
              crossAxisAlignment:CrossAxisAlignment.start,
              children:[
                Text('ID : ${id.toUpperCase()}'),
                const SizedBox(height:6),
                ...det.map((e)=>Text('${e['nama_produk']} (${e['jumlah']} x ${_fmtRp.format(e['harga'])}) = ${_fmtRp.format(e['subtotal'])}')),
                const Divider(),
                if(head['diskon_persen']>0)
                  Text('Diskon : ${head['diskon_persen'].toStringAsFixed(0)}%',style: const TextStyle(color:Colors.red)),
                Text('Total     : ${_fmtRp.format(head['total'])}'),
                Text('Dibayar   : ${_fmtRp.format(head['uang_diterima'])}'),
                Text('Kembalian : ${_fmtRp.format(head['kembalian'])}')
              ]))),
        actions:[
          TextButton(onPressed: ()=>Navigator.of(context).pop(), child: const Text('Tutup')),
          ElevatedButton.icon(
            icon: const Icon(Icons.picture_as_pdf),
            label: const Text('Cetak Struk'),
            onPressed:() async{
              Navigator.of(context).pop();
              await _sharePdf(id, head, det);
            })
        ]));
  }

  Future<void> _saveTrx() async{
    if(_cart.isEmpty) return;
    if(_paid<_total){
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Uang diterima kurang')));
      return;
    }

    final user = FirebaseAuth.instance.currentUser;
    final uid = user?.uid ?? 'unknown';
    final now=Timestamp.now();

    final headStash={
      'uid'          : uid,
      'subtotal'     :_subtotal,
      'diskon_persen':_discPct,
      'total'        :_total,
      'uang_diterima':_paid,
      'kembalian'    :_change,
      'tanggal'      :now,
      'created_at'   :now,
    };

    try{
      final trxDoc=await _trxRef.add(headStash);
      final detRef=trxDoc.collection('detail');
      for(final i in _cart){
        await detRef.add({
          'produk_id':i['id'],
          'nama_produk':i['nama_produk'],
          'jumlah':i['jumlah'],
          'harga':i['hargaJual'],
          'subtotal':i['jumlah']*i['hargaJual'],
        });
          await _produkRef.doc(i['id']).update({
            'stok': FieldValue.increment(-i['jumlah']),
            'terjual': FieldValue.increment(i['jumlah']),
          });
      }

      final detList=_cart.map((e)=>{'nama_produk':e['nama_produk'],'jumlah':e['jumlah'],'harga':e['hargaJual'],'subtotal':e['jumlah']*e['hargaJual']}).toList();

      if(mounted){
        setState((){_cart.clear(); _uangC.clear(); _diskonC.clear();});

        _showDialog(trxDoc.id,{
          ...headStash,                       
        },detList);
      }
    }catch(e){
      if(mounted){
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context){
    final prodFiltered=_produk.where((d){
      if(_katTerpilih==null) return true;
      final m=d.data() as Map<String,dynamic>;
      return m['kategori_id']==_katTerpilih;
    }).toList();

    return Scaffold(
      appBar:AppBar(
        title:const Text('Transaksi Baru'),
        actions:[
          IconButton(
            icon:const Icon(Icons.history),
            onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const RiwayatPage())),
          )
        ]),
      body:Padding(
        padding:const EdgeInsets.all(16),
        child:Column(
          crossAxisAlignment:CrossAxisAlignment.start,
          children:[
            Row(children:[
              Expanded(
                child:TextFormField(
                  controller:_kodeC,
                  decoration:const InputDecoration(labelText:'Kode Produk',prefixIcon:Icon(Icons.qr_code),border:OutlineInputBorder()),
                  onFieldSubmitted:_addByKode,
                )),
              const SizedBox(width:8),
              DropdownButton<String>(
                value:_katTerpilih,
                hint:const Text('Kategori'),
                items:_kat.map((d){
                  final nama=(d.data() as Map<String,dynamic>)['nama'];
                  return DropdownMenuItem(value:d.id,child:Text(nama));
                }).toList(),
                onChanged:(v)=>setState(()=>_katTerpilih=v)),
              const SizedBox(width:8),
              DropdownButton<String>(
                hint:const Text('Pilih Produk'),
                items:prodFiltered.map((d){
                  final m=d.data() as Map<String,dynamic>;
                  return DropdownMenuItem(value:d.id,child:Text(m['nama_produk']));
                }).toList(),
                onChanged:(id){
                  if(id==null) return;
                  final doc=_produk.firstWhere((d)=>d.id==id);
                  _addProduk({...doc.data() as Map<String,dynamic>,'id':doc.id});
                })
            ]),
            const SizedBox(height:16),

            Expanded(
              child:_cart.isEmpty
                ? const Center(child:Text('Keranjang kosong'))
                : ListView.builder(
                    itemCount:_cart.length,
                    itemBuilder:(_,i){
                      final item=_cart[i];
                      return Card(
                        margin:const EdgeInsets.symmetric(vertical:6),
                        child:ListTile(
                          title:Text(item['nama_produk']),
                          subtitle:Text('${_fmtRp.format(item['hargaJual'])} x ${item['jumlah']} = ${_fmtRp.format(item['hargaJual']*item['jumlah'])}'),
                          trailing:Row(
                            mainAxisSize:MainAxisSize.min,
                            children:[
                              IconButton(icon:const Icon(Icons.remove),onPressed:(){
                                setState((){ item['jumlah']>1?item['jumlah']--:_cart.removeAt(i); });
                              }),
                              Text('${item['jumlah']}'),
                              IconButton(icon:const Icon(Icons.add),onPressed:()=>setState(()=>item['jumlah']++)),
                            ]),
                        ));
                    })),

            const Divider(height:24),

            TextFormField(
              controller:_diskonC,
              decoration:const InputDecoration(labelText:'Diskon (%)',prefixIcon:Icon(Icons.percent),border:OutlineInputBorder()),
              keyboardType:TextInputType.number,
              onChanged:(_)=>setState((){})),
            const SizedBox(height:8),
            TextFormField(
              controller:_uangC,
              decoration:const InputDecoration(labelText:'Uang Diterima',prefixIcon:Icon(Icons.payments),border:OutlineInputBorder()),
              keyboardType:TextInputType.number,
              onChanged:(_)=>setState((){})),

            const SizedBox(height:12),
            Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[
              Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                Text('Subtotal : ${_fmtRp.format(_subtotal)}'),
                Text('Diskon   : ${_discPct.toStringAsFixed(0)}%'),
                Text('Total    : ${_fmtRp.format(_total)}',style:const TextStyle(fontWeight:FontWeight.bold)),
              ]),
              Text('Kembali: ${_fmtRp.format(_change)}',
                style:TextStyle(fontWeight:FontWeight.bold,color:_change<0?Colors.red:Colors.green))
            ]),
            const SizedBox(height:20),

            SizedBox(
              width:double.infinity,
              child:ElevatedButton.icon(
                icon:const Icon(Icons.save),
                label:const Text('Simpan'),
                onPressed:_cart.isEmpty||_paid<_total?null:_saveTrx))
          ])));
  }
}
