import 'package:material_ui/material_ui.dart';
import '../../controllers/pengeluaran_controller.dart';
import '../../models/pengeluaran_model.dart';
import '../../models/stok_model.dart';
import '../../models/user_model.dart';
import '../../services/sheets_sync_service.dart';

class PengeluaranView extends StatefulWidget {
  final UserModel user;

  const PengeluaranView({super.key, required this.user});

  @override
  State<PengeluaranView> createState() => _PengeluaranViewState();
}

class _PengeluaranViewState extends State<PengeluaranView> {
  static const Color _navyPrimary = Color(0xFF0B4B6C);
  static const Color _orangeAccent = Color(0xFFF26E11);
  static const Color _bgPage = Color(0xFFF4F7FA);

  final PengeluaranController _controller = PengeluaranController();
  final TextEditingController _searchCtrl = TextEditingController();

  List<PengeluaranModel> _semuaData = [];
  List<StokModel> _daftarProduk = [];
  bool _isLoading = true;
  String _filterJenis = 'semua'; // 'semua', 'operasional', 'stok_terbuang'

  @override
  void initState() {
    super.initState();
    _muatData();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _muatData({bool tarikCloud = false}) async {
    setState(() => _isLoading = true);
    if (tarikCloud) {
      await SheetsSyncService.instance.tarikDataDariSheets(paksa: true);
    }
    final listPengeluaran = await _controller.ambilSemuaPengeluaran();
    final listProduk = await _controller.ambilDaftarProdukUntukStokTerbuang();
    if (!mounted) return;
    setState(() {
      _semuaData = listPengeluaran;
      _daftarProduk = listProduk;
      _isLoading = false;
    });
  }

  String _formatRupiah(int angka) {
    final isNeg = angka < 0;
    final str = angka.abs().toString();
    final buf = StringBuffer();
    for (int i = 0; i < str.length; i++) {
      if (i > 0 && (str.length - i) % 3 == 0) buf.write('.');
      buf.write(str[i]);
    }
    return '${isNeg ? '-' : ''}Rp $buf';
  }

  String _formatTanggal(DateTime dt) {
    const bulan = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des'
    ];
    final jam = dt.hour.toString().padLeft(2, '0');
    final mnt = dt.minute.toString().padLeft(2, '0');
    return '${dt.day.toString().padLeft(2, '0')} ${bulan[dt.month - 1]} ${dt.year} • $jam:$mnt';
  }

  List<PengeluaranModel> get _dataTersaring {
    final q = _searchCtrl.text.trim().toLowerCase();
    return _semuaData.where((item) {
      if (_filterJenis != 'semua' && item.jenis != _filterJenis) return false;
      if (q.isEmpty) return true;
      return item.kategori.toLowerCase().contains(q) ||
          item.keterangan.toLowerCase().contains(q) ||
          (item.namaProduk ?? '').toLowerCase().contains(q) ||
          item.dicatatOleh.toLowerCase().contains(q);
    }).toList();
  }

  int get _totalOperasional => _semuaData
      .where((e) => !e.isStokTerbuang)
      .fold<int>(0, (sum, e) => sum + e.nominal);

  int get _totalKerugianStok => _semuaData
      .where((e) => e.isStokTerbuang)
      .fold<int>(0, (sum, e) => sum + e.nominal);

  int get _grandTotalBiaya => _totalOperasional + _totalKerugianStok;

