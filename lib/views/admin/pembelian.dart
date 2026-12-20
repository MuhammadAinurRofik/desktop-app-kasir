import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../../controllers/pembelian_controller.dart';
import '../../models/pembelian_model.dart';
import '../../models/stok_model.dart';
import '../../models/user_model.dart';
import '../../services/sheets_sync_service.dart';

class AdminPembelianView extends StatefulWidget {
  final UserModel user;

  const AdminPembelianView({super.key, required this.user});

  @override
  State<AdminPembelianView> createState() => _AdminPembelianViewState();
}

class _AdminPembelianViewState extends State<AdminPembelianView> {
  final PembelianController _controller = PembelianController();
  final TextEditingController _searchCtrl = TextEditingController();

  List<PembelianModel> _semuaPembelian = [];
  List<SupplierModel> _semuaSupplier = [];
  List<StokModel> _daftarProdukJual = [];

  bool _isLoading = true;
  bool _sedangSync = false;
  int _tabAktif = 0; // 0 = Riwayat Pembelian / Kulakan, 1 = Data Supplier

  String? _notifPesan;
  bool _notifIsError = false;
  Timer? _notifTimer;

  final List<String> _namaBulanSingkat = const [
    'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
    'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'
  ];

  @override
  void initState() {
    super.initState();
    _inisialisasiData();
  }

