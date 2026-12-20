import 'dart:async';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import '../../controllers/resep_controller.dart';
import '../../controllers/stok_controller.dart';
import '../../models/kategori_model.dart';
import '../../models/resep_model.dart';
import '../../models/role_model.dart';
import '../../models/stok_model.dart';
import '../../models/user_model.dart';
import '../../services/sheets_sync_service.dart';

class AdminStokView extends StatefulWidget {
  final UserModel? currentUser;

  const AdminStokView({super.key, this.currentUser});

  @override
  State<AdminStokView> createState() => _AdminStokViewState();
}

class _AdminStokViewState extends State<AdminStokView> {
  final StokController _stokController = StokController();
  final ResepController _resepController = ResepController();

  List<StokModel> _semuaStok = [];
  List<KategoriModel> _daftarKategoriDb = [];
  List<BahanBakuModel> _semuaBahanBaku = [];
  Map<String, RingkasanBomProduk> _mapBomProduk = {};
  bool _isModeKuliner = false;
  int _tabKuliner = 0; // 0 = Produk Jual, 1 = Gudang Bahan Baku

  bool _isLoading = true;
  bool _tampilkanHargaModal = true;
  String _kataKunci = '';
  String _kategoriTerpilih = 'Semua';

  String? _notifPesan;
  bool _notifIsError = false;
  Timer? _notifTimer;

  bool get _bolehLihatModal =>
      widget.currentUser?.punyaAkses(AppPermissions.lihatHargaModal) ?? true;

  bool get _bolehKelolaStok =>
      widget.currentUser?.punyaAkses(AppPermissions.kelolaStok) ?? true;

  final List<String> _opsiSatuan = const [
    'pcs',
    'unit',
    'box',
    'pack',
    'kg',
    'gram',
    'liter',
    'porsi',
    'cup',
    'botol',
    'set',
    'meter',
  ];

  final List<String> _namaHari = const [
    'Senin',
    'Selasa',
    'Rabu',
    'Kamis',
    'Jumat',
    'Sabtu',
    'Minggu'
  ];

  final List<String> _namaBulanSingkat = const [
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

  @override
  void initState() {
    super.initState();
    _tampilkanHargaModal = _bolehLihatModal;
    _inisialisasiStok();
  }

  Future<void> _inisialisasiStok() async {
    await SheetsSyncService.instance.tarikDataDariSheets();
    if (mounted) {
      await _muatData();
    }
  }

  @override
  void dispose() {
    _notifTimer?.cancel();
    super.dispose();
  }

  Future<void> _muatData() async {
    setState(() => _isLoading = true);
    final dataStok = await _stokController.ambilSemuaStok();
    final dataKat = await _stokController.ambilSemuaKategori();
    final modeKuliner = await _resepController.isModeKulinerAktif();

    List<BahanBakuModel> listBahan = [];
    Map<String, RingkasanBomProduk> mapBom = {};
    if (modeKuliner) {
      await _resepController.sinkronDariRiwayatPembelianLama();
      listBahan = await _resepController.ambilSemuaBahanBaku();
      mapBom = await _resepController.ambilSemuaRingkasanBom();
    }

    if (!mounted) return;

    final listNamaKat = dataKat.map((e) => e.nama).toList();
    if (_kategoriTerpilih != 'Semua' &&
        !listNamaKat.contains(_kategoriTerpilih)) {
      _kategoriTerpilih = 'Semua';
    }

    setState(() {
      _semuaStok = dataStok;
      _daftarKategoriDb = dataKat;
      _isModeKuliner = modeKuliner;
      if (!modeKuliner) _tabKuliner = 0;
      _semuaBahanBaku = listBahan;
      _mapBomProduk = mapBom;
      _isLoading = false;
    });
  }

  String _formatRupiah(int angka) {
    final str = angka.toString();
    final buffer = StringBuffer();
    for (int i = 0; i < str.length; i++) {
      if (i > 0 && (str.length - i) % 3 == 0) buffer.write('.');
      buffer.write(str[i]);
    }
    return 'Rp $buffer';
  }

  String _formatAngkaDesimal(double val) {
    if (val == val.roundToDouble()) return val.toInt().toString();
    return val
        .toStringAsFixed(2)
        .replaceAll(RegExp(r'0+$'), '')
        .replaceAll(RegExp(r'\.$'), '');
  }

  String get _tanggalHariIni {
    final now = DateTime.now();
    final hari = _namaHari[now.weekday - 1];
    final bulan = _namaBulanSingkat[now.month - 1];
    return '$hari, ${now.day} $bulan ${now.year}';
  }

  void _tampilkanNotif(String pesan, {bool isError = false}) {
    _notifTimer?.cancel();
    setState(() {
      _notifPesan = pesan;
      _notifIsError = isError;
    });
    _notifTimer = Timer(const Duration(milliseconds: 3800), () {
      if (mounted) {
        setState(() => _notifPesan = null);
      }
    });
  }

  List<StokModel> get _stokTersaring {
    return _semuaStok.where((item) {
      final cocokKata =
          item.nama.toLowerCase().contains(_kataKunci.toLowerCase()) ||
              item.kode.toLowerCase().contains(_kataKunci.toLowerCase()) ||
              item.kategori.toLowerCase().contains(_kataKunci.toLowerCase());
      final cocokKategori = _kategoriTerpilih == 'Semua' ||
          item.kategori == _kategoriTerpilih;
      return cocokKata && cocokKategori;
    }).toList();
  }

  List<BahanBakuModel> get _bahanBakuTersaring {
    final q = _kataKunci.trim().toLowerCase();
    if (q.isEmpty) return _semuaBahanBaku;
    return _semuaBahanBaku
        .where((b) =>
            b.nama.toLowerCase().contains(q) ||
            b.satuanTerkecil.toLowerCase().contains(q))
        .toList();
  }

  Widget _buildThumbnailProduk(String? gambarPath, {double size = 42}) {
    final isUrl = gambarPath != null &&
        (gambarPath.startsWith('http://') || gambarPath.startsWith('https://'));
    final isFileLokal = !isUrl &&
        gambarPath != null &&
        gambarPath.isNotEmpty &&
        File(gambarPath).existsSync();

    Widget isiGambar;
    if (isUrl) {
      isiGambar = Image.network(
        gambarPath,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => const Icon(
          Icons.broken_image_outlined,
          size: 20,
          color: Color(0xFF94A3B8),
        ),
      );
    } else if (isFileLokal) {
      isiGambar = Image.file(
        File(gambarPath),
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => const Icon(
          Icons.broken_image_outlined,
          size: 20,
          color: Color(0xFF94A3B8),
        ),
      );
    } else {
      isiGambar = const Icon(
        Icons.inventory_2_outlined,
        size: 20,
        color: Color(0xFF64748B),
      );
    }

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      clipBehavior: Clip.antiAlias,
      child: isiGambar,
    );
  }