  Future<void> _bukaDialogTambah({required bool awalStokTerbuang}) async {
    bool isStokTerbuang = awalStokTerbuang;
    String kategoriTerpilih = isStokTerbuang
        ? 'Barang Rusak / Kedaluwarsa'
        : 'Listrik, Air & Internet';
    StokModel? produkTerpilih =
        _daftarProduk.isNotEmpty ? _daftarProduk.first : null;

    final keteranganCtrl = TextEditingController();
    final nominalCtrl = TextEditingController();
    final qtyCtrl = TextEditingController(text: '1');
    String? pesanError;
    bool sedangSimpan = false;

    final daftarKategoriOperasional = [
      'Listrik, Air & Internet',
      'Gaji & Upah Karyawan',
      'Bahan Habis Pakai / Kemasan',
      'Sewa Tempat & Kebersihan',
      'Perawatan Alat & Transport',
      'Operasional Lainnya',
    ];

    final daftarKategoriStok = [
      'Barang Rusak / Kedaluwarsa',
      'Stok Hilang / Selisih Opname',
      'Pemakaian Internal / Sample',
    ];

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final qtyVal = int.tryParse(qtyCtrl.text.trim()) ?? 0;
            final estimasiKerugian = (produkTerpilih != null && qtyVal > 0)
                ? produkTerpilih!.modal * qtyVal
                : 0;

            return AlertDialog(
              backgroundColor: Colors.white,
              insetPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
              titlePadding: const EdgeInsets.fromLTRB(18, 18, 18, 0),
              contentPadding: const EdgeInsets.fromLTRB(18, 14, 18, 8),
              actionsPadding: const EdgeInsets.fromLTRB(18, 8, 18, 16),
              title: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: (isStokTerbuang ? Colors.red : _navyPrimary)
                          .withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      isStokTerbuang
                          ? Icons.delete_sweep_rounded
                          : Icons.payments_rounded,
                      color:
                          isStokTerbuang ? Colors.red.shade700 : _navyPrimary,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Catat Pengeluaran / Stok Keluar',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              content: SizedBox(
                width: 460,
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Pemilih Tipe Pencatatan (tinggi seragam & teks center)
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: GestureDetector(
                                onTap: () {
                                  setModalState(() {
                                    isStokTerbuang = false;
                                    kategoriTerpilih =
                                        daftarKategoriOperasional.first;
                                    pesanError = null;
                                  });
                                },
                                child: Container(
                                  constraints:
                                      const BoxConstraints(minHeight: 40),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: !isStokTerbuang
                                        ? _navyPrimary
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(9),
                                  ),
                                  alignment: Alignment.center,
                                  child: Text(
                                    'Biaya Operasional',
                                    textAlign: TextAlign.center,
                                    maxLines: 2,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: !isStokTerbuang
                                          ? Colors.white
                                          : Colors.grey.shade700,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            Expanded(
                              child: GestureDetector(
                                onTap: () {
                                  setModalState(() {
                                    isStokTerbuang = true;
                                    kategoriTerpilih =
                                        daftarKategoriStok.first;
                                    pesanError = null;
                                  });
                                },
                                child: Container(
                                  constraints:
                                      const BoxConstraints(minHeight: 40),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isStokTerbuang
                                        ? Colors.red.shade700
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(9),
                                  ),
                                  alignment: Alignment.center,
                                  child: Text(
                                    'Stok Terbuang',
                                    textAlign: TextAlign.center,
                                    maxLines: 2,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: isStokTerbuang
                                          ? Colors.white
                                          : Colors.grey.shade700,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Dropdown Kategori (WAJIB isExpanded: true agar tidak overflow)
                      const Text(
                        'Kategori',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      DropdownButtonFormField<String>(
                        initialValue: kategoriTerpilih,
                        isExpanded: true,
                        decoration: InputDecoration(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 12,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        items: (isStokTerbuang
                                ? daftarKategoriStok
                                : daftarKategoriOperasional)
                            .map(
                              (k) => DropdownMenuItem(
                                value: k,
                                child: Text(
                                  k,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 13),
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setModalState(() => kategoriTerpilih = val);
                          }
                        },
                      ),
                      const SizedBox(height: 14),

                      if (!isStokTerbuang) ...[
                        // Input Nominal Biaya Operasional
                        const Text(
                          'Nominal Pengeluaran (Rp)',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          controller: nominalCtrl,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            prefixText: 'Rp ',
                            hintText: 'Contoh: 150000',
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 12,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                      ] else ...[
                        // Pemilih Produk untuk Stok Terbuang
                        const Text(
                          'Pilih Produk dari Stok',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        if (_daftarProduk.isEmpty)
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.amber.shade50,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: Colors.amber.shade300),
                            ),
                            child: const Text(
                              'Belum ada data produk di Stok Barang.',
                              style: TextStyle(fontSize: 12.5),
                            ),
                          )
                        else
                          DropdownButtonFormField<StokModel>(
                            initialValue: produkTerpilih,
                            isExpanded: true,
                            decoration: InputDecoration(
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 12,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            items: _daftarProduk
                                .map(
                                  (p) => DropdownMenuItem(
                                    value: p,
                                    child: Text(
                                      '${p.nama} (Sisa: ${p.stok} ${p.satuan} • Modal: ${_formatRupiah(p.modal)})',
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 12.5),
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: (val) {
                              setModalState(() => produkTerpilih = val);
                            },
                          ),
                        const SizedBox(height: 12),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(
                              flex: 2,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Jumlah Terbuang',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  TextField(
                                    controller: qtyCtrl,
                                    keyboardType: TextInputType.number,
                                    onChanged: (_) => setModalState(() {}),
                                    decoration: InputDecoration(
                                      suffixText: produkTerpilih?.satuan ?? '',
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 12,
                                      ),
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              flex: 3,
                              child: Container(
                                padding: const EdgeInsets.all(11),
                                decoration: BoxDecoration(
                                  color: Colors.red.shade50,
                                  borderRadius: BorderRadius.circular(10),
                                  border:
                                      Border.all(color: Colors.red.shade200),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Estimasi Kerugian Modal',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        color: Colors.red.shade800,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.centerLeft,
                                      child: Text(
                                        _formatRupiah(estimasiKerugian),
                                        style: TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.red.shade900,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 14),

                      // Keterangan
                      const Text(
                        'Keterangan / Catatan',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: keteranganCtrl,
                        maxLines: 2,
                        decoration: InputDecoration(
                          hintText: isStokTerbuang
                              ? 'Contoh: Kemasan bocor / kedaluwarsa rak depan'
                              : 'Contoh: Bayar token listrik bulan ini',
                          contentPadding: const EdgeInsets.all(12),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),

                      if (pesanError != null) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.red.shade50,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.red.shade300),
                          ),
                          child: Text(
                            pesanError!,
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.red.shade900,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              actions: [
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 42,
                        child: OutlinedButton(
                          onPressed:
                              sedangSimpan ? null : () => Navigator.pop(ctx),
                          style: OutlinedButton.styleFrom(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          child: const Text('Batal'),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: SizedBox(
                        height: 42,
                        child: ElevatedButton.icon(
                          onPressed: sedangSimpan
                              ? null
                              : () async {
                                  final ket = keteranganCtrl.text.trim();
                                  if (ket.isEmpty) {
                                    setModalState(() => pesanError =
                                        'Keterangan wajib diisi.');
                                    return;
                                  }

                                  late PengeluaranModel itemBaru;
                                  if (!isStokTerbuang) {
                                    final nom = int.tryParse(
                                          nominalCtrl.text
                                              .replaceAll('.', '')
                                              .replaceAll(',', '')
                                              .trim(),
                                        ) ??
                                        0;
                                    if (nom <= 0) {
                                      setModalState(() => pesanError =
                                          'Nominal pengeluaran harus lebih dari Rp 0.');
                                      return;
                                    }
                                    itemBaru = PengeluaranModel(
                                      id: 'EXP-${DateTime.now().millisecondsSinceEpoch}',
                                      tanggal: DateTime.now(),
                                      jenis: 'operasional',
                                      kategori: kategoriTerpilih,
                                      keterangan: ket,
                                      nominal: nom,
                                      dicatatOleh: widget.user.nama,
                                    );
                                  } else {
                                    if (produkTerpilih == null) {
                                      setModalState(() => pesanError =
                                          'Pilih produk yang terbuang terlebih dahulu.');
                                      return;
                                    }
                                    final qty =
                                        int.tryParse(qtyCtrl.text.trim()) ?? 0;
                                    if (qty <= 0) {
                                      setModalState(() => pesanError =
                                          'Jumlah terbuang minimal 1 ${produkTerpilih!.satuan}.');
                                      return;
                                    }
                                    itemBaru = PengeluaranModel(
                                      id: 'WST-${DateTime.now().millisecondsSinceEpoch}',
                                      tanggal: DateTime.now(),
                                      jenis: 'stok_terbuang',
                                      kategori: kategoriTerpilih,
                                      keterangan: ket,
                                      kodeProduk: produkTerpilih!.kode,
                                      namaProduk: produkTerpilih!.nama,
                                      qtyProduk: qty,
                                      nominal: produkTerpilih!.modal * qty,
                                      dicatatOleh: widget.user.nama,
                                    );
                                  }

                                  setModalState(() => sedangSimpan = true);
                                  final err =
                                      await _controller.simpanPengeluaran(
                                    item: itemBaru,
                                    produkTerkait:
                                        isStokTerbuang ? produkTerpilih : null,
                                  );

                                  if (!ctx.mounted) return;
                                  if (err != null) {
                                    setModalState(() {
                                      sedangSimpan = false;
                                      pesanError = err;
                                    });
                                    return;
                                  }

                                  Navigator.pop(ctx);
                                  await _muatData();
                                  if (!mounted) return;
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        isStokTerbuang
                                            ? 'Stok terbuang dicatat & sisa stok otomatis dikurangi.'
                                            : 'Pengeluaran operasional berhasil disimpan.',
                                      ),
                                      backgroundColor: Colors.green.shade700,
                                    ),
                                  );
                                },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: isStokTerbuang
                                ? Colors.red.shade700
                                : _orangeAccent,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          icon: const Icon(Icons.save_rounded, size: 17),
                          label: const Text(
                            'Simpan Catatan',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _konfirmasiHapus(PengeluaranModel item) async {
    final ya = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Hapus Catatan Pengeluaran?'),
        content: Text(
          item.isStokTerbuang
              ? 'Catatan "${item.namaProduk} (${item.qtyProduk})" akan dihapus dan sisa stok produk akan otomatis dikembalikan.'
              : 'Catatan "${item.kategori} - ${item.keterangan}" senilai ${_formatRupiah(item.nominal)} akan dihapus.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red.shade700,
              foregroundColor: Colors.white,
            ),
            child: const Text('Ya, Hapus'),
          ),
        ],
      ),
    );

    if (ya == true) {
      await _controller.hapusPengeluaran(item);
      await _muatData();
    }
  }

  Widget _buildMobileItemCard(PengeluaranModel item) {
    final isWst = item.isStokTerbuang;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: isWst ? Colors.red.shade50 : Colors.blueGrey.shade50,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  item.kategori,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.bold,
                    color: isWst ? Colors.red.shade800 : _navyPrimary,
                  ),
                ),
              ),
              const Spacer(),
              Text(
                '-${_formatRupiah(item.nominal)}',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.bold,
                  color: Colors.red.shade700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            isWst && item.namaProduk != null
                ? '${item.namaProduk} (${item.qtyProduk} unit) — ${item.keterangan}'
                : item.keterangan,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  '${_formatTanggal(item.tanggal)}\nDicatat oleh: ${item.dicatatOleh}',
                  style: TextStyle(
                    fontSize: 11,
                    height: 1.35,
                    color: Colors.grey.shade600,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Hapus Catatan',
                onPressed: () => _konfirmasiHapus(item),
                icon: Icon(
                  Icons.delete_outline_rounded,
                  color: Colors.red.shade400,
                  size: 20,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final listTampil = _dataTersaring;

    return Scaffold(
      backgroundColor: _bgPage,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isCompact = constraints.maxWidth < 900;

          final filterChips = Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _buildFilterChip('Semua (${_semuaData.length})', 'semua'),
              _buildFilterChip('Operasional', 'operasional'),
              _buildFilterChip('Stok Terbuang', 'stok_terbuang'),
            ],
          );

          final searchBox = TextField(
            controller: _searchCtrl,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Cari kategori, produk, keterangan...',
              prefixIcon: const Icon(Icons.search_rounded, size: 19),
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 10,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          );

          // ============================================================
          // MODE MOBILE / LAYAR SEMPIT (< 900 px) — Full Scrollable
          // ============================================================
          if (isCompact) {
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Pengeluaran & Stok Terbuang',
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.bold,
                      color: _navyPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Catat biaya operasional toko dan barang rusak/kedaluwarsa agar laba bersih riil akurat.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: Colors.grey.shade600,
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Tombol Aksi Mobile yang Rapi (Sejajar & Penuh)
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _muatData(tarikCloud: true),
                          icon: const Icon(Icons.sync_rounded, size: 16),
                          label: const FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text('Sinkron Cloud'),
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: _navyPrimary,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 11,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () =>
                              _bukaDialogTambah(awalStokTerbuang: true),
                          icon:
                              const Icon(Icons.delete_sweep_rounded, size: 16),
                          label: const FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text('Stok Terbuang'),
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.red.shade700,
                            side: BorderSide(color: Colors.red.shade300),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 11,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 44,
                    child: ElevatedButton.icon(
                      onPressed: () =>
                          _bukaDialogTambah(awalStokTerbuang: false),
                      icon: const Icon(Icons.add_rounded, size: 19),
                      label: const Text(
                        'Catat Pengeluaran',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _orangeAccent,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Kartu Ringkasan KPI (Padat & Rapi)
                  Row(
                    children: [
                      Expanded(
                        child: _buildStatCard(
                          title: 'Operasional',
                          value: _formatRupiah(_totalOperasional),
                          icon: Icons.account_balance_wallet_rounded,
                          color: _navyPrimary,
                          isCompact: true,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _buildStatCard(
                          title: 'Stok Terbuang',
                          value: _formatRupiah(_totalKerugianStok),
                          icon: Icons.broken_image_rounded,
                          color: Colors.red.shade700,
                          isCompact: true,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  _buildStatCard(
                    title: 'Total Pengurang Laba',
                    value: _formatRupiah(_grandTotalBiaya),
                    icon: Icons.trending_down_rounded,
                    color: _orangeAccent,
                    isCompact: false,
                  ),

                  const SizedBox(height: 14),

                  // Filter & Pencarian
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        filterChips,
                        const SizedBox(height: 12),
                        searchBox,
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),

                  // Daftar Kartu Pengeluaran
                  if (_isLoading)
                    const Padding(
                      padding: EdgeInsets.all(32),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (listTampil.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(28),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: Column(
                        children: [
                          Icon(
                            Icons.receipt_long_outlined,
                            size: 42,
                            color: Colors.grey.shade400,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'Belum ada catatan pengeluaran atau stok terbuang.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13,
                              color: Colors.grey.shade600,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: listTampil.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, index) =>
                          _buildMobileItemCard(listTampil[index]),
                    ),
                ],
              ),
            );
          }

          // ============================================================
          // MODE TABLET & DESKTOP (>= 900 px)
          // ============================================================
          final actionButtons = Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: () => _muatData(tarikCloud: true),
                icon: const Icon(Icons.sync_rounded, size: 18),
                label: const Text('Sinkron Cloud'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _navyPrimary,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              OutlinedButton.icon(
                onPressed: () => _bukaDialogTambah(awalStokTerbuang: true),
                icon: const Icon(Icons.delete_sweep_rounded, size: 18),
                label: const Text('Stok Terbuang'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.red.shade700,
                  side: BorderSide(color: Colors.red.shade300),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              ElevatedButton.icon(
                onPressed: () => _bukaDialogTambah(awalStokTerbuang: false),
                icon: const Icon(Icons.add_rounded, size: 19),
                label: const Text(
                  'Catat Pengeluaran',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _orangeAccent,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ],
          );

          return Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // HEADER HALAMAN
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Pengeluaran & Stok Terbuang',
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              color: _navyPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Catat biaya operasional toko dan barang rusak/kedaluwarsa agar laba bersih riil akurat.',
                            style: TextStyle(
                              fontSize: 13,
                              color: Colors.grey.shade600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    actionButtons,
                  ],
                ),
                const SizedBox(height: 18),

                // KARTU RINGKASAN
                Row(
                  children: [
                    Expanded(
                      child: _buildStatCard(
                        title: 'Biaya Operasional',
                        value: _formatRupiah(_totalOperasional),
                        icon: Icons.account_balance_wallet_rounded,
                        color: _navyPrimary,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: _buildStatCard(
                        title: 'Kerugian Stok Terbuang',
                        value: _formatRupiah(_totalKerugianStok),
                        icon: Icons.broken_image_rounded,
                        color: Colors.red.shade700,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: _buildStatCard(
                        title: 'Total Pengurang Laba',
                        value: _formatRupiah(_grandTotalBiaya),
                        icon: Icons.trending_down_rounded,
                        color: _orangeAccent,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // FILTER & PENCARIAN
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: Row(
                    children: [
                      Expanded(child: filterChips),
                      const SizedBox(width: 12),
                      SizedBox(width: 280, child: searchBox),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // TABEL DAFTAR PENGELUARAN
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: _isLoading
                        ? const Center(child: CircularProgressIndicator())
                        : listTampil.isEmpty
                            ? Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.receipt_long_outlined,
                                      size: 48,
                                      color: Colors.grey.shade400,
                                    ),
                                    const SizedBox(height: 10),
                                    Text(
                                      'Belum ada catatan pengeluaran atau stok terbuang.',
                                      style: TextStyle(
                                        fontSize: 14,
                                        color: Colors.grey.shade600,
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            : ListView.separated(
                                padding: const EdgeInsets.all(12),
                                itemCount: listTampil.length,
                                separatorBuilder: (_, _) => Divider(
                                  height: 1,
                                  color: Colors.grey.shade200,
                                ),
                                itemBuilder: (context, index) {
                                  final item = listTampil[index];
                                  final isWst = item.isStokTerbuang;

                                  return ListTile(
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 6,
                                    ),
                                    leading: CircleAvatar(
                                      backgroundColor:
                                          (isWst ? Colors.red : _navyPrimary)
                                              .withValues(alpha: 0.1),
                                      child: Icon(
                                        isWst
                                            ? Icons.delete_sweep_rounded
                                            : Icons.payments_rounded,
                                        color: isWst
                                            ? Colors.red.shade700
                                            : _navyPrimary,
                                        size: 20,
                                      ),
                                    ),
                                    title: Wrap(
                                      spacing: 8,
                                      runSpacing: 4,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: isWst
                                                ? Colors.red.shade50
                                                : Colors.blueGrey.shade50,
                                            borderRadius:
                                                BorderRadius.circular(6),
                                          ),
                                          child: Text(
                                            item.kategori,
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                              color: isWst
                                                  ? Colors.red.shade800
                                                  : _navyPrimary,
                                            ),
                                          ),
                                        ),
                                        Text(
                                          isWst && item.namaProduk != null
                                              ? '${item.namaProduk} (${item.qtyProduk} unit) — ${item.keterangan}'
                                              : item.keterangan,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                    subtitle: Padding(
                                      padding: const EdgeInsets.only(top: 4),
                                      child: Text(
                                        '${_formatTanggal(item.tanggal)}  •  Dicatat oleh: ${item.dicatatOleh}',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: Colors.grey.shade600,
                                        ),
                                      ),
                                    ),
                                    trailing: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          '-${_formatRupiah(item.nominal)}',
                                          style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.bold,
                                            color: Colors.red.shade700,
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        IconButton(
                                          tooltip: 'Hapus Catatan',
                                          onPressed: () =>
                                              _konfirmasiHapus(item),
                                          icon: Icon(
                                            Icons.delete_outline_rounded,
                                            color: Colors.grey.shade600,
                                            size: 20,
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildStatCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
    bool isCompact = false,
  }) {
    if (isCompact) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(icon, color: color, size: 16),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                ),
                const SizedBox(height: 3),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    value,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: color,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label, String nilai) {
    final aktif = _filterJenis == nilai;
    return ChoiceChip(
      label: Text(label),
      selected: aktif,
      onSelected: (_) => setState(() => _filterJenis = nilai),
      selectedColor: _navyPrimary,
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: aktif ? Colors.white : Colors.grey.shade800,
      ),
    );
  }
}