  Future<void> _inisialisasiData() async {
    await SheetsSyncService.instance.tarikDataDariSheets();
    if (mounted) {
      await _muatData();
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _notifTimer?.cancel();
    super.dispose();
  }

  Future<void> _muatData() async {
    setState(() => _isLoading = true);
    final listPo = await _controller.ambilSemuaPembelian();
    final listSup = await _controller.ambilSemuaSupplier();
    final listStok = await _controller.ambilDaftarProdukJual();
    if (!mounted) return;
    setState(() {
      _semuaPembelian = listPo;
      _semuaSupplier = listSup;
      _daftarProdukJual = listStok;
      _isLoading = false;
    });
  }

  Future<void> _sinkronCloudManual() async {
    if (_sedangSync) return;
    setState(() => _sedangSync = true);
    final err = await SheetsSyncService.instance.tarikDataDariSheets(paksa: true);
    if (!mounted) return;
    await _muatData();
    setState(() => _sedangSync = false);
    if (err != null) {
      _tampilkanNotif(err, isError: true);
    } else {
      _tampilkanNotif('Data Pembelian & Supplier berhasil disinkronkan dari Cloud.');
    }
  }

  void _tampilkanNotif(String pesan, {bool isError = false}) {
    _notifTimer?.cancel();
    setState(() {
      _notifPesan = pesan;
      _notifIsError = isError;
    });
    _notifTimer = Timer(const Duration(milliseconds: 4200), () {
      if (mounted) setState(() => _notifPesan = null);
    });
  }

  String _formatRupiah(int angka) {
    final prefix = angka < 0 ? '-Rp ' : 'Rp ';
    final str = angka.abs().toString();
    final buffer = StringBuffer();
    for (int i = 0; i < str.length; i++) {
      if (i > 0 && (str.length - i) % 3 == 0) buffer.write('.');
      buffer.write(str[i]);
    }
    return '$prefix$buffer';
  }

  String _formatTanggalJam(DateTime dt) {
    final bln = _namaBulanSingkat[dt.month - 1];
    final jam = dt.hour.toString().padLeft(2, '0');
    final mnt = dt.minute.toString().padLeft(2, '0');
    return '${dt.day} $bln ${dt.year} • $jam:$mnt';
  }

  int get _totalBelanjaKeseluruhan =>
      _semuaPembelian.fold<int>(0, (sum, p) => sum + p.totalBelanja);

  int get _totalBelanjaProdukJual {
    int total = 0;
    for (final po in _semuaPembelian) {
      for (final item in po.items) {
        if (item.isProdukJual) total += item.subtotal;
      }
    }
    return total;
  }

  int get _totalBelanjaBahanBaku {
    int total = 0;
    for (final po in _semuaPembelian) {
      for (final item in po.items) {
        if (!item.isProdukJual) total += item.subtotal;
      }
    }
    return total;
  }

  List<PembelianModel> get _pembelianTersaring {
    final q = _searchCtrl.text.trim().toLowerCase();
    if (q.isEmpty) return _semuaPembelian;
    return _semuaPembelian.where((po) {
      return po.id.toLowerCase().contains(q) ||
          po.namaSupplier.toLowerCase().contains(q) ||
          po.ringkasanItemText.toLowerCase().contains(q) ||
          po.catatan.toLowerCase().contains(q);
    }).toList();
  }

  List<SupplierModel> get _supplierTersaring {
    final q = _searchCtrl.text.trim().toLowerCase();
    if (q.isEmpty) return _semuaSupplier;
    return _semuaSupplier.where((s) {
      return s.nama.toLowerCase().contains(q) ||
          s.kategoriPemasok.toLowerCase().contains(q) ||
          s.telepon.toLowerCase().contains(q) ||
          s.alamat.toLowerCase().contains(q);
    }).toList();
  }

  // =========================================================================
  // DIALOG 1: TAMBAH / EDIT DATA SUPPLIER
  // =========================================================================
  Future<void> _bukaDialogSupplier({SupplierModel? editSupplier}) async {
    final namaCtrl = TextEditingController(text: editSupplier?.nama ?? '');
    final telpCtrl = TextEditingController(text: editSupplier?.telepon ?? '');
    final alamatCtrl = TextEditingController(text: editSupplier?.alamat ?? '');
    final kategoriOpsi = const [
      'Sembako & Bahan Baku',
      'Sparepart & Oli',
      'Kemasan & Perlengkapan',
      'Barang Dagang / Ritel',
      'Umum',
    ];
    String kategoriTerpilih = kategoriOpsi.contains(editSupplier?.kategoriPemasok)
        ? editSupplier!.kategoriPemasok
        : kategoriOpsi.first;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AlertDialog(
            backgroundColor: Colors.white,
            insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            title: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE0F2FE),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.storefront_rounded, size: 20, color: Color(0xFF0284C7)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    editSupplier == null ? 'Tambah Data Supplier' : 'Edit Data Supplier',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: 440,
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text('Nama Supplier / Toko Grosir *', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    TextField(
                      controller: namaCtrl,
                      decoration: InputDecoration(
                        hintText: 'Contoh: Agen Sembako Jaya / Distributor Oli',
                        isDense: true,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text('Kategori Pemasok', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    DropdownButtonFormField<String>(
                      initialValue: kategoriTerpilih,
                      isExpanded: true,
                      decoration: InputDecoration(
                        isDense: true,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      items: kategoriOpsi
                          .map((k) => DropdownMenuItem(value: k, child: Text(k, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13))))
                          .toList(),
                      onChanged: (val) {
                        if (val != null) setDialogState(() => kategoriTerpilih = val);
                      },
                    ),
                    const SizedBox(height: 12),
                    const Text('No. WhatsApp / Telepon', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    TextField(
                      controller: telpCtrl,
                      keyboardType: TextInputType.phone,
                      decoration: InputDecoration(
                        hintText: 'Contoh: 081234567890',
                        isDense: true,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text('Alamat / Lokasi', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    TextField(
                      controller: alamatCtrl,
                      maxLines: 2,
                      decoration: InputDecoration(
                        hintText: 'Contoh: Pasar Induk Blok B No. 12',
                        isDense: true,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Batal', style: TextStyle(color: Color(0xFF64748B))),
              ),
              ElevatedButton.icon(
                onPressed: () async {
                  final nama = namaCtrl.text.trim();
                  if (nama.isEmpty) return;

                  final id = editSupplier?.id ?? 'SUP-${DateTime.now().millisecondsSinceEpoch}';
                  await _controller.simpanSupplier(
                    SupplierModel(
                      id: id,
                      nama: nama,
                      telepon: telpCtrl.text.trim(),
                      alamat: alamatCtrl.text.trim(),
                      kategoriPemasok: kategoriTerpilih,
                    ),
                  );
                  if (!ctx.mounted) return;
                  Navigator.pop(ctx);
                  await _muatData();
                  _tampilkanNotif('Data supplier "$nama" berhasil disimpan.');
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0B4B6C),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                icon: const Icon(Icons.save_rounded, size: 17),
                label: const Text('Simpan Supplier'),
              ),
            ],
          );
        },
      ),
    );
  }

  // =========================================================================
  // DIALOG 2: CATAT PEMBELIAN STOK / KULAKAN (MULTI-ITEM HYBRID)
  // =========================================================================
  Future<void> _bukaDialogCatatPembelian() async {
    final now = DateTime.now();
    final kodePo =
        'PO-${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}-${now.millisecondsSinceEpoch.toString().substring(9)}';

    String supplierIdTerpilih = '';
    String namaSupplierTerpilih = 'Belanja Umum / Pasar';
    String metodeBayar = 'Tunai';
    bool updateHargaModal = true;
    final catatanCtrl = TextEditingController();

    String tipeItemBaru = _daftarProdukJual.isNotEmpty ? 'produk_jual' : 'bahan_baku';
    StokModel? produkTerpilih = _daftarProdukJual.isNotEmpty ? _daftarProdukJual.first : null;
    final namaBahanCtrl = TextEditingController();
    final satuanBahanCtrl = TextEditingController(text: 'kg');
    final qtyCtrl = TextEditingController(text: '1');
    final hargaBeliCtrl = TextEditingController(
      text: produkTerpilih != null ? '${produkTerpilih.modal}' : '',
    );

    final List<DetailPembelianModel> keranjangBelanja = [];
    String? pesanErrorDialog;

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final isMobileDialog = MediaQuery.of(ctx).size.width < 560;
          final totalNota = keranjangBelanja.fold<int>(0, (sum, i) => sum + i.subtotal);

          void tambahBarisKeKeranjang() {
            final qty = int.tryParse(qtyCtrl.text.trim()) ?? 0;
            final hargaBeli = int.tryParse(hargaBeliCtrl.text.replaceAll('.', '').trim()) ?? 0;

            if (qty <= 0) {
              setDialogState(() => pesanErrorDialog = 'Jumlah (Qty) pembelian minimal 1.');
              return;
            }
            if (hargaBeli <= 0) {
              setDialogState(() => pesanErrorDialog = 'Masukkan harga beli satuan yang valid.');
              return;
            }

            if (tipeItemBaru == 'produk_jual') {
              if (produkTerpilih == null) {
                setDialogState(() => pesanErrorDialog = 'Pilih produk jual terlebih dahulu.');
                return;
              }
              keranjangBelanja.add(
                DetailPembelianModel(
                  pembelianId: kodePo,
                  tipeItem: 'produk_jual',
                  kodeItem: produkTerpilih!.kode,
                  namaItem: produkTerpilih!.nama,
                  satuan: produkTerpilih!.satuan,
                  qty: qty,
                  hargaBeliSatuan: hargaBeli,
                ),
              );
            } else {
              final namaBahan = namaBahanCtrl.text.trim();
              final satuanBahan = satuanBahanCtrl.text.trim().isEmpty
                  ? 'unit'
                  : satuanBahanCtrl.text.trim();
              if (namaBahan.isEmpty) {
                setDialogState(() => pesanErrorDialog = 'Nama bahan baku/kemasan wajib diisi.');
                return;
              }
              keranjangBelanja.add(
                DetailPembelianModel(
                  pembelianId: kodePo,
                  tipeItem: 'bahan_baku',
                  kodeItem: 'BHN-${DateTime.now().millisecondsSinceEpoch.toString().substring(8)}',
                  namaItem: namaBahan,
                  satuan: satuanBahan,
                  qty: qty,
                  hargaBeliSatuan: hargaBeli,
                ),
              );
              namaBahanCtrl.clear();
            }

            qtyCtrl.text = '1';
            if (tipeItemBaru == 'bahan_baku') hargaBeliCtrl.clear();
            setDialogState(() => pesanErrorDialog = null);
          }

          final dropdownSupplier = DropdownButtonFormField<String>(
            initialValue: supplierIdTerpilih,
            isExpanded: true,
            decoration: InputDecoration(
              isDense: true,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
            ),
            items: [
              const DropdownMenuItem(
                value: '',
                child: Text('Belanja Umum / Pasar', overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13)),
              ),
              ..._semuaSupplier.map(
                (s) => DropdownMenuItem(
                  value: s.id,
                  child: Text('${s.nama} (${s.kategoriPemasok})', overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13)),
                ),
              ),
            ],
            onChanged: (val) {
              setDialogState(() {
                supplierIdTerpilih = val ?? '';
                if (supplierIdTerpilih.isEmpty) {
                  namaSupplierTerpilih = 'Belanja Umum / Pasar';
                } else {
                  final found = _semuaSupplier.firstWhere((s) => s.id == supplierIdTerpilih);
                  namaSupplierTerpilih = found.nama;
                }
              });
            },
          );

          final dropdownMetode = DropdownButtonFormField<String>(
            initialValue: metodeBayar,
            isExpanded: true,
            decoration: InputDecoration(
              isDense: true,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
            ),
            items: const [
              DropdownMenuItem(value: 'Tunai', child: Text('Tunai', style: TextStyle(fontSize: 13))),
              DropdownMenuItem(value: 'Transfer', child: Text('Transfer Bank / QRIS', overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13))),
              DropdownMenuItem(value: 'Tempo / Hutang', child: Text('Tempo / Hutang', style: TextStyle(fontSize: 13))),
            ],
            onChanged: (val) {
              if (val != null) setDialogState(() => metodeBayar = val);
            },
          );

          return AlertDialog(
            backgroundColor: Colors.white,
            insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            titlePadding: const EdgeInsets.fromLTRB(20, 16, 12, 8),
            title: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF7ED),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.add_shopping_cart_rounded, size: 20, color: Color(0xFFF26E11)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Catat Pembelian Stok',
                        style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                      ),
                      Text(
                        'No. Nota: $kodePo',
                        style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(ctx),
                  icon: const Icon(Icons.close, size: 20, color: Color(0xFF64748B)),
                ),
              ],
            ),
            content: SizedBox(
              width: 620,
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (pesanErrorDialog != null) ...[
                      Container(
                        padding: const EdgeInsets.all(10),
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF2F2),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFFCA5A5)),
                        ),
                        child: Text(
                          pesanErrorDialog!,
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFFDC2626)),
                        ),
                      ),
                    ],

                    if (isMobileDialog) ...[
                      const Text('Supplier / Sumber Belanja', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 6),
                      dropdownSupplier,
                      const SizedBox(height: 12),
                      const Text('Metode Pembayaran', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 6),
                      dropdownMetode,
                    ] else
                      Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('Supplier / Sumber Belanja', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                                const SizedBox(height: 6),
                                dropdownSupplier,
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            flex: 2,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('Metode Pembayaran', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                                const SizedBox(height: 6),
                                dropdownMetode,
                              ],
                            ),
                          ),
                        ],
                      ),

                    const SizedBox(height: 14),

                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: InkWell(
                                  onTap: () {
                                    setDialogState(() {
                                      tipeItemBaru = 'produk_jual';
                                      if (produkTerpilih != null) {
                                        hargaBeliCtrl.text = '${produkTerpilih!.modal}';
                                      }
                                    });
                                  },
                                  borderRadius: BorderRadius.circular(8),
                                  child: Container(
                                    height: 40,
                                    alignment: Alignment.center,
                                    padding: const EdgeInsets.symmetric(horizontal: 8),
                                    decoration: BoxDecoration(
                                      color: tipeItemBaru == 'produk_jual'
                                          ? const Color(0xFF0B4B6C)
                                          : Colors.white,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(color: const Color(0xFFCBD5E1)),
                                    ),
                                    child: Text(
                                      isMobileDialog ? 'Produk Jual' : 'Produk Jual (Tambah Stok)',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                        color: tipeItemBaru == 'produk_jual'
                                            ? Colors.white
                                            : const Color(0xFF334155),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: InkWell(
                                  onTap: () {
                                    setDialogState(() {
                                      tipeItemBaru = 'bahan_baku';
                                      hargaBeliCtrl.clear();
                                    });
                                  },
                                  borderRadius: BorderRadius.circular(8),
                                  child: Container(
                                    height: 40,
                                    alignment: Alignment.center,
                                    padding: const EdgeInsets.symmetric(horizontal: 8),
                                    decoration: BoxDecoration(
                                      color: tipeItemBaru == 'bahan_baku'
                                          ? const Color(0xFFF26E11)
                                          : Colors.white,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(color: const Color(0xFFCBD5E1)),
                                    ),
                                    child: Text(
                                      isMobileDialog ? 'Bahan Baku' : 'Bahan Baku / Dapur / Kemasan',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                        color: tipeItemBaru == 'bahan_baku'
                                            ? Colors.white
                                            : const Color(0xFF334155),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 12),

                          if (tipeItemBaru == 'produk_jual') ...[
                            if (_daftarProdukJual.isEmpty)
                              const Text(
                                'Belum ada katalog produk di menu Stok Barang. Gunakan tab "Bahan Baku" atau tambah produk dulu.',
                                style: TextStyle(fontSize: 12, color: Color(0xFFDC2626)),
                              )
                            else
                              DropdownButtonFormField<StokModel>(
                                initialValue: produkTerpilih,
                                isExpanded: true,
                                decoration: InputDecoration(
                                  labelText: 'Pilih Produk Jual',
                                  filled: true,
                                  fillColor: Colors.white,
                                  isDense: true,
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                                items: _daftarProdukJual
                                    .map(
                                      (p) => DropdownMenuItem(
                                        value: p,
                                        child: Text(
                                          '${p.nama} (Sisa: ${p.stok} ${p.satuan})',
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(fontSize: 12.5),
                                        ),
                                      ),
                                    )
                                    .toList(),
                                onChanged: (val) {
                                  if (val != null) {
                                    setDialogState(() {
                                      produkTerpilih = val;
                                      hargaBeliCtrl.text = '${val.modal}';
                                    });
                                  }
                                },
                              ),
                          ] else ...[
                            if (isMobileDialog) ...[
                              TextField(
                                controller: namaBahanCtrl,
                                decoration: InputDecoration(
                                  labelText: 'Nama Bahan Baku / Kemasan',
                                  hintText: 'Misal: Beras Pandan, Ayam Potong',
                                  filled: true,
                                  fillColor: Colors.white,
                                  isDense: true,
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                controller: satuanBahanCtrl,
                                decoration: InputDecoration(
                                  labelText: 'Satuan (kg/pack/liter)',
                                  filled: true,
                                  fillColor: Colors.white,
                                  isDense: true,
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                              ),
                            ] else
                              Row(
                                children: [
                                  Expanded(
                                    flex: 3,
                                    child: TextField(
                                      controller: namaBahanCtrl,
                                      decoration: InputDecoration(
                                        labelText: 'Nama Bahan Baku / Kemasan',
                                        hintText: 'Misal: Beras Pandan, Ayam Potong, Cup Plastik',
                                        filled: true,
                                        fillColor: Colors.white,
                                        isDense: true,
                                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    flex: 1,
                                    child: TextField(
                                      controller: satuanBahanCtrl,
                                      decoration: InputDecoration(
                                        labelText: 'Satuan',
                                        hintText: 'kg/pack',
                                        filled: true,
                                        fillColor: Colors.white,
                                        isDense: true,
                                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                          ],

                          const SizedBox(height: 10),

                          if (isMobileDialog) ...[
                            Row(
                              children: [
                                Expanded(
                                  flex: 2,
                                  child: TextField(
                                    controller: qtyCtrl,
                                    keyboardType: TextInputType.number,
                                    decoration: InputDecoration(
                                      labelText: 'Qty',
                                      filled: true,
                                      fillColor: Colors.white,
                                      isDense: true,
                                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  flex: 3,
                                  child: TextField(
                                    controller: hargaBeliCtrl,
                                    keyboardType: TextInputType.number,
                                    decoration: InputDecoration(
                                      labelText: 'Harga Beli (Rp)',
                                      filled: true,
                                      fillColor: Colors.white,
                                      isDense: true,
                                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            SizedBox(
                              height: 42,
                              child: ElevatedButton.icon(
                                onPressed: tambahBarisKeKeranjang,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF0F172A),
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                                icon: const Icon(Icons.add_rounded, size: 18),
                                label: const Text('Tambah ke Nota', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold)),
                              ),
                            ),
                          ] else
                            Row(
                              children: [
                                Expanded(
                                  flex: 2,
                                  child: TextField(
                                    controller: qtyCtrl,
                                    keyboardType: TextInputType.number,
                                    decoration: InputDecoration(
                                      labelText: 'Qty Beli',
                                      filled: true,
                                      fillColor: Colors.white,
                                      isDense: true,
                                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  flex: 3,
                                  child: TextField(
                                    controller: hargaBeliCtrl,
                                    keyboardType: TextInputType.number,
                                    decoration: InputDecoration(
                                      labelText: 'Harga Beli Satuan (Rp)',
                                      filled: true,
                                      fillColor: Colors.white,
                                      isDense: true,
                                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                SizedBox(
                                  height: 42,
                                  child: ElevatedButton.icon(
                                    onPressed: tambahBarisKeKeranjang,
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFF0F172A),
                                      foregroundColor: Colors.white,
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                    ),
                                    icon: const Icon(Icons.add_rounded, size: 18),
                                    label: const Text('Tambah', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold)),
                                  ),
                                ),
                              ],
                            ),

                          if (tipeItemBaru == 'produk_jual') ...[
                            const SizedBox(height: 10),
                            InkWell(
                              onTap: () => setDialogState(() => updateHargaModal = !updateHargaModal),
                              child: Row(
                                children: [
                                  SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: Checkbox(
                                      value: updateHargaModal,
                                      activeColor: const Color(0xFF0B4B6C),
                                      onChanged: (v) => setDialogState(() => updateHargaModal = v ?? true),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  const Expanded(
                                    child: Text(
                                      'Otomatis perbarui harga modal produk di katalog Stok jika harga beli berubah',
                                      style: TextStyle(fontSize: 11.5, color: Color(0xFF475569)),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),

                    const SizedBox(height: 14),

                    const Text(
                      'Rincian Item dalam Nota Belanja Ini:',
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                    ),
                    const SizedBox(height: 6),
                    if (keranjangBelanja.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: const Text(
                          'Belum ada item ditambahkan. Pilih produk atau bahan baku di atas lalu klik "Tambah".',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                        ),
                      )
                    else
                      Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Column(
                          children: List.generate(keranjangBelanja.length, (idx) {
                            final item = keranjangBelanja[idx];
                            return Column(
                              children: [
                                if (idx > 0) const Divider(height: 1, color: Color(0xFFF1F5F9)),
                                Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Wrap(
                                              spacing: 6,
                                              runSpacing: 4,
                                              crossAxisAlignment: WrapCrossAlignment.center,
                                              children: [
                                                Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                  decoration: BoxDecoration(
                                                    color: item.isProdukJual
                                                        ? const Color(0xFFE0F2FE)
                                                        : const Color(0xFFFFF7ED),
                                                    borderRadius: BorderRadius.circular(5),
                                                  ),
                                                  child: Text(
                                                    item.isProdukJual ? 'STOK JUAL' : 'BAHAN BAKU',
                                                    style: TextStyle(
                                                      fontSize: 9,
                                                      fontWeight: FontWeight.bold,
                                                      color: item.isProdukJual
                                                          ? const Color(0xFF0284C7)
                                                          : const Color(0xFFEA580C),
                                                    ),
                                                  ),
                                                ),
                                                Text(
                                                  item.namaItem,
                                                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              '${item.qty} ${item.satuan} x ${_formatRupiah(item.hargaBeliSatuan)}',
                                              style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        _formatRupiah(item.subtotal),
                                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
                                      ),
                                      const SizedBox(width: 4),
                                      IconButton(
                                        onPressed: () {
                                          setDialogState(() => keranjangBelanja.removeAt(idx));
                                        },
                                        icon: const Icon(Icons.delete_outline_rounded, size: 17, color: Color(0xFFDC2626)),
                                        padding: EdgeInsets.zero,
                                        constraints: const BoxConstraints(),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            );
                          }),
                        ),
                      ),

                    const SizedBox(height: 12),

                    TextField(
                      controller: catatanCtrl,
                      decoration: InputDecoration(
                        labelText: 'Catatan Pembelian (Opsional)',
                        hintText: 'Contoh: Belanja mingguan dapur',
                        isDense: true,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),

                    const SizedBox(height: 14),

                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF0FDF4),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFBBF7D0)),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Expanded(
                            child: Text(
                              'Total Modal Belanja:',
                              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: Color(0xFF166534)),
                            ),
                          ),
                          Text(
                            _formatRupiah(totalNota),
                            style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold, color: Color(0xFF15803D)),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Batal', style: TextStyle(color: Color(0xFF64748B))),
              ),
              ElevatedButton.icon(
                onPressed: () async {
                  if (keranjangBelanja.isEmpty) {
                    setDialogState(() => pesanErrorDialog = 'Tambahkan minimal 1 barang atau bahan baku sebelum menyimpan.');
                    return;
                  }

                  final poBaru = PembelianModel(
                    id: kodePo,
                    tanggal: DateTime.now(),
                    supplierId: supplierIdTerpilih,
                    namaSupplier: namaSupplierTerpilih,
                    metodeBayar: metodeBayar,
                    catatan: catatanCtrl.text.trim(),
                    totalBelanja: totalNota,
                    dicatatOleh: widget.user.nama,
                    items: keranjangBelanja,
                  );

                  final err = await _controller.simpanPembelianBaru(
                    pembelian: poBaru,
                    updateHargaModal: updateHargaModal,
                  );

                  if (!ctx.mounted) return;
                  if (err != null) {
                    setDialogState(() => pesanErrorDialog = err);
                    return;
                  }

                  Navigator.pop(ctx);
                  await _muatData();
                  _tampilkanNotif('Nota pembelian $kodePo (${_formatRupiah(totalNota)}) berhasil disimpan.');
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFF26E11),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                icon: const Icon(Icons.check_circle_outline_rounded, size: 18),
                label: const Text('Simpan Pembelian', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ],
          );
        },
      ),
    );
  }

  // =========================================================================
  // DIALOG 3: DETAIL NOTA PEMBELIAN
  // =========================================================================
  Future<void> _bukaDetailPembelian(PembelianModel po) async {
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                'Detail Pembelian • ${po.id}',
                style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold),
              ),
            ),
            IconButton(
              onPressed: () => Navigator.pop(ctx),
              icon: const Icon(Icons.close, size: 20),
            ),
          ],
        ),
        content: SizedBox(
          width: 460,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _barisDetail('Tanggal Belanja', _formatTanggalJam(po.tanggal)),
                const SizedBox(height: 6),
                _barisDetail('Supplier', po.namaSupplier, isBold: true),
                const SizedBox(height: 6),
                _barisDetail('Metode Pembayaran', po.metodeBayar),
                const SizedBox(height: 6),
                _barisDetail('Dicatat Oleh', po.dicatatOleh),
                if (po.catatan.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  _barisDetail('Catatan', po.catatan),
                ],
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Divider(height: 1),
                ),
                const Text(
                  'RINCIAN BARANG / BAHAN BAKU',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF64748B)),
                ),
                const SizedBox(height: 8),
                ...po.items.map(
                  (item) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.namaItem,
                                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
                              ),
                              Text(
                                '${item.isProdukJual ? "Stok Jual" : "Bahan Baku"} • ${item.qty} ${item.satuan} x ${_formatRupiah(item.hargaBeliSatuan)}',
                                style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          _formatRupiah(item.subtotal),
                          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 10),
                  child: Divider(height: 1),
                ),
                _barisDetail(
                  'Total Modal Belanja',
                  _formatRupiah(po.totalBelanja),
                  isBold: true,
                  valueColor: const Color(0xFF0B4B6C),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton.icon(
            onPressed: () async {
              Navigator.pop(ctx);
              await _controller.hapusPembelian(po);
              await _muatData();
              _tampilkanNotif('Nota pembelian ${po.id} dihapus & stok jual dikoreksi.', isError: true);
            },
            icon: const Icon(Icons.delete_outline_rounded, size: 17, color: Color(0xFFDC2626)),
            label: const Text('Hapus Nota', style: TextStyle(color: Color(0xFFDC2626))),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0B4B6C),
              foregroundColor: Colors.white,
            ),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }

  Widget _barisDetail(String label, String val, {bool isBold = false, Color? valueColor}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            val,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: isBold ? FontWeight.bold : FontWeight.w600,
              color: valueColor ?? const Color(0xFF0F172A),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildKpiCard({
    required String label,
    required String nilai,
    required IconData icon,
    required Color accentColor,
    required Color bgIcon,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(color: bgIcon, borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, size: 18, color: accentColor),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                ),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    nilai,
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: accentColor),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabPill({
    required String label,
    required bool aktif,
    required VoidCallback onTap,
    bool fullWidth = false,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        alignment: fullWidth ? Alignment.center : null,
        padding: EdgeInsets.symmetric(horizontal: fullWidth ? 8 : 14, vertical: 9),
        decoration: BoxDecoration(
          color: aktif ? const Color(0xFF0B4B6C) : const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: aktif ? Colors.white : const Color(0xFF475569),
          ),
        ),
      ),
    );
  }

  Widget _buildDaftarPembelian({required bool isScrollable}) {
    final list = _pembelianTersaring;
    if (list.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.shopping_bag_outlined, size: 28, color: Color(0xFF64748B)),
              ),
              const SizedBox(height: 12),
              const Text(
                'Belum Ada Riwayat Pembelian Stok',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
              ),
              const SizedBox(height: 4),
              const Text(
                'Klik tombol "+ Catat Pembelian Stok" untuk mencatat belanja kulakan produk jual atau bahan baku dapur.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      padding: EdgeInsets.all(isScrollable ? 14 : 12),
      shrinkWrap: !isScrollable,
      physics: isScrollable ? const AlwaysScrollableScrollPhysics() : const NeverScrollableScrollPhysics(),
      itemCount: list.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final po = list[index];
        return Material(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            onTap: () => _bukaDetailPembelian(po),
            borderRadius: BorderRadius.circular(12),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: const Color(0xFFE0F2FE),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.local_shipping_outlined, size: 19, color: Color(0xFF0284C7)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              po.id,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF0B4B6C),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: const Color(0xFFE2E8F0)),
                              ),
                              child: Text(
                                po.namaSupplier,
                                style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: Color(0xFF334155)),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: po.metodeBayar.contains('Tempo')
                                    ? const Color(0xFFFEF3C7)
                                    : const Color(0xFFECFDF5),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                po.metodeBayar,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: po.metodeBayar.contains('Tempo')
                                      ? const Color(0xFFB45309)
                                      : const Color(0xFF059669),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          po.ringkasanItemText,
                          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF0F172A)),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${_formatTanggalJam(po.tanggal)} • ${po.dicatatOleh}',
                          style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      const Text('Total', style: TextStyle(fontSize: 10, color: Color(0xFF64748B))),
                      const SizedBox(height: 2),
                      Text(
                        _formatRupiah(po.totalBelanja),
                        style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: Color(0xFF0B4B6C)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildDaftarSupplier({required bool isScrollable}) {
    final list = _supplierTersaring;
    if (list.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.storefront_outlined, size: 28, color: Color(0xFF64748B)),
              ),
              const SizedBox(height: 12),
              const Text(
                'Belum Ada Data Supplier',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
              ),
              const SizedBox(height: 4),
              const Text(
                'Klik tombol "+ Supplier" untuk menyimpan kontak pemasok atau toko grosir langganan.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      padding: EdgeInsets.all(isScrollable ? 14 : 12),
      shrinkWrap: !isScrollable,
      physics: isScrollable ? const AlwaysScrollableScrollPhysics() : const NeverScrollableScrollPhysics(),
      itemCount: list.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final sup = list[index];

        // MODE HP: Susunan vertikal agar nama & tombol tidak terjepit
        if (!isScrollable) {
          return Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF7ED),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.store_mall_directory_outlined, size: 20, color: Color(0xFFF26E11)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            sup.nama,
                            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                          ),
                          const SizedBox(height: 4),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFFE0F2FE),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              sup.kategoriPemasok,
                              style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: Color(0xFF0284C7)),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  '${sup.telepon.isEmpty ? "Tanpa No. Telp" : sup.telepon} • ${sup.alamat.isEmpty ? "Alamat belum diisi" : sup.alamat}',
                  style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 34,
                        child: OutlinedButton.icon(
                          onPressed: () => _bukaDialogSupplier(editSupplier: sup),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFF0284C7),
                            side: const BorderSide(color: Color(0xFFBAE6FD)),
                            backgroundColor: const Color(0xFFF0F9FF),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                          icon: const Icon(Icons.edit_outlined, size: 15),
                          label: const Text('Edit', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      height: 34,
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          await _controller.hapusSupplier(sup.id);
                          await _muatData();
                          _tampilkanNotif('Supplier "${sup.nama}" dihapus.', isError: true);
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFFDC2626),
                          side: const BorderSide(color: Color(0xFFFECACA)),
                          backgroundColor: const Color(0xFFFEF2F2),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                        icon: const Icon(Icons.delete_outline_rounded, size: 16),
                        label: const Text('Hapus', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        }

        // MODE DESKTOP / TABLET
        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF7ED),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.store_mall_directory_outlined, size: 20, color: Color(0xFFF26E11)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            sup.nama,
                            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE0F2FE),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            sup.kategoriPemasok,
                            style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: Color(0xFF0284C7)),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${sup.telepon.isEmpty ? "Tanpa No. Telp" : sup.telepon} • ${sup.alamat.isEmpty ? "Alamat belum diisi" : sup.alamat}',
                      style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => _bukaDialogSupplier(editSupplier: sup),
                icon: const Icon(Icons.edit_outlined, size: 18, color: Color(0xFF0284C7)),
                tooltip: 'Edit Supplier',
              ),
              IconButton(
                onPressed: () async {
                  await _controller.hapusSupplier(sup.id);
                  await _muatData();
                  _tampilkanNotif('Supplier "${sup.nama}" dihapus.', isError: true);
                },
                icon: const Icon(Icons.delete_outline_rounded, size: 18, color: Color(0xFFDC2626)),
                tooltip: 'Hapus Supplier',
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompact = constraints.maxWidth < 920;

        final btnSinkron = SizedBox(
          height: 40,
          child: OutlinedButton.icon(
            onPressed: _sedangSync ? null : _sinkronCloudManual,
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFF0B4B6C),
              side: const BorderSide(color: Color(0xFFCBD5E1)),
              backgroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            icon: const Icon(Icons.sync_rounded, size: 17),
            label: Text(
              _sedangSync ? 'Menyinkron...' : 'Sinkron Cloud',
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
            ),
          ),
        );

        final btnSupplier = SizedBox(
          height: 40,
          child: OutlinedButton.icon(
            onPressed: () => _bukaDialogSupplier(),
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFF0B4B6C),
              side: const BorderSide(color: Color(0xFF0B4B6C)),
              backgroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            icon: const Icon(Icons.storefront_outlined, size: 17),
            label: const Text(
              '+ Supplier',
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
            ),
          ),
        );

        final btnCatatPembelian = SizedBox(
          height: 40,
          child: ElevatedButton.icon(
            onPressed: _bukaDialogCatatPembelian,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFF26E11),
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            icon: const Icon(Icons.add_shopping_cart_rounded, size: 17),
            label: const Text(
              '+ Catat Pembelian Stok',
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
            ),
          ),
        );

        final notifBanner = AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          child: _notifPesan == null
              ? const SizedBox.shrink()
              : Container(
                  key: ValueKey(_notifPesan),
                  margin: const EdgeInsets.only(bottom: 14),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  decoration: BoxDecoration(
                    color: _notifIsError ? const Color(0xFFFEF2F2) : const Color(0xFFECFDF5),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _notifIsError ? const Color(0xFFFCA5A5) : const Color(0xFF6EE7B7),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        _notifIsError ? Icons.info_outline_rounded : Icons.check_circle_outline_rounded,
                        size: 18,
                        color: _notifIsError ? const Color(0xFFDC2626) : const Color(0xFF059669),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _notifPesan!,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: _notifIsError ? const Color(0xFF991B1B) : const Color(0xFF065F46),
                          ),
                        ),
                      ),
                      InkWell(
                        onTap: () => setState(() => _notifPesan = null),
                        child: Icon(
                          Icons.close_rounded,
                          size: 16,
                          color: _notifIsError ? const Color(0xFFDC2626) : const Color(0xFF059669),
                        ),
                      ),
                    ],
                  ),
                ),
        );

        // ============================================================
        // MODE HP / LAYAR SEMPIT (< 920 px)
        // ============================================================
        if (isCompact) {
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Pembelian Stok & Data Supplier',
                  style: TextStyle(fontSize: 18.5, fontWeight: FontWeight.bold, color: Color(0xFF0A0A0A)),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Catat belanja kulakan produk jual maupun bahan baku dapur beserta riwayat supplier.',
                  style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [btnSinkron, btnSupplier, btnCatatPembelian],
                ),
                const SizedBox(height: 14),
                _buildKpiCard(
                  label: 'Total Modal Kulakan',
                  nilai: _formatRupiah(_totalBelanjaKeseluruhan),
                  icon: Icons.account_balance_wallet_outlined,
                  accentColor: const Color(0xFF0B4B6C),
                  bgIcon: const Color(0xFFE0F2FE),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _buildKpiCard(
                        label: 'Belanja Produk',
                        nilai: _formatRupiah(_totalBelanjaProdukJual),
                        icon: Icons.inventory_2_outlined,
                        accentColor: const Color(0xFF059669),
                        bgIcon: const Color(0xFFECFDF5),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _buildKpiCard(
                        label: 'Bahan Baku',
                        nilai: _formatRupiah(_totalBelanjaBahanBaku),
                        icon: Icons.soup_kitchen_outlined,
                        accentColor: const Color(0xFFF26E11),
                        bgIcon: const Color(0xFFFFF7ED),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                notifBanner,
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: _buildTabPill(
                              label: 'Pembelian (${_semuaPembelian.length})',
                              aktif: _tabAktif == 0,
                              onTap: () => setState(() => _tabAktif = 0),
                              fullWidth: true,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _buildTabPill(
                              label: 'Supplier (${_semuaSupplier.length})',
                              aktif: _tabAktif == 1,
                              onTap: () => setState(() => _tabAktif = 1),
                              fullWidth: true,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        height: 40,
                        child: TextField(
                          controller: _searchCtrl,
                          onChanged: (_) => setState(() {}),
                          decoration: InputDecoration(
                            hintText: _tabAktif == 0
                                ? 'Cari no. PO, supplier, barang...'
                                : 'Cari nama supplier, kategori...',
                            prefixIcon: const Icon(Icons.search_rounded, size: 18),
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: _isLoading
                      ? const Padding(
                          padding: EdgeInsets.all(40),
                          child: Center(child: CircularProgressIndicator()),
                        )
                      : (_tabAktif == 0
                          ? _buildDaftarPembelian(isScrollable: false)
                          : _buildDaftarSupplier(isScrollable: false)),
                ),
              ],
            ),
          );
        }

        // ============================================================
        // MODE TABLET & DESKTOP (>= 920 px): Menempel Penuh dari Atas ke Bawah
        // ============================================================
        final targetHeight = constraints.maxHeight > 680 ? constraints.maxHeight : 680.0;

        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(32, 26, 32, 28),
          child: SizedBox(
            height: targetHeight - 54,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Pembelian Stok & Data Supplier',
                            style: TextStyle(
                              fontSize: 21,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF0A0A0A),
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Catat belanja kulakan produk jual maupun bahan baku dapur beserta riwayat supplier.',
                            style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        btnSinkron,
                        const SizedBox(width: 10),
                        btnSupplier,
                        const SizedBox(width: 10),
                        btnCatatPembelian,
                      ],
                    ),
                  ],
                ),

                const SizedBox(height: 16),

                Row(
                  children: [
                    Expanded(
                      child: _buildKpiCard(
                        label: 'Total Modal Kulakan',
                        nilai: _formatRupiah(_totalBelanjaKeseluruhan),
                        icon: Icons.account_balance_wallet_outlined,
                        accentColor: const Color(0xFF0B4B6C),
                        bgIcon: const Color(0xFFE0F2FE),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: _buildKpiCard(
                        label: 'Belanja Produk Jual',
                        nilai: _formatRupiah(_totalBelanjaProdukJual),
                        icon: Icons.inventory_2_outlined,
                        accentColor: const Color(0xFF059669),
                        bgIcon: const Color(0xFFECFDF5),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: _buildKpiCard(
                        label: 'Belanja Bahan Baku / Dapur',
                        nilai: _formatRupiah(_totalBelanjaBahanBaku),
                        icon: Icons.soup_kitchen_outlined,
                        accentColor: const Color(0xFFF26E11),
                        bgIcon: const Color(0xFFFFF7ED),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 16),
                notifBanner,

                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          _buildTabPill(
                            label: 'Riwayat Pembelian (${_semuaPembelian.length})',
                            aktif: _tabAktif == 0,
                            onTap: () => setState(() => _tabAktif = 0),
                          ),
                          const SizedBox(width: 8),
                          _buildTabPill(
                            label: 'Data Supplier (${_semuaSupplier.length})',
                            aktif: _tabAktif == 1,
                            onTap: () => setState(() => _tabAktif = 1),
                          ),
                        ],
                      ),
                      SizedBox(
                        width: 280,
                        height: 40,
                        child: TextField(
                          controller: _searchCtrl,
                          onChanged: (_) => setState(() {}),
                          decoration: InputDecoration(
                            hintText: _tabAktif == 0
                                ? 'Cari no. PO, supplier, barang...'
                                : 'Cari nama supplier, kategori...',
                            hintStyle: const TextStyle(fontSize: 12.5, color: Color(0xFF94A3B8)),
                            prefixIcon: const Icon(Icons.search_rounded, size: 18, color: Color(0xFF64748B)),
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.03),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: _isLoading
                        ? const Center(child: CircularProgressIndicator())
                        : (_tabAktif == 0
                            ? _buildDaftarPembelian(isScrollable: true)
                            : _buildDaftarSupplier(isScrollable: true)),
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