  Widget _buildPreviewFotoModal(String? gambarPath) {
    if (gambarPath == null || gambarPath.isEmpty) {
      return const Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.add_photo_alternate_outlined,
              size: 24, color: Color(0xFF94A3B8)),
          SizedBox(height: 2),
          Text('No Foto',
              style: TextStyle(fontSize: 10, color: Color(0xFF94A3B8))),
        ],
      );
    }

    final isUrl =
        gambarPath.startsWith('http://') || gambarPath.startsWith('https://');
    if (isUrl) {
      return Image.network(
        gambarPath,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => const Icon(
          Icons.broken_image_outlined,
          size: 24,
          color: Color(0xFF94A3B8),
        ),
      );
    }

    if (File(gambarPath).existsSync()) {
      return Image.file(
        File(gambarPath),
        fit: BoxFit.cover,
      );
    }

    return const Icon(Icons.inventory_2_outlined,
        size: 24, color: Color(0xFF94A3B8));
  }

  // =========================================================================
  // DIALOG TAMBAH / EDIT BAHAN BAKU GUDANG (MODE KULINER)
  // =========================================================================
  Future<void> _bukaDialogBahanBaku({BahanBakuModel? editBahan}) async {
    if (!_bolehKelolaStok) return;
    final isEdit = editBahan != null;
    final namaCtrl = TextEditingController(text: editBahan?.nama ?? '');
    final stokCtrl = TextEditingController(
      text: editBahan != null
          ? _formatAngkaDesimal(editBahan.stokTersedia)
          : '1000',
    );
    final minCtrl = TextEditingController(
      text: editBahan != null
          ? _formatAngkaDesimal(editBahan.minStok)
          : '500',
    );
    final hargaTotalCtrl = TextEditingController(
      text: editBahan != null
          ? (editBahan.stokTersedia * editBahan.hargaPerSatuan)
              .round()
              .toString()
          : '',
    );
    String satuanTerpilih = editBahan?.satuanTerkecil ?? 'gram';
    const opsiSatuanBahan = ['gram', 'ml', 'pcs', 'butir', 'porsi', 'lembar'];

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AlertDialog(
            backgroundColor: Colors.white,
            insetPadding:
                const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            title: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF7ED),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.soup_kitchen_outlined,
                      size: 20, color: Color(0xFFF26E11)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    isEdit
                        ? 'Edit Stok Bahan Baku'
                        : 'Tambah Bahan Baku Dapur',
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: 430,
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Gunakan satuan terkecil (gram / ml / pcs) agar mudah ditakar pada resep tiap porsi menu.',
                      style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                    ),
                    const SizedBox(height: 14),
                    const Text('Nama Bahan Baku *',
                        style: TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    TextField(
                      controller: namaCtrl,
                      decoration: InputDecoration(
                        hintText: 'Contoh: Beras Pandan, Telur Ayam, Susu UHT',
                        isDense: true,
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 1,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Saldo Stok',
                                  style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600)),
                              const SizedBox(height: 6),
                              TextField(
                                controller: stokCtrl,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                        decimal: true),
                                decoration: InputDecoration(
                                  hintText: '10000',
                                  isDense: true,
                                  contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 12),
                                  border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(10)),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 1,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Satuan Takar',
                                  style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600)),
                              const SizedBox(height: 6),
                              DropdownButtonFormField<String>(
                                isExpanded: true,
                                initialValue:
                                    opsiSatuanBahan.contains(satuanTerpilih)
                                        ? satuanTerpilih
                                        : 'gram',
                                decoration: InputDecoration(
                                  isDense: true,
                                  contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 10),
                                  border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(10)),
                                ),
                                items: opsiSatuanBahan
                                    .map((s) => DropdownMenuItem(
                                        value: s,
                                        child: Text(
                                          s,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(fontSize: 13),
                                        )))
                                    .toList(),
                                onChanged: (v) {
                                  if (v != null) {
                                    setDialogState(() => satuanTerpilih = v);
                                  }
                                },
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Total Nilai Beli (Rp)',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600)),
                              const SizedBox(height: 6),
                              TextField(
                                controller: hargaTotalCtrl,
                                keyboardType: TextInputType.number,
                                decoration: InputDecoration(
                                  hintText: 'Contoh: 140000',
                                  isDense: true,
                                  contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 12),
                                  border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(10)),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Batas Min ($satuanTerpilih)',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600)),
                              const SizedBox(height: 6),
                              TextField(
                                controller: minCtrl,
                                keyboardType: TextInputType.number,
                                decoration: InputDecoration(
                                  isDense: true,
                                  contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 12),
                                  border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(10)),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Batal',
                    style: TextStyle(color: Color(0xFF64748B))),
              ),
              ElevatedButton.icon(
                onPressed: () async {
                  final nama = namaCtrl.text.trim();
                  if (nama.isEmpty) return;

                  final stokVal =
                      double.tryParse(stokCtrl.text.replaceAll(',', '.')) ??
                          0.0;
                  final minVal =
                      double.tryParse(minCtrl.text.replaceAll(',', '.')) ??
                          0.0;
                  final totalNilai =
                      double.tryParse(hargaTotalCtrl.text.trim()) ?? 0.0;
                  final hargaPerUnit = stokVal > 0
                      ? (totalNilai / stokVal)
                      : (editBahan?.hargaPerSatuan ?? 0.0);

                  await _resepController.simpanBahanBaku(
                    BahanBakuModel(
                      id: editBahan?.id ??
                          'BHN-${DateTime.now().millisecondsSinceEpoch}',
                      nama: nama,
                      satuanTerkecil: satuanTerpilih,
                      stokTersedia: stokVal,
                      minStok: minVal,
                      hargaPerSatuan: hargaPerUnit,
                    ),
                  );
                  if (!ctx.mounted) return;
                  Navigator.pop(ctx);
                  await _muatData();
                  _tampilkanNotif(
                      'Bahan baku "$nama" berhasil disimpan ke gudang.');
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFF26E11),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
                icon: const Icon(Icons.save_rounded, size: 17),
                label: const Text('Simpan Bahan'),
              ),
            ],
          );
        },
      ),
    );
  }

  // =========================================================================
  // DIALOG ATUR RESEP / BOM PER PRODUK (HITUNG HPP & PORSI SIAP JUAL)
  // =========================================================================
  Future<void> _bukaDialogResepProduk(StokModel produk) async {
    if (!_bolehKelolaStok) return;
    final bahanTersedia = await _resepController.ambilSemuaBahanBaku();
    final ringkasanAwal =
        await _resepController.hitungRingkasanBomProduk(produk.kode);

    final List<KomposisiResepModel> daftarKomposisi =
        List<KomposisiResepModel>.from(ringkasanAwal.komposisi);

    BahanBakuModel? bahanDipilih =
        bahanTersedia.isNotEmpty ? bahanTersedia.first : null;
    final takaranCtrl = TextEditingController(text: '100');
    String? pesanError;

    if (!mounted) return;

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final isMobileDialog = MediaQuery.of(ctx).size.width < 520;
          double totalHpp = 0.0;
          int? minPorsi;
          String? bahanPembatas;

          for (final item in daftarKomposisi) {
            totalHpp += item.biayaBahanPerPorsi;
            final sanggup = item.maksimalPorsiDariBahanIni;
            if (minPorsi == null || sanggup < minPorsi) {
              minPorsi = sanggup;
              bahanPembatas = item.namaBahan;
            }
          }

          final hppBulat = totalHpp.round();
          final porsiSiap = daftarKomposisi.isEmpty ? 0 : (minPorsi ?? 0);

          void tambahBahanKeResep() {
            if (bahanDipilih == null) return;
            final takar =
                double.tryParse(takaranCtrl.text.replaceAll(',', '.')) ?? 0.0;
            if (takar <= 0) {
              setDialogState(
                  () => pesanError = 'Takaran per porsi harus lebih dari 0.');
              return;
            }

            final idxAda = daftarKomposisi
                .indexWhere((e) => e.bahanBakuId == bahanDipilih!.id);
            final itemBaru = KomposisiResepModel(
              kodeProduk: produk.kode,
              bahanBakuId: bahanDipilih!.id,
              namaBahan: bahanDipilih!.nama,
              satuanTerkecil: bahanDipilih!.satuanTerkecil,
              takaranPerPorsi: takar,
              hargaPerSatuan: bahanDipilih!.hargaPerSatuan,
              stokTersedia: bahanDipilih!.stokTersedia,
            );

            setDialogState(() {
              pesanError = null;
              if (idxAda >= 0) {
                daftarKomposisi[idxAda] = itemBaru;
              } else {
                daftarKomposisi.add(itemBaru);
              }
            });
          }

          return AlertDialog(
            backgroundColor: Colors.white,
            insetPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            titlePadding: const EdgeInsets.fromLTRB(20, 16, 12, 8),
            title: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE0F2FE),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.menu_book_rounded,
                      size: 20, color: Color(0xFF0B4B6C)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Resep & Takaran • ${produk.nama}',
                        style: const TextStyle(
                            fontSize: 15, fontWeight: FontWeight.bold),
                      ),
                      const Text(
                        'Otomatis menghitung HPP & porsi siap jual dari sisa bahan baku.',
                        style:
                            TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(ctx),
                  icon: const Icon(Icons.close,
                      size: 20, color: Color(0xFF64748B)),
                ),
              ],
            ),
            content: SizedBox(
              width: 580,
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (pesanError != null) ...[
                      Container(
                        padding: const EdgeInsets.all(10),
                        margin: const EdgeInsets.only(bottom: 10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF2F2),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFFCA5A5)),
                        ),
                        child: Text(pesanError!,
                            style: const TextStyle(
                                fontSize: 12, color: Color(0xFFDC2626))),
                      ),
                    ],
                    if (bahanTersedia.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFF7ED),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFFED7AA)),
                        ),
                        child: const Text(
                          'Gudang Bahan Baku masih kosong. Catat belanja bahan baku dulu di menu "Pembelian & Supplier" atau tambah di tab "Gudang Bahan Baku".',
                          style: TextStyle(
                              fontSize: 12.5, color: Color(0xFF9A3412)),
                        ),
                      )
                    else
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: isMobileDialog
                            ? Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  DropdownButtonFormField<BahanBakuModel>(
                                    initialValue: bahanDipilih,
                                    isExpanded: true,
                                    decoration: InputDecoration(
                                      labelText: 'Pilih Bahan Baku',
                                      filled: true,
                                      fillColor: Colors.white,
                                      isDense: true,
                                      border: OutlineInputBorder(
                                          borderRadius:
                                              BorderRadius.circular(10)),
                                    ),
                                    items: bahanTersedia
                                        .map(
                                          (b) => DropdownMenuItem(
                                            value: b,
                                            child: Text(
                                              '${b.nama} (Stok: ${_formatAngkaDesimal(b.stokTersedia)} ${b.satuanTerkecil})',
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                  fontSize: 12.5),
                                            ),
                                          ),
                                        )
                                        .toList(),
                                    onChanged: (val) => setDialogState(
                                        () => bahanDipilih = val),
                                  ),
                                  const SizedBox(height: 10),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: TextField(
                                          controller: takaranCtrl,
                                          keyboardType: const TextInputType
                                              .numberWithOptions(decimal: true),
                                          decoration: InputDecoration(
                                            labelText:
                                                'Takaran (${bahanDipilih?.satuanTerkecil ?? "gr"})',
                                            filled: true,
                                            fillColor: Colors.white,
                                            isDense: true,
                                            border: OutlineInputBorder(
                                                borderRadius:
                                                    BorderRadius.circular(10)),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      SizedBox(
                                        height: 44,
                                        child: ElevatedButton.icon(
                                          onPressed: tambahBahanKeResep,
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor:
                                                const Color(0xFF0B4B6C),
                                            foregroundColor: Colors.white,
                                            shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(10)),
                                          ),
                                          icon: const Icon(Icons.add_rounded,
                                              size: 17),
                                          label: const Text('Tambah',
                                              style: TextStyle(fontSize: 12)),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              )
                            : Row(
                                children: [
                                  Expanded(
                                    flex: 4,
                                    child: DropdownButtonFormField<
                                        BahanBakuModel>(
                                      initialValue: bahanDipilih,
                                      isExpanded: true,
                                      decoration: InputDecoration(
                                        labelText: 'Pilih Bahan Baku',
                                        filled: true,
                                        fillColor: Colors.white,
                                        isDense: true,
                                        border: OutlineInputBorder(
                                            borderRadius:
                                                BorderRadius.circular(10)),
                                      ),
                                      items: bahanTersedia
                                          .map(
                                            (b) => DropdownMenuItem(
                                              value: b,
                                              child: Text(
                                                '${b.nama} (Stok: ${_formatAngkaDesimal(b.stokTersedia)} ${b.satuanTerkecil})',
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                    fontSize: 12.5),
                                              ),
                                            ),
                                          )
                                          .toList(),
                                      onChanged: (val) => setDialogState(
                                          () => bahanDipilih = val),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    flex: 2,
                                    child: TextField(
                                      controller: takaranCtrl,
                                      keyboardType: const TextInputType
                                          .numberWithOptions(decimal: true),
                                      decoration: InputDecoration(
                                        labelText:
                                            'Takaran (${bahanDipilih?.satuanTerkecil ?? "gr"})',
                                        filled: true,
                                        fillColor: Colors.white,
                                        isDense: true,
                                        border: OutlineInputBorder(
                                            borderRadius:
                                                BorderRadius.circular(10)),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  SizedBox(
                                    height: 42,
                                    child: ElevatedButton.icon(
                                      onPressed: tambahBahanKeResep,
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor:
                                            const Color(0xFF0B4B6C),
                                        foregroundColor: Colors.white,
                                        shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(10)),
                                      ),
                                      icon: const Icon(Icons.add_rounded,
                                          size: 17),
                                      label: const Text('Tambah',
                                          style: TextStyle(fontSize: 12)),
                                    ),
                                  ),
                                ],
                              ),
                      ),
                    const SizedBox(height: 14),
                    const Text(
                      'Komposisi Takaran untuk 1 Porsi Menu:',
                      style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0F172A)),
                    ),
                    const SizedBox(height: 6),
                    if (daftarKomposisi.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: const Text(
                          'Menu ini belum memiliki resep (memakai mode stok manual biasa). Tambahkan bahan baku di atas jika ingin stok & HPP dihitung otomatis.',
                          textAlign: TextAlign.center,
                          style:
                              TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                        ),
                      )
                    else
                      Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Column(
                          children:
                              List.generate(daftarKomposisi.length, (idx) {
                            final item = daftarKomposisi[idx];
                            return Column(
                              children: [
                                if (idx > 0)
                                  const Divider(
                                      height: 1, color: Color(0xFFF1F5F9)),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 9),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              item.namaBahan,
                                              style: const TextStyle(
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.bold),
                                            ),
                                            Text(
                                              'Takaran: ${_formatAngkaDesimal(item.takaranPerPorsi)} ${item.satuanTerkecil} • Sisa gudang: ${_formatAngkaDesimal(item.stokTersedia)} ${item.satuanTerkecil} (cukup ${item.maksimalPorsiDariBahanIni} porsi)',
                                              style: const TextStyle(
                                                  fontSize: 11,
                                                  color: Color(0xFF64748B)),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        _formatRupiah(
                                            item.biayaBahanPerPorsi.round()),
                                        style: const TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.bold,
                                            color: Color(0xFF0F172A)),
                                      ),
                                      const SizedBox(width: 6),
                                      IconButton(
                                        onPressed: () {
                                          setDialogState(() =>
                                              daftarKomposisi.removeAt(idx));
                                        },
                                        icon: const Icon(
                                            Icons.delete_outline_rounded,
                                            size: 18,
                                            color: Color(0xFFDC2626)),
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
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF0FDF4),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFBBF7D0)),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Modal HPP Otomatis / Porsi',
                                  style: TextStyle(
                                      fontSize: 11.5, color: Color(0xFF166534)),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  daftarKomposisi.isEmpty
                                      ? _formatRupiah(produk.modal)
                                      : _formatRupiah(hppBulat),
                                  style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF15803D)),
                                ),
                              ],
                            ),
                          ),
                          Container(
                              width: 1,
                              height: 36,
                              color: const Color(0xFFBBF7D0)),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Kapasitas Siap Jual Saat Ini',
                                  style: TextStyle(
                                      fontSize: 11.5, color: Color(0xFF166534)),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  daftarKomposisi.isEmpty
                                      ? '${produk.stok} ${produk.satuan} (Manual)'
                                      : '$porsiSiap ${produk.satuan}${bahanPembatas != null ? " (batas: $bahanPembatas)" : ""}',
                                  style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF0B4B6C)),
                                ),
                              ],
                            ),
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
                child: const Text('Batal',
                    style: TextStyle(color: Color(0xFF64748B))),
              ),
              ElevatedButton.icon(
                onPressed: () async {
                  await _resepController.simpanResepProduk(
                    kodeProduk: produk.kode,
                    daftarBahan: daftarKomposisi,
                  );

                  if (daftarKomposisi.isNotEmpty) {
                    await _stokController.editStokBarang(
                      itemLama: produk,
                      nama: produk.nama,
                      kategori: produk.kategori,
                      satuan: produk.satuan,
                      modal: hppBulat,
                      jual: produk.jual,
                      stok: porsiSiap,
                      minStok: produk.minStok,
                      gambarBaru: produk.gambar,
                    );
                  }

                  if (!ctx.mounted) return;
                  Navigator.pop(ctx);
                  await _muatData();
                  _tampilkanNotif(
                    daftarKomposisi.isEmpty
                        ? 'Resep untuk "${produk.nama}" dikosongkan (kembali ke stok manual).'
                        : 'Resep "${produk.nama}" disimpan • HPP ${_formatRupiah(hppBulat)} • Siap $porsiSiap ${produk.satuan}.',
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0B4B6C),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
                icon: const Icon(Icons.check_circle_outline_rounded, size: 18),
                label: const Text('Simpan Resep'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _bukaDialogKelolaKategori() async {
    if (!_bolehKelolaStok) return;
    final katBaruCtrl = TextEditingController();
    String? errorKat;

    await showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setStateDialog) {
            return AlertDialog(
              backgroundColor: Colors.white,
              insetPadding:
                  const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18)),
              titlePadding: const EdgeInsets.fromLTRB(22, 18, 16, 10),
              title: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Expanded(
                    child: Text(
                      'Kelola Kategori Produk',
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0A0A0A)),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(Icons.close,
                        size: 20, color: Color(0xFF64748B)),
                  ),
                ],
              ),
              content: SizedBox(
                width: 420,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Sesuaikan kategori produk dengan jenis usaha UMKM Anda.',
                      style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                    ),
                    const SizedBox(height: 14),
                    if (errorKat != null) ...[
                      Text(errorKat!,
                          style: const TextStyle(
                              fontSize: 12, color: Color(0xFFDC2626))),
                      const SizedBox(height: 6),
                    ],
                    Row(
                      children: [
                        Expanded(
                          child: SizedBox(
                            height: 42,
                            child: TextField(
                              controller: katBaruCtrl,
                              style: const TextStyle(fontSize: 13),
                              decoration: InputDecoration(
                                hintText: 'Nama kategori baru...',
                                hintStyle: const TextStyle(
                                    fontSize: 12.5, color: Color(0xFF94A3B8)),
                                contentPadding:
                                    const EdgeInsets.symmetric(horizontal: 12),
                                border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10)),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        SizedBox(
                          height: 42,
                          child: ElevatedButton.icon(
                            onPressed: () async {
                              final err = await _stokController
                                  .tambahKategoriBaru(katBaruCtrl.text);
                              if (err != null) {
                                setStateDialog(() => errorKat = err);
                                return;
                              }
                              katBaruCtrl.clear();
                              errorKat = null;
                              await _muatData();
                              setStateDialog(() {});
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF3C4E4C),
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10)),
                            ),
                            icon: const Icon(Icons.add, size: 18),
                            label: const Text('Tambah',
                                style: TextStyle(fontSize: 12.5)),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    const Divider(height: 1),
                    const SizedBox(height: 10),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 240),
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: _daftarKategoriDb.length,
                        separatorBuilder: (_, _) =>
                            const Divider(height: 1, color: Color(0xFFF1F5F9)),
                        itemBuilder: (_, i) {
                          final kat = _daftarKategoriDb[i];
                          return ListTile(
                            dense: true,
                            contentPadding:
                                const EdgeInsets.symmetric(horizontal: 4),
                            title: Text(
                              kat.nama,
                              style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF1E293B)),
                            ),
                            trailing: IconButton(
                              tooltip: 'Hapus Kategori',
                              icon: const Icon(Icons.delete_outline,
                                  size: 18, color: Color(0xFF94A3B8)),
                              onPressed: (_daftarKategoriDb.length <= 1 ||
                                      kat.id == null)
                                  ? null
                                  : () async {
                                      await _stokController
                                          .hapusKategori(kat.id!);
                                      await _muatData();
                                      setStateDialog(() {});
                                    },
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _bukaDialogUbahStok(StokModel item,
      {required bool isTambah}) async {
    if (!_bolehKelolaStok) return;
    final qtyCtrl = TextEditingController(text: '1');
    String? errorText;

    await showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setStateDialog) {
            return AlertDialog(
              backgroundColor: Colors.white,
              insetPadding:
                  const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18)),
              title: Text(
                isTambah ? 'Tambah Stok Produk' : 'Kurangi Stok Produk',
                style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF0A0A0A)),
              ),
              content: SizedBox(
                width: 360,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.nama,
                      style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF1E293B)),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Kode: ${item.kode}  •  Sisa saat ini: ${item.stok} ${item.satuan}',
                      style: const TextStyle(
                          fontSize: 12, color: Color(0xFF64748B)),
                    ),
                    const SizedBox(height: 16),
                    if (errorText != null) ...[
                      Text(errorText!,
                          style: const TextStyle(
                              fontSize: 12, color: Color(0xFFDC2626))),
                      const SizedBox(height: 8),
                    ],
                    Text(
                      isTambah
                          ? 'Jumlah (${item.satuan}) yang ditambahkan:'
                          : 'Jumlah (${item.satuan}) yang dikurangi:',
                      style: const TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: qtyCtrl,
                      keyboardType: TextInputType.number,
                      autofocus: true,
                      decoration: InputDecoration(
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10)),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 12),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Batal',
                      style: TextStyle(color: Color(0xFF475569))),
                ),
                ElevatedButton(
                  onPressed: () async {
                    final qty = int.tryParse(qtyCtrl.text) ?? 0;
                    if (qty <= 0) {
                      setStateDialog(() => errorText =
                          'Masukkan jumlah minimal 1 ${item.satuan}.');
                      return;
                    }
                    await SheetsSyncService.instance
                        .tarikDataDariSheets(paksa: true);
                    final stokTerbaruList =
                        await _stokController.ambilSemuaStok();
                    final itemTerbaru = stokTerbaruList.firstWhere(
                      (s) => s.kode == item.kode,
                      orElse: () => item,
                    );

                    final err = await _stokController.ubahStok(
                        itemTerbaru, isTambah ? qty : -qty);
                    if (err != null) {
                      setStateDialog(() => errorText = err);
                      return;
                    }
                    if (ctx.mounted) Navigator.pop(ctx);
                    await _muatData();
                    _tampilkanNotif(
                      isTambah
                          ? 'Stok "${itemTerbaru.nama}" berhasil ditambah +$qty ${itemTerbaru.satuan}.'
                          : 'Stok "${itemTerbaru.nama}" dikurangi -$qty ${itemTerbaru.satuan}.',
                      isError: !isTambah,
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isTambah
                        ? const Color(0xFF059669)
                        : const Color(0xFFDC2626),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                  child: Text(isTambah ? 'Tambah Stok' : 'Kurangi Stok'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _konfirmasiHapusProduk(StokModel item) async {
    if (!_bolehKelolaStok) return;
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Hapus Produk?',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        content: Text(
          'Produk "${item.nama}" (${item.kode}) akan dihapus permanen dari inventaris.',
          style: const TextStyle(fontSize: 13, color: Color(0xFF475569)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child:
                const Text('Batal', style: TextStyle(color: Color(0xFF475569))),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              await SheetsSyncService.instance.tarikDataDariSheets(paksa: true);
              await _stokController.hapusStokBarang(item);
              await _muatData();
              _tampilkanNotif(
                  'Produk "${item.nama}" telah dihapus dari inventaris.',
                  isError: true);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text('Ya, Hapus'),
          ),
        ],
      ),
    );
  }

  Future<void> _bukaModalFormProduk({StokModel? itemEdit}) async {
    if (!_bolehKelolaStok) return;
    final isEdit = itemEdit != null;
    final namaCtrl = TextEditingController(text: itemEdit?.nama ?? '');
    final modalCtrl = TextEditingController(
      text: itemEdit != null ? itemEdit.modal.toString() : '',
    );
    final jualCtrl = TextEditingController(
      text: itemEdit != null ? itemEdit.jual.toString() : '',
    );
    final stokCtrl = TextEditingController(
      text: itemEdit != null ? itemEdit.stok.toString() : '10',
    );
    final minStokCtrl = TextEditingController(
      text: itemEdit != null ? itemEdit.minStok.toString() : '5',
    );

    final listNamaKat = _daftarKategoriDb.map((e) => e.nama).toList();
    if (isEdit &&
        itemEdit.kategori.isNotEmpty &&
        !listNamaKat.contains(itemEdit.kategori)) {
      listNamaKat.insert(0, itemEdit.kategori);
    }
    String kategoriModal = isEdit
        ? itemEdit.kategori
        : (listNamaKat.isNotEmpty ? listNamaKat.first : 'Umum');

    final listSatuanModal = List<String>.from(_opsiSatuan);
    if (isEdit &&
        itemEdit.satuan.isNotEmpty &&
        !listSatuanModal.contains(itemEdit.satuan)) {
      listSatuanModal.insert(0, itemEdit.satuan);
    }
    String satuanModal = isEdit ? itemEdit.satuan : listSatuanModal.first;

    String? pathGambarTerpilih = itemEdit?.gambar;
    String? errorModal;
    bool sedangMenyimpan = false;

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setStateDialog) {
            final adaGambar =
                pathGambarTerpilih != null && pathGambarTerpilih!.isNotEmpty;
            final isUrlGambar = adaGambar &&
                (pathGambarTerpilih!.startsWith('http://') ||
                    pathGambarTerpilih!.startsWith('https://'));

            return AlertDialog(
              backgroundColor: Colors.white,
              insetPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18)),
              titlePadding: const EdgeInsets.fromLTRB(22, 18, 16, 10),
              title: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isEdit
                              ? 'Edit Produk / Barang'
                              : 'Tambah Produk / Barang Baru',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF0A0A0A),
                          ),
                        ),
                        if (isEdit) ...[
                          const SizedBox(height: 2),
                          Text(
                            'Kode Produk: ${itemEdit.kode}',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontFamily: 'monospace',
                              color: Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed:
                        sedangMenyimpan ? null : () => Navigator.pop(ctx),
                    icon: const Icon(Icons.close,
                        size: 20, color: Color(0xFF64748B)),
                  ),
                ],
              ),
              content: SizedBox(
                width: 500,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (errorModal != null) ...[
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEE2E2),
                            borderRadius: BorderRadius.circular(8),
                            border:
                                Border.all(color: const Color(0xFFFCA5A5)),
                          ),
                          child: Text(errorModal!,
                              style: const TextStyle(
                                  fontSize: 12, color: Color(0xFFDC2626))),
                        ),
                        const SizedBox(height: 12),
                      ],
                      const Text('Foto Produk (Ditampilkan di Layar Kasir)',
                          style: TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFCBD5E1)),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 68,
                              height: 68,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(10),
                                border:
                                    Border.all(color: const Color(0xFFE2E8F0)),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child:
                                  _buildPreviewFotoModal(pathGambarTerpilih),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    !adaGambar
                                        ? 'Belum ada foto produk dipilih'
                                        : (isUrlGambar
                                            ? 'Foto tersimpan di Google Drive'
                                            : File(pathGambarTerpilih!)
                                                .uri
                                                .pathSegments
                                                .last),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF1E293B),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  const Text(
                                    'Otomatis diunggah ke Google Drive (JPG/PNG)',
                                    style: TextStyle(
                                        fontSize: 11,
                                        color: Color(0xFF64748B)),
                                  ),
                                  const SizedBox(height: 8),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 6,
                                    children: [
                                      SizedBox(
                                        height: 32,
                                        child: OutlinedButton.icon(
                                          onPressed: sedangMenyimpan
                                              ? null
                                              : () async {
                                                  final result =
                                                      await FilePicker.platform
                                                          .pickFiles(
                                                    type: FileType.image,
                                                  );
                                                  if (result != null &&
                                                      result.files.single
                                                              .path !=
                                                          null) {
                                                    setStateDialog(() {
                                                      pathGambarTerpilih =
                                                          result.files.single
                                                              .path;
                                                    });
                                                  }
                                                },
                                          style: OutlinedButton.styleFrom(
                                            foregroundColor:
                                                const Color(0xFF4F46E5),
                                            side: const BorderSide(
                                                color: Color(0xFF4F46E5)),
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 10),
                                            shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(8)),
                                          ),
                                          icon: const Icon(
                                              Icons.folder_open_rounded,
                                              size: 15),
                                          label: Text(
                                            !adaGambar
                                                ? 'Pilih Foto'
                                                : 'Ganti Foto',
                                            style: const TextStyle(
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w600),
                                          ),
                                        ),
                                      ),
                                      if (adaGambar)
                                        SizedBox(
                                          height: 32,
                                          child: TextButton(
                                            onPressed: sedangMenyimpan
                                                ? null
                                                : () => setStateDialog(() =>
                                                    pathGambarTerpilih = null),
                                            style: TextButton.styleFrom(
                                              foregroundColor:
                                                  const Color(0xFFDC2626),
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 8),
                                            ),
                                            child: const Text('Hapus',
                                                style:
                                                    TextStyle(fontSize: 11.5)),
                                          ),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      const Text('Nama Produk / Barang',
                          style: TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 6),
                      TextField(
                        controller: namaCtrl,
                        enabled: !sedangMenyimpan,
                        decoration: InputDecoration(
                          hintText: 'Contoh: Nasi Goreng Spesial / Kopi Susu',
                          hintStyle: const TextStyle(
                              fontSize: 12.5, color: Color(0xFF94A3B8)),
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10)),
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 12),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('Kategori Produk',
                                    style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600)),
                                const SizedBox(height: 6),
                                DropdownButtonFormField<String>(
                                  initialValue: kategoriModal,
                                  isExpanded: true,
                                  items: listNamaKat
                                      .map((k) => DropdownMenuItem(
                                          value: k,
                                          child: Text(k,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                  fontSize: 13))))
                                      .toList(),
                                  onChanged: sedangMenyimpan
                                      ? null
                                      : (v) => setStateDialog(
                                          () => kategoriModal = v!),
                                  decoration: InputDecoration(
                                    border: OutlineInputBorder(
                                        borderRadius:
                                            BorderRadius.circular(10)),
                                    contentPadding: const EdgeInsets.symmetric(
                                        horizontal: 12, vertical: 10),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            flex: 2,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('Satuan',
                                    style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600)),
                                const SizedBox(height: 6),
                                DropdownButtonFormField<String>(
                                  initialValue: satuanModal,
                                  isExpanded: true,
                                  items: listSatuanModal
                                      .map((s) => DropdownMenuItem(
                                          value: s,
                                          child: Text(s,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                  fontSize: 13))))
                                      .toList(),
                                  onChanged: sedangMenyimpan
                                      ? null
                                      : (v) => setStateDialog(
                                          () => satuanModal = v!),
                                  decoration: InputDecoration(
                                    border: OutlineInputBorder(
                                        borderRadius:
                                            BorderRadius.circular(10)),
                                    contentPadding: const EdgeInsets.symmetric(
                                        horizontal: 12, vertical: 10),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          if (_bolehLihatModal) ...[
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('Harga Modal (Rp)',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600)),
                                  const SizedBox(height: 6),
                                  TextField(
                                    controller: modalCtrl,
                                    enabled: !sedangMenyimpan,
                                    keyboardType: TextInputType.number,
                                    decoration: InputDecoration(
                                      hintText: '8000',
                                      border: OutlineInputBorder(
                                          borderRadius:
                                              BorderRadius.circular(10)),
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                              horizontal: 12, vertical: 12),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                          ],
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('Harga Jual (Rp)',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600)),
                                const SizedBox(height: 6),
                                TextField(
                                  controller: jualCtrl,
                                  enabled: !sedangMenyimpan,
                                  keyboardType: TextInputType.number,
                                  decoration: InputDecoration(
                                    hintText: '15000',
                                    border: OutlineInputBorder(
                                        borderRadius:
                                            BorderRadius.circular(10)),
                                    contentPadding: const EdgeInsets.symmetric(
                                        horizontal: 12, vertical: 12),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isEdit
                                      ? 'Sisa Stok ($satuanModal)'
                                      : 'Stok Awal ($satuanModal)',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600),
                                ),
                                const SizedBox(height: 6),
                                TextField(
                                  controller: stokCtrl,
                                  enabled: !sedangMenyimpan,
                                  keyboardType: TextInputType.number,
                                  decoration: InputDecoration(
                                    border: OutlineInputBorder(
                                        borderRadius:
                                            BorderRadius.circular(10)),
                                    contentPadding: const EdgeInsets.symmetric(
                                        horizontal: 12, vertical: 12),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Batas Min ($satuanModal)',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600)),
                                const SizedBox(height: 6),
                                TextField(
                                  controller: minStokCtrl,
                                  enabled: !sedangMenyimpan,
                                  keyboardType: TextInputType.number,
                                  decoration: InputDecoration(
                                    border: OutlineInputBorder(
                                        borderRadius:
                                            BorderRadius.circular(10)),
                                    contentPadding: const EdgeInsets.symmetric(
                                        horizontal: 12, vertical: 12),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed:
                      sedangMenyimpan ? null : () => Navigator.pop(ctx),
                  child: const Text('Batal',
                      style: TextStyle(color: Color(0xFF475569))),
                ),
                ElevatedButton(
                  onPressed: sedangMenyimpan
                      ? null
                      : () async {
                          setStateDialog(() {
                            sedangMenyimpan = true;
                            errorModal = null;
                          });

                          await SheetsSyncService.instance
                              .tarikDataDariSheets(paksa: true);

                          final modalFinal = _bolehLihatModal
                              ? (int.tryParse(modalCtrl.text) ?? 0)
                              : (itemEdit?.modal ?? 0);

                          String? err;
                          if (isEdit) {
                            err = await _stokController.editStokBarang(
                              itemLama: itemEdit,
                              nama: namaCtrl.text,
                              kategori: kategoriModal,
                              satuan: satuanModal,
                              modal: modalFinal,
                              jual: int.tryParse(jualCtrl.text) ?? 0,
                              stok: int.tryParse(stokCtrl.text) ?? 0,
                              minStok: int.tryParse(minStokCtrl.text) ?? 0,
                              gambarBaru: pathGambarTerpilih,
                            );
                          } else {
                            err = await _stokController.tambahStokBarang(
                              nama: namaCtrl.text,
                              kategori: kategoriModal,
                              satuan: satuanModal,
                              modal: modalFinal,
                              jual: int.tryParse(jualCtrl.text) ?? 0,
                              stok: int.tryParse(stokCtrl.text) ?? 0,
                              minStok: int.tryParse(minStokCtrl.text) ?? 0,
                              pathGambarAsal: pathGambarTerpilih,
                            );
                          }

                          if (err != null) {
                            setStateDialog(() {
                              sedangMenyimpan = false;
                              errorModal = err;
                            });
                            return;
                          }

                          if (ctx.mounted) Navigator.pop(ctx);
                          await _muatData();
                          _tampilkanNotif(
                            isEdit
                                ? 'Perubahan produk "${namaCtrl.text.trim()}" berhasil disimpan.'
                                : 'Produk "${namaCtrl.text.trim()}" berhasil ditambahkan ke inventaris.',
                          );
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF4F46E5),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                  child: Text(
                    sedangMenyimpan
                        ? 'Menyimpan...'
                        : (isEdit
                            ? 'Simpan Perubahan'
                            : 'Simpan ke Inventaris'),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildMobileProductCard(StokModel item) {
    final showModalCols = _bolehLihatModal && _tampilkanHargaModal;
    final bom = _isModeKuliner ? _mapBomProduk[item.kode] : null;
    final punyaResep = bom != null && bom.punyaResep;
    final modalEfektif = punyaResep ? bom.hppOtomatis : item.modal;
    final stokEfektif = punyaResep ? bom.porsiSiapJual : item.stok;
    final marginEfektif = item.jual - modalEfektif;
    final kritisEfektif = stokEfektif <= item.minStok;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildThumbnailProduk(item.gambar, size: 48),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.nama,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            item.kode,
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontFamily: 'monospace',
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF64748B),
                            ),
                          ),
                        ),
                        if (punyaResep)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFFE0F2FE),
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: const Text(
                              'RESEP BOM',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF0284C7),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: kritisEfektif
                      ? const Color(0xFFFEE2E2)
                      : const Color(0xFFD1FAE5),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '$stokEfektif ${item.satuan}',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.bold,
                    color: kritisEfektif
                        ? const Color(0xFFDC2626)
                        : const Color(0xFF059669),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFF1F5F9)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Harga Jual',
                          style: TextStyle(
                              fontSize: 10.5, color: Color(0xFF64748B))),
                      const SizedBox(height: 2),
                      Text(
                        _formatRupiah(item.jual),
                        style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF0F172A)),
                      ),
                    ],
                  ),
                ),
                if (showModalCols) ...[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(punyaResep ? 'HPP Resep' : 'Modal (HPP)',
                            style: const TextStyle(
                                fontSize: 10.5, color: Color(0xFF64748B))),
                        const SizedBox(height: 2),
                        Text(
                          _formatRupiah(modalEfektif),
                          style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF334155)),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        const Text('Margin',
                            style: TextStyle(
                                fontSize: 10.5, color: Color(0xFF64748B))),
                        const SizedBox(height: 2),
                        Text(
                          '+${_formatRupiah(marginEfektif)}',
                          style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF059669)),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (_bolehKelolaStok) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                if (_isModeKuliner) ...[
                  Expanded(
                    child: SizedBox(
                      height: 36,
                      child: OutlinedButton.icon(
                        onPressed: () => _bukaDialogResepProduk(item),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF0B4B6C),
                          side: const BorderSide(color: Color(0xFFBAE6FD)),
                          backgroundColor: const Color(0xFFF0F9FF),
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8)),
                        ),
                        icon: const Icon(Icons.menu_book_rounded, size: 15),
                        label: Text(punyaResep ? 'Edit Resep' : 'Atur Resep',
                            style: const TextStyle(
                                fontSize: 11.5, fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                if (!punyaResep) ...[
                  Expanded(
                    child: SizedBox(
                      height: 36,
                      child: OutlinedButton.icon(
                        onPressed: () =>
                            _bukaDialogUbahStok(item, isTambah: true),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF059669),
                          side: const BorderSide(color: Color(0xFFA7F3D0)),
                          backgroundColor:
                              const Color(0xFFECFDF5).withValues(alpha: 0.5),
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8)),
                        ),
                        icon: const Icon(Icons.add_rounded, size: 16),
                        label: const Text('Stok',
                            style: TextStyle(
                                fontSize: 12, fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                SizedBox(
                  width: 38,
                  height: 36,
                  child: OutlinedButton(
                    onPressed: () => _bukaModalFormProduk(itemEdit: item),
                    style: OutlinedButton.styleFrom(
                      padding: EdgeInsets.zero,
                      foregroundColor: const Color(0xFF4F46E5),
                      side: const BorderSide(color: Color(0xFFC7D2FE)),
                      backgroundColor:
                          const Color(0xFFEEF2FF).withValues(alpha: 0.6),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8)),
                    ),
                    child: const Icon(Icons.edit_outlined, size: 17),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 38,
                  height: 36,
                  child: OutlinedButton(
                    onPressed: () => _konfirmasiHapusProduk(item),
                    style: OutlinedButton.styleFrom(
                      padding: EdgeInsets.zero,
                      foregroundColor: const Color(0xFF64748B),
                      side: const BorderSide(color: Color(0xFFE2E8F0)),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8)),
                    ),
                    child: const Icon(Icons.delete_outline_rounded, size: 18),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildTabKulinerSelector({bool isCompact = false}) {
    if (!_isModeKuliner) return const SizedBox.shrink();

    Widget buildTabItem({
      required int index,
      required IconData icon,
      required String label,
      required Color activeColor,
    }) {
      final isActive = _tabKuliner == index;
      return InkWell(
        onTap: () => setState(() => _tabKuliner = index),
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: isCompact ? 8 : 16,
            vertical: 9,
          ),
          decoration: BoxDecoration(
            color: isActive ? activeColor : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: isCompact ? MainAxisSize.max : MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 16,
                color: isActive ? Colors.white : const Color(0xFF475569),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: isCompact ? 11.5 : 12.5,
                    fontWeight: FontWeight.bold,
                    color: isActive ? Colors.white : const Color(0xFF475569),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        mainAxisSize: isCompact ? MainAxisSize.max : MainAxisSize.min,
        children: [
          if (isCompact) ...[
            Expanded(
              child: buildTabItem(
                index: 0,
                icon: Icons.restaurant_menu_rounded,
                label: 'Produk (${_semuaStok.length})',
                activeColor: const Color(0xFF0B4B6C),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: buildTabItem(
                index: 1,
                icon: Icons.soup_kitchen_rounded,
                label: 'Bahan Baku (${_semuaBahanBaku.length})',
                activeColor: const Color(0xFFF26E11),
              ),
            ),
          ] else ...[
            buildTabItem(
              index: 0,
              icon: Icons.restaurant_menu_rounded,
              label: 'Menu & Produk Jual (${_semuaStok.length})',
              activeColor: const Color(0xFF0B4B6C),
            ),
            const SizedBox(width: 6),
            buildTabItem(
              index: 1,
              icon: Icons.soup_kitchen_rounded,
              label: 'Gudang Bahan Baku (${_semuaBahanBaku.length})',
              activeColor: const Color(0xFFF26E11),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDaftarBahanBakuPanel({required bool isScrollable}) {
    final listBahan = _bahanBakuTersaring;
    if (listBahan.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF7ED),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.soup_kitchen_outlined,
                    size: 28, color: Color(0xFFF26E11)),
              ),
              const SizedBox(height: 14),
              const Text(
                'Gudang Bahan Baku Masih Kosong',
                style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF0A0A0A)),
              ),
              const SizedBox(height: 4),
              const Text(
                'Catat belanja bahan baku di menu "Pembelian & Supplier" atau klik "+ Bahan Baku" untuk mengisi saldo gudang.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      padding: EdgeInsets.all(isScrollable ? 16 : 12),
      shrinkWrap: !isScrollable,
      physics: isScrollable
          ? const AlwaysScrollableScrollPhysics()
          : const NeverScrollableScrollPhysics(),
      itemCount: listBahan.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final b = listBahan[index];

        final badgeStok = Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: b.isKritis
                ? const Color(0xFFFEE2E2)
                : const Color(0xFFD1FAE5),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            '${_formatAngkaDesimal(b.stokTersedia)} ${b.satuanTerkecil}',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.bold,
              color: b.isKritis
                  ? const Color(0xFFDC2626)
                  : const Color(0xFF059669),
            ),
          ),
        );

        final iconBox = Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: b.isKritis
                ? const Color(0xFFFEE2E2)
                : const Color(0xFFFFF7ED),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(
            Icons.scale_outlined,
            size: 20,
            color: b.isKritis
                ? const Color(0xFFDC2626)
                : const Color(0xFFF26E11),
          ),
        );

        // MODE HP (isScrollable == false)
        if (!isScrollable) {
          return Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: b.isKritis
                    ? const Color(0xFFFCA5A5)
                    : const Color(0xFFE2E8F0),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    iconBox,
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            b.nama,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          const SizedBox(height: 6),
                          badgeStok,
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Harga Modal: ${_formatRupiah(b.hargaPerSatuan.round())} / ${b.satuanTerkecil}',
                        style: const TextStyle(
                            fontSize: 11.5, color: Color(0xFF475569)),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Nilai Aset Sisa: ${_formatRupiah(b.nilaiAsetTersisa)}',
                        style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF0F172A)),
                      ),
                    ],
                  ),
                ),
                if (_bolehKelolaStok) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: 36,
                          child: OutlinedButton.icon(
                            onPressed: () =>
                                _bukaDialogBahanBaku(editBahan: b),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFF0B4B6C),
                              side: const BorderSide(color: Color(0xFFBAE6FD)),
                              backgroundColor: const Color(0xFFF0F9FF),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8)),
                            ),
                            icon: const Icon(Icons.edit_outlined, size: 15),
                            label: const Text('Edit Bahan',
                                style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 38,
                        height: 36,
                        child: OutlinedButton(
                          onPressed: () async {
                            await _resepController.hapusBahanBaku(b.id);
                            await _muatData();
                            _tampilkanNotif('Bahan baku "${b.nama}" dihapus.',
                                isError: true);
                          },
                          style: OutlinedButton.styleFrom(
                            padding: EdgeInsets.zero,
                            foregroundColor: const Color(0xFF64748B),
                            side: const BorderSide(color: Color(0xFFE2E8F0)),
                            backgroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8)),
                          ),
                          child: const Icon(Icons.delete_outline_rounded,
                              size: 18),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          );
        }

        // MODE DESKTOP / TABLET
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: b.isKritis
                  ? const Color(0xFFFCA5A5)
                  : const Color(0xFFE2E8F0),
            ),
          ),
          child: Row(
            children: [
              iconBox,
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      b.nama,
                      style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0F172A)),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Harga Modal: ${_formatRupiah(b.hargaPerSatuan.round())} / ${b.satuanTerkecil}  •  Nilai Aset Sisa: ${_formatRupiah(b.nilaiAsetTersisa)}',
                      style: const TextStyle(
                          fontSize: 11.5, color: Color(0xFF64748B)),
                    ),
                  ],
                ),
              ),
              badgeStok,
              if (_bolehKelolaStok) ...[
                const SizedBox(width: 8),
                IconButton(
                  tooltip: 'Edit Bahan Baku',
                  onPressed: () => _bukaDialogBahanBaku(editBahan: b),
                  icon: const Icon(Icons.edit_outlined,
                      size: 18, color: Color(0xFF0B4B6C)),
                ),
                IconButton(
                  tooltip: 'Hapus Bahan Baku',
                  onPressed: () async {
                    await _resepController.hapusBahanBaku(b.id);
                    await _muatData();
                    _tampilkanNotif('Bahan baku "${b.nama}" dihapus.',
                        isError: true);
                  },
                  icon: const Icon(Icons.delete_outline_rounded,
                      size: 18, color: Color(0xFF94A3B8)),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final listTampil = _stokTersaring;
    final listNamaKat = _daftarKategoriDb.map((e) => e.nama).toList();
    final showModalCols = _bolehLihatModal && _tampilkanHargaModal;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompact = constraints.maxWidth < 940;

        final searchField = SizedBox(
          height: 42,
          child: TextField(
            onChanged: (val) => setState(() => _kataKunci = val),
            style: const TextStyle(fontSize: 13),
            decoration: InputDecoration(
              hintText: _tabKuliner == 1
                  ? 'Cari nama bahan baku...'
                  : 'Cari nama produk, merk, atau kode...',
              hintStyle:
                  const TextStyle(fontSize: 12.5, color: Color(0xFF94A3B8)),
              prefixIcon:
                  const Icon(Icons.search, size: 19, color: Color(0xFF94A3B8)),
              contentPadding: const EdgeInsets.symmetric(horizontal: 14),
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
        );

        final dropdownKategori = Container(
          height: 42,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFCBD5E1)),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: _kategoriTerpilih,
              isExpanded: isCompact,
              icon: const Icon(Icons.keyboard_arrow_down_rounded,
                  color: Color(0xFF334155)),
              items: ['Semua', ...listNamaKat]
                  .map((k) => DropdownMenuItem(
                        value: k,
                        child: Text(
                          k == 'Semua' ? 'Semua kategori' : k,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                            color: Color(0xFF1E293B),
                          ),
                        ),
                      ))
                  .toList(),
              onChanged: (val) => setState(() => _kategoriTerpilih = val!),
            ),
          ),
        );

        final btnKategori = SizedBox(
          height: 42,
          child: OutlinedButton.icon(
            onPressed: _bukaDialogKelolaKategori,
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFF3C4E4C),
              side: const BorderSide(color: Color(0xFFCBD5E1)),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
            icon: const Icon(Icons.category_outlined, size: 17),
            label: const Text('Kategori',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
          ),
        );

        final btnToggleModal = SizedBox(
          height: 42,
          child: OutlinedButton.icon(
            onPressed: () =>
                setState(() => _tampilkanHargaModal = !_tampilkanHargaModal),
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFF1E293B),
              side: const BorderSide(color: Color(0xFFCBD5E1)),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
            icon: Icon(
              _tampilkanHargaModal
                  ? Icons.visibility_outlined
                  : Icons.visibility_off_outlined,
              size: 18,
              color: _tampilkanHargaModal
                  ? const Color(0xFF4F46E5)
                  : const Color(0xFFDC2626),
            ),
            label: Text(
              _tampilkanHargaModal ? 'Sembunyikan modal' : 'Tampilkan modal',
              style:
                  const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500),
            ),
          ),
        );

        final btnTambahProduk = SizedBox(
          height: 42,
          child: ElevatedButton.icon(
            onPressed: _tabKuliner == 1
                ? () => _bukaDialogBahanBaku()
                : () => _bukaModalFormProduk(),
            style: ElevatedButton.styleFrom(
              backgroundColor: _tabKuliner == 1
                  ? const Color(0xFFF26E11)
                  : const Color(0xFF4F46E5),
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
            icon: const Icon(Icons.add_circle_outline, size: 18),
            label: Text(
              _tabKuliner == 1 ? 'Tambah bahan baku' : 'Tambah produk',
              style:
                  const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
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
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: _notifIsError
                        ? const Color(0xFFFEF2F2)
                        : const Color(0xFFECFDF5),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _notifIsError
                          ? const Color(0xFFFCA5A5)
                          : const Color(0xFF6EE7B7),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        _notifIsError
                            ? Icons.info_outline_rounded
                            : Icons.check_circle_outline_rounded,
                        size: 20,
                        color: _notifIsError
                            ? const Color(0xFFDC2626)
                            : const Color(0xFF059669),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _notifPesan!,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: _notifIsError
                                ? const Color(0xFF991B1B)
                                : const Color(0xFF065F46),
                          ),
                        ),
                      ),
                      InkWell(
                        onTap: () => setState(() => _notifPesan = null),
                        borderRadius: BorderRadius.circular(6),
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Icon(
                            Icons.close_rounded,
                            size: 18,
                            color: _notifIsError
                                ? const Color(0xFFDC2626)
                                : const Color(0xFF059669),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
        );

        if (isCompact) {
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Manajemen Produk & Stok',
                  style: TextStyle(
                    fontSize: 18.5,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF0A0A0A),
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(Icons.calendar_today_outlined,
                        size: 15, color: Color(0xFF334155)),
                    const SizedBox(width: 6),
                    Text(
                      _tanggalHariIni,
                      style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: Color(0xFF334155)),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                _buildTabKulinerSelector(isCompact: true),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.04),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      searchField,
                      if (_tabKuliner == 0) ...[
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(child: dropdownKategori),
                            if (_bolehKelolaStok) ...[
                              const SizedBox(width: 8),
                              btnKategori,
                            ],
                          ],
                        ),
                        if (_bolehLihatModal) ...[
                          const SizedBox(height: 10),
                          btnToggleModal,
                        ],
                      ],
                      if (_bolehKelolaStok) ...[
                        const SizedBox(height: 10),
                        btnTambahProduk,
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                notifBanner,
                if (_isLoading)
                  const Padding(
                    padding: EdgeInsets.all(32),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (_tabKuliner == 1)
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: _buildDaftarBahanBakuPanel(isScrollable: false),
                  )
                else if (listTampil.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(28),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Column(
                      children: [
                        Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            color: const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Icon(Icons.inventory_2_outlined,
                              size: 26, color: Color(0xFF64748B)),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Belum Ada Data Produk',
                          style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF0A0A0A)),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _bolehKelolaStok
                              ? 'Ketuk tombol "Tambah produk" di atas untuk menginput inventaris.'
                              : 'Belum ada data produk yang terdaftar di inventaris.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              fontSize: 12, color: Color(0xFF64748B)),
                        ),
                      ],
                    ),
                  )
                else
                  ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: listTampil.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, index) =>
                        _buildMobileProductCard(listTampil[index]),
                  ),
              ],
            ),
          );
        }

        final targetHeight =
            constraints.maxHeight > 640 ? constraints.maxHeight : 640.0;

        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(28, 24, 28, 24),
          child: SizedBox(
            height: targetHeight - 48,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Expanded(
                      child: Text(
                        'Manajemen Produk & Stok',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0A0A0A),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.calendar_today_outlined,
                            size: 17, color: Color(0xFF334155)),
                        const SizedBox(width: 8),
                        Text(
                          _tanggalHariIni,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: Color(0xFF334155),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Align(
                  alignment: Alignment.centerLeft,
                  child: _buildTabKulinerSelector(),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.04),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Expanded(child: searchField),
                      if (_tabKuliner == 0) ...[
                        const SizedBox(width: 12),
                        dropdownKategori,
                        if (_bolehKelolaStok) ...[
                          const SizedBox(width: 10),
                          btnKategori,
                        ],
                        if (_bolehLihatModal) ...[
                          const SizedBox(width: 10),
                          btnToggleModal,
                        ],
                      ],
                      if (_bolehKelolaStok) ...[
                        const SizedBox(width: 10),
                        btnTambahProduk,
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                notifBanner,
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.04),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: _tabKuliner == 1
                        ? (_isLoading
                            ? const Center(child: CircularProgressIndicator())
                            : _buildDaftarBahanBakuPanel(isScrollable: true))
                        : Column(
                            children: [
                              Container(
                                color: const Color(0xFFF8FAFC),
                                padding: const EdgeInsets.symmetric(
                                    vertical: 14, horizontal: 18),
                                child: Row(
                                  children: [
                                    const Expanded(
                                      flex: 4,
                                      child: Text(
                                        'PRODUK & KODE',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold,
                                          letterSpacing: 0.3,
                                          color: Color(0xFF475569),
                                        ),
                                      ),
                                    ),
                                    const Expanded(
                                      flex: 3,
                                      child: Center(
                                        child: Text(
                                          'KATEGORI / RESEP',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                            letterSpacing: 0.3,
                                            color: Color(0xFF475569),
                                          ),
                                        ),
                                      ),
                                    ),
                                    if (showModalCols)
                                      const Expanded(
                                        flex: 2,
                                        child: Center(
                                          child: Text(
                                            'MODAL (HPP)',
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                              letterSpacing: 0.3,
                                              color: Color(0xFF475569),
                                            ),
                                          ),
                                        ),
                                      ),
                                    const Expanded(
                                      flex: 2,
                                      child: Center(
                                        child: Text(
                                          'HARGA JUAL',
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                            letterSpacing: 0.3,
                                            color: Color(0xFF475569),
                                          ),
                                        ),
                                      ),
                                    ),
                                    if (showModalCols)
                                      const Expanded(
                                        flex: 2,
                                        child: Center(
                                          child: Text(
                                            'MARGIN',
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                              letterSpacing: 0.3,
                                              color: Color(0xFF475569),
                                            ),
                                          ),
                                        ),
                                      ),
                                    const Expanded(
                                      flex: 2,
                                      child: Center(
                                        child: Text(
                                          'SISA / SIAP JUAL',
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                            letterSpacing: 0.3,
                                            color: Color(0xFF475569),
                                          ),
                                        ),
                                      ),
                                    ),
                                    if (_bolehKelolaStok)
                                      const Expanded(
                                        flex: 4,
                                        child: Center(
                                          child: Text(
                                            'AKSI',
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                              letterSpacing: 0.3,
                                              color: Color(0xFF475569),
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              const Divider(
                                  height: 1, color: Color(0xFFE2E8F0)),
                              Expanded(
                                child: _isLoading
                                    ? const Center(
                                        child: CircularProgressIndicator())
                                    : listTampil.isEmpty
                                        ? Center(
                                            child: Column(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Container(
                                                  width: 56,
                                                  height: 56,
                                                  decoration: BoxDecoration(
                                                    color:
                                                        const Color(0xFFF1F5F9),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            14),
                                                  ),
                                                  child: const Icon(
                                                      Icons
                                                          .inventory_2_outlined,
                                                      size: 28,
                                                      color: Color(0xFF64748B)),
                                                ),
                                                const SizedBox(height: 14),
                                                const Text(
                                                  'Belum Ada Data Produk',
                                                  style: TextStyle(
                                                      fontSize: 15,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      color: Color(0xFF0A0A0A)),
                                                ),
                                                const SizedBox(height: 4),
                                                Text(
                                                  _bolehKelolaStok
                                                      ? 'Klik tombol "Tambah produk" di kanan atas untuk mulai menginput inventaris.'
                                                      : 'Belum ada data produk yang terdaftar di inventaris.',
                                                  style: const TextStyle(
                                                      fontSize: 12.5,
                                                      color: Color(0xFF64748B)),
                                                ),
                                              ],
                                            ),
                                          )
                                        : ListView.separated(
                                            itemCount: listTampil.length,
                                            separatorBuilder: (_, _) =>
                                                const Divider(
                                                    height: 1,
                                                    color: Color(0xFFF1F5F9)),
                                            itemBuilder: (context, index) {
                                              final item = listTampil[index];
                                              final bom = _isModeKuliner
                                                  ? _mapBomProduk[item.kode]
                                                  : null;
                                              final punyaResep = bom != null &&
                                                  bom.punyaResep;
                                              final modalEfektif = punyaResep
                                                  ? bom.hppOtomatis
                                                  : item.modal;
                                              final stokEfektif = punyaResep
                                                  ? bom.porsiSiapJual
                                                  : item.stok;
                                              final marginEfektif =
                                                  item.jual - modalEfektif;
                                              final kritisEfektif =
                                                  stokEfektif <= item.minStok;

                                              return Material(
                                                color: Colors.white,
                                                child: InkWell(
                                                  onTap: _bolehKelolaStok
                                                      ? () =>
                                                          _bukaModalFormProduk(
                                                              itemEdit: item)
                                                      : null,
                                                  hoverColor:
                                                      const Color(0xFFF8FAFC),
                                                  child: Padding(
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                        vertical: 12,
                                                        horizontal: 18),
                                                    child: Row(
                                                      children: [
                                                        Expanded(
                                                          flex: 4,
                                                          child: Row(
                                                            children: [
                                                              _buildThumbnailProduk(
                                                                  item.gambar),
                                                              const SizedBox(
                                                                  width: 10),
                                                              Expanded(
                                                                child: Column(
                                                                  crossAxisAlignment:
                                                                      CrossAxisAlignment
                                                                          .start,
                                                                  children: [
                                                                    Text(
                                                                      item.nama,
                                                                      maxLines:
                                                                          1,
                                                                      overflow:
                                                                          TextOverflow
                                                                              .ellipsis,
                                                                      style:
                                                                          const TextStyle(
                                                                        fontSize:
                                                                            13,
                                                                        fontWeight:
                                                                            FontWeight.bold,
                                                                        color: Color(
                                                                            0xFF0F172A),
                                                                      ),
                                                                    ),
                                                                    const SizedBox(
                                                                        height:
                                                                            4),
                                                                    Container(
                                                                      padding: const EdgeInsets
                                                                          .symmetric(
                                                                          horizontal:
                                                                              6,
                                                                          vertical:
                                                                              2),
                                                                      decoration:
                                                                          BoxDecoration(
                                                                        color: const Color(
                                                                            0xFFF1F5F9),
                                                                        borderRadius:
                                                                            BorderRadius.circular(4),
                                                                      ),
                                                                      child:
                                                                          Text(
                                                                        item.kode,
                                                                        style:
                                                                            const TextStyle(
                                                                          fontSize:
                                                                              10.5,
                                                                          fontFamily:
                                                                              'monospace',
                                                                          fontWeight:
                                                                              FontWeight.w600,
                                                                          color:
                                                                              Color(0xFF64748B),
                                                                        ),
                                                                      ),
                                                                    ),
                                                                  ],
                                                                ),
                                                              ),
                                                            ],
                                                          ),
                                                        ),
                                                        Expanded(
                                                          flex: 3,
                                                          child: Column(
                                                            mainAxisSize:
                                                                MainAxisSize
                                                                    .min,
                                                            children: [
                                                              Container(
                                                                margin: const EdgeInsets
                                                                    .symmetric(
                                                                    horizontal:
                                                                        4),
                                                                padding: const EdgeInsets
                                                                    .symmetric(
                                                                    horizontal:
                                                                        8,
                                                                    vertical:
                                                                        4),
                                                                decoration:
                                                                    BoxDecoration(
                                                                  color: const Color(
                                                                      0xFFF8FAFC),
                                                                  borderRadius:
                                                                      BorderRadius
                                                                          .circular(
                                                                              6),
                                                                  border: Border.all(
                                                                      color: const Color(
                                                                          0xFFE2E8F0)),
                                                                ),
                                                                child: Text(
                                                                  item.kategori
                                                                      .toUpperCase(),
                                                                  maxLines: 1,
                                                                  overflow:
                                                                      TextOverflow
                                                                          .ellipsis,
                                                                  textAlign:
                                                                      TextAlign
                                                                          .center,
                                                                  style:
                                                                      const TextStyle(
                                                                    fontSize:
                                                                        10.5,
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .w600,
                                                                    color: Color(
                                                                        0xFF475569),
                                                                  ),
                                                                ),
                                                              ),
                                                              if (punyaResep) ...[
                                                                const SizedBox(
                                                                    height: 4),
                                                                Container(
                                                                  padding: const EdgeInsets
                                                                      .symmetric(
                                                                      horizontal:
                                                                          7,
                                                                      vertical:
                                                                          2),
                                                                  decoration:
                                                                      BoxDecoration(
                                                                    color: const Color(
                                                                        0xFFE0F2FE),
                                                                    borderRadius:
                                                                        BorderRadius.circular(
                                                                            5),
                                                                  ),
                                                                  child: Text(
                                                                    'BOM • ${bom.komposisi.length} bahan',
                                                                    style:
                                                                        const TextStyle(
                                                                      fontSize:
                                                                          9.5,
                                                                      fontWeight:
                                                                          FontWeight
                                                                              .bold,
                                                                      color: Color(
                                                                          0xFF0284C7),
                                                                    ),
                                                                  ),
                                                                ),
                                                              ],
                                                            ],
                                                          ),
                                                        ),
                                                        if (showModalCols)
                                                          Expanded(
                                                            flex: 2,
                                                            child: Center(
                                                              child: Text(
                                                                _formatRupiah(
                                                                    modalEfektif),
                                                                maxLines: 1,
                                                                overflow:
                                                                    TextOverflow
                                                                        .ellipsis,
                                                                style:
                                                                    const TextStyle(
                                                                  fontSize:
                                                                      12.5,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w600,
                                                                  color: Color(
                                                                      0xFF334155),
                                                                ),
                                                              ),
                                                            ),
                                                          ),
                                                        Expanded(
                                                          flex: 2,
                                                          child: Center(
                                                            child: Text(
                                                              _formatRupiah(
                                                                  item.jual),
                                                              maxLines: 1,
                                                              overflow:
                                                                  TextOverflow
                                                                      .ellipsis,
                                                              style:
                                                                  const TextStyle(
                                                                fontSize: 13,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .bold,
                                                                color: Color(
                                                                    0xFF0F172A),
                                                              ),
                                                            ),
                                                          ),
                                                        ),
                                                        if (showModalCols)
                                                          Expanded(
                                                            flex: 2,
                                                            child: Center(
                                                              child: Text(
                                                                '+${_formatRupiah(marginEfektif)}',
                                                                maxLines: 1,
                                                                overflow:
                                                                    TextOverflow
                                                                        .ellipsis,
                                                                style:
                                                                    const TextStyle(
                                                                  fontSize:
                                                                      12.5,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .bold,
                                                                  color: Color(
                                                                      0xFF059669),
                                                                ),
                                                              ),
                                                            ),
                                                          ),
                                                        Expanded(
                                                          flex: 2,
                                                          child: Column(
                                                            mainAxisSize:
                                                                MainAxisSize
                                                                    .min,
                                                            children: [
                                                              Container(
                                                                padding: const EdgeInsets
                                                                    .symmetric(
                                                                    horizontal:
                                                                        10,
                                                                    vertical:
                                                                        4),
                                                                decoration:
                                                                    BoxDecoration(
                                                                  color: kritisEfektif
                                                                      ? const Color(
                                                                          0xFFFEE2E2)
                                                                      : const Color(
                                                                          0xFFD1FAE5),
                                                                  borderRadius:
                                                                      BorderRadius
                                                                          .circular(
                                                                              20),
                                                                ),
                                                                child: Text(
                                                                  '$stokEfektif ${item.satuan}',
                                                                  maxLines: 1,
                                                                  overflow:
                                                                      TextOverflow
                                                                          .ellipsis,
                                                                  style:
                                                                      TextStyle(
                                                                    fontSize:
                                                                        11.5,
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .bold,
                                                                    color: kritisEfektif
                                                                        ? const Color(
                                                                            0xFFDC2626)
                                                                        : const Color(
                                                                            0xFF059669),
                                                                  ),
                                                                ),
                                                              ),
                                                              if (punyaResep &&
                                                                  bom.bahanPembatas !=
                                                                      null) ...[
                                                                const SizedBox(
                                                                    height: 3),
                                                                Text(
                                                                  'Dari ${bom.bahanPembatas}',
                                                                  maxLines: 1,
                                                                  overflow:
                                                                      TextOverflow
                                                                          .ellipsis,
                                                                  style: const TextStyle(
                                                                      fontSize:
                                                                          9.5,
                                                                      color: Color(
                                                                          0xFF64748B)),
                                                                ),
                                                              ],
                                                            ],
                                                          ),
                                                        ),
                                                        if (_bolehKelolaStok)
                                                          Expanded(
                                                            flex: 4,
                                                            child: Wrap(
                                                              alignment:
                                                                  WrapAlignment
                                                                      .center,
                                                              crossAxisAlignment:
                                                                  WrapCrossAlignment
                                                                      .center,
                                                              spacing: 4,
                                                              runSpacing: 4,
                                                              children: [
                                                                if (_isModeKuliner)
                                                                  Tooltip(
                                                                    message:
                                                                        'Atur Resep / Takaran Bahan Baku (BOM)',
                                                                    child:
                                                                        InkWell(
                                                                      onTap: () =>
                                                                          _bukaDialogResepProduk(
                                                                              item),
                                                                      borderRadius:
                                                                          BorderRadius.circular(
                                                                              8),
                                                                      child:
                                                                          Container(
                                                                        padding: const EdgeInsets
                                                                            .symmetric(
                                                                            horizontal:
                                                                                7,
                                                                            vertical:
                                                                                5),
                                                                        decoration:
                                                                            BoxDecoration(
                                                                          color: punyaResep
                                                                              ? const Color(0xFF0B4B6C)
                                                                              : const Color(0xFFF0F9FF),
                                                                          borderRadius:
                                                                              BorderRadius.circular(8),
                                                                          border: Border.all(
                                                                              color: const Color(0xFFBAE6FD)),
                                                                        ),
                                                                        child:
                                                                            Row(
                                                                          mainAxisSize:
                                                                              MainAxisSize.min,
                                                                          children: [
                                                                            Icon(
                                                                              Icons.menu_book_rounded,
                                                                              size: 13,
                                                                              color: punyaResep ? Colors.white : const Color(0xFF0B4B6C),
                                                                            ),
                                                                            const SizedBox(width: 3),
                                                                            Text(
                                                                              'Resep',
                                                                              style: TextStyle(
                                                                                fontSize: 10.5,
                                                                                fontWeight: FontWeight.bold,
                                                                                color: punyaResep ? Colors.white : const Color(0xFF0B4B6C),
                                                                              ),
                                                                            ),
                                                                          ],
                                                                        ),
                                                                      ),
                                                                    ),
                                                                  ),
                                                                if (!punyaResep)
                                                                  Container(
                                                                    decoration:
                                                                        BoxDecoration(
                                                                      color: Colors
                                                                          .white,
                                                                      borderRadius:
                                                                          BorderRadius.circular(
                                                                              8),
                                                                      border: Border.all(
                                                                          color: const Color(
                                                                              0xFFCBD5E1)),
                                                                    ),
                                                                    clipBehavior:
                                                                        Clip.antiAlias,
                                                                    child: Row(
                                                                      mainAxisSize:
                                                                          MainAxisSize
                                                                              .min,
                                                                      children: [
                                                                        InkWell(
                                                                          onTap: () => _bukaDialogUbahStok(
                                                                              item,
                                                                              isTambah: true),
                                                                          child: const Padding(
                                                                            padding: EdgeInsets.symmetric(
                                                                                horizontal: 6,
                                                                                vertical: 4),
                                                                            child: Text(
                                                                              '+Stok',
                                                                              style: TextStyle(
                                                                                fontSize: 9.5,
                                                                                fontWeight: FontWeight.bold,
                                                                                color: Color(0xFF059669),
                                                                              ),
                                                                            ),
                                                                          ),
                                                                        ),
                                                                        Container(
                                                                          width:
                                                                              1,
                                                                          height:
                                                                              20,
                                                                          color: const Color(
                                                                              0xFFE2E8F0),
                                                                        ),
                                                                        InkWell(
                                                                          onTap: () => _bukaDialogUbahStok(
                                                                              item,
                                                                              isTambah: false),
                                                                          child: const Padding(
                                                                            padding: EdgeInsets.symmetric(
                                                                                horizontal: 6,
                                                                                vertical: 4),
                                                                            child: Text(
                                                                              '-Stok',
                                                                              style: TextStyle(
                                                                                fontSize: 9.5,
                                                                                fontWeight: FontWeight.bold,
                                                                                color: Color(0xFFDC2626),
                                                                              ),
                                                                            ),
                                                                          ),
                                                                        ),
                                                                      ],
                                                                    ),
                                                                  ),
                                                                IconButton(
                                                                  tooltip:
                                                                      'Edit Produk',
                                                                  padding:
                                                                      EdgeInsets
                                                                          .zero,
                                                                  constraints:
                                                                      const BoxConstraints(
                                                                          minWidth:
                                                                              24,
                                                                          minHeight:
                                                                              24),
                                                                  onPressed: () =>
                                                                      _bukaModalFormProduk(
                                                                          itemEdit:
                                                                              item),
                                                                  icon: const Icon(
                                                                      Icons
                                                                          .edit_outlined,
                                                                      size: 16,
                                                                      color: Color(
                                                                          0xFF4F46E5)),
                                                                ),
                                                                IconButton(
                                                                  tooltip:
                                                                      'Hapus Produk',
                                                                  padding:
                                                                      EdgeInsets
                                                                          .zero,
                                                                  constraints:
                                                                      const BoxConstraints(
                                                                          minWidth:
                                                                              24,
                                                                          minHeight:
                                                                              24),
                                                                  onPressed: () =>
                                                                      _konfirmasiHapusProduk(
                                                                          item),
                                                                  icon: const Icon(
                                                                      Icons
                                                                          .delete_outline_rounded,
                                                                      size: 16,
                                                                      color: Color(
                                                                          0xFF94A3B8)),
                                                                ),
                                                              ],
                                                            ),
                                                          ),
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                              );
                                            },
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