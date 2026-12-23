import 'dart:async';
import 'dart:io';
import 'package:material_ui/material_ui.dart';
import '../../controllers/kasir_controller.dart';
import '../../controllers/resep_controller.dart';
import '../../layouts/admin_layout.dart';
import '../../models/jasa_model.dart';
import '../../models/kategori_model.dart';
import '../../models/resep_model.dart';
import '../../models/role_model.dart';
import '../../models/stok_model.dart';
import '../../models/toko_model.dart';
import '../../models/user_model.dart';
import '../../services/sheets_sync_service.dart';
import '../auth/login.dart';
import 'widgets/kasir_cart_panel.dart';
import 'widgets/kasir_dialogs.dart';
import 'widgets/kasir_item_card.dart';
import 'widgets/kasir_theme.dart';

class KasirPosView extends StatefulWidget {
  final UserModel user;

  const KasirPosView({super.key, required this.user});

  @override
  State<KasirPosView> createState() => _KasirPosViewState();
}

class _KasirPosViewState extends State<KasirPosView> {
  final KasirController _controller = KasirController();
  final ResepController _resepController = ResepController();
  final TextEditingController _searchCtrl = TextEditingController();

  TokoModel? _profilToko;
  List<StokModel> _semuaProduk = [];
  List<JasaModel> _semuaJasa = [];
  List<KategoriModel> _semuaKategori = [];
  Map<String, RingkasanBomProduk> _mapBomProduk = {};
  bool _isModeKuliner = false;

  final List<CartItemModel> _keranjang = [];
  String _kategoriAktif = 'Semua';
  String _kataKunci = '';
  bool _isLoading = true;

  String? _pesanNotif;
  bool _notifIsError = false;
  Timer? _notifTimer;

  bool get _bolehLihatRiwayat =>
      widget.user.punyaAkses(AppPermissions.lihatRiwayatKasir);

  bool get _bolehBeriDiskon =>
      widget.user.punyaAkses(AppPermissions.beriDiskon);

  bool get _bolehProsesRefund =>
      widget.user.punyaAkses(AppPermissions.prosesRefund);

  bool get _bolehKePanelAdmin {
    final u = widget.user;
    return u.punyaAkses(AppPermissions.lihatDashboard) ||
        u.punyaAkses(AppPermissions.lihatStok) ||
        u.punyaAkses(AppPermissions.kelolaStok) ||
        u.punyaAkses(AppPermissions.lihatLaporan) ||
        u.punyaAkses(AppPermissions.kelolaPengguna) ||
        u.punyaAkses(AppPermissions.pengaturanToko) ||
        u.punyaAkses(AppPermissions.kelolaDiskon);
  }

  @override
  void initState() {
    super.initState();
    _inisialisasiKasir();
  }

  Future<void> _inisialisasiKasir() async {
    await SheetsSyncService.instance.tarikDataDariSheets();
    if (mounted) {
      await _muatDataKatalog();
    }
  }

  void _tutupNotif() {
    _notifTimer?.cancel();
    _notifTimer = null;
    if (!mounted) return;
    setState(() {
      _pesanNotif = null;
    });
  }

  @override
  void dispose() {
    _notifTimer?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _muatDataKatalog() async {
    setState(() => _isLoading = true);
    final toko = await _controller.ambilProfilToko();
    final produk = await _controller.ambilSemuaProduk();
    final jasa = await _controller.ambilSemuaJasa();
    final kategori = await _controller.ambilSemuaKategori();
    final modeKuliner = await _resepController.isModeKulinerAktif();
    final mapBom = modeKuliner
        ? await _resepController.ambilSemuaRingkasanBom()
        : <String, RingkasanBomProduk>{};

    if (!mounted) return;
    setState(() {
      _profilToko = toko;
      _semuaProduk = produk;
      _semuaJasa = jasa;
      _semuaKategori = kategori;
      _isModeKuliner = modeKuliner;
      _mapBomProduk = mapBom;
      _isLoading = false;
    });
  }

  /// Menghitung sisa maksimal porsi produk yang masih bisa ditambahkan ke keranjang
  /// dengan memperhitungkan bahan baku yang sedang dipakai oleh item lain di keranjang.
  int _hitungMaxPorsiTersediaUntukProduk(StokModel produk) {
    final bom = _isModeKuliner ? _mapBomProduk[produk.kode] : null;
    if (bom == null || !bom.punyaResep) {
      return produk.stok;
    }

    // Hitung total bahan baku yang sudah terpakai oleh item lain di keranjang saat ini
    final Map<String, double> terpakaiDiKeranjang = {};
    for (final cartItem in _keranjang) {
      if (cartItem.tipeItem != 'produk' || cartItem.kodeItem == produk.kode) {
        continue;
      }
      final bomCart = _mapBomProduk[cartItem.kodeItem];
      if (bomCart == null || !bomCart.punyaResep) continue;
      for (final komp in bomCart.komposisi) {
        terpakaiDiKeranjang[komp.bahanBakuId] =
            (terpakaiDiKeranjang[komp.bahanBakuId] ?? 0.0) +
                (komp.takaranPerPorsi * cartItem.qty);
      }
    }

    int? minSanggup;
    for (final komp in bom.komposisi) {
      if (komp.takaranPerPorsi <= 0) continue;
      final sudahDipakai = terpakaiDiKeranjang[komp.bahanBakuId] ?? 0.0;
      final sisaBahan =
          (komp.stokTersedia - sudahDipakai).clamp(0.0, double.infinity);
      final sanggup = (sisaBahan / komp.takaranPerPorsi).floor();
      if (minSanggup == null || sanggup < minSanggup) {
        minSanggup = sanggup;
      }
    }

    return minSanggup ?? 0;
  }

  bool get _fiturJasaAktif => _profilToko?.fiturJasaAktif ?? true;

  bool get _adaLogoToko {
    final logoPath = _profilToko?.logoPath;
    if (logoPath == null || logoPath.isEmpty) return false;
    if (logoPath.startsWith('http://') || logoPath.startsWith('https://')) {
      return true;
    }
    return File(logoPath).existsSync();
  }

  Widget _buildLogoTokoKotak({double size = 44}) {
    final logoPath = _profilToko?.logoPath;
    const fallback = Icon(
      Icons.storefront_rounded,
      color: Colors.white,
      size: 22,
    );

    if (!_adaLogoToko || logoPath == null) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: KasirTheme.navyPrimary,
          borderRadius: BorderRadius.circular(12),
        ),
        child: fallback,
      );
    }

    final isUrl =
        logoPath.startsWith('http://') || logoPath.startsWith('https://');

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: KasirTheme.iceBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: isUrl
          ? Image.network(
              logoPath,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => Container(
                color: KasirTheme.navyPrimary,
                child: fallback,
              ),
            )
          : Image.file(
              File(logoPath),
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => Container(
                color: KasirTheme.navyPrimary,
                child: fallback,
              ),
            ),
    );
  }

  Widget _buildLogoTokoBulat({
    required double radius,
    required String namaUsaha,
    required double fontSizeInisial,
  }) {
    final logoPath = _profilToko?.logoPath;
    final fallbackInisial = Text(
      namaUsaha.isNotEmpty ? namaUsaha[0].toUpperCase() : 'T',
      style: TextStyle(
        fontSize: fontSizeInisial,
        fontWeight: FontWeight.bold,
        color: Colors.white,
      ),
    );

    if (!_adaLogoToko || logoPath == null) {
      return CircleAvatar(
        radius: radius,
        backgroundColor: KasirTheme.orangeAccent,
        child: fallbackInisial,
      );
    }

    final isUrl =
        logoPath.startsWith('http://') || logoPath.startsWith('https://');

    return CircleAvatar(
      radius: radius,
      backgroundColor: Colors.white,
      backgroundImage: isUrl
          ? NetworkImage(logoPath) as ImageProvider
          : FileImage(File(logoPath)),
      onBackgroundImageError: (_, _) {},
    );
  }

  List<String> get _daftarTabKategori {
    final list = <String>['Semua'];
    if (_fiturJasaAktif) {
      list.add('Layanan Jasa');
    }
    for (final k in _semuaKategori) {
      if (!list.contains(k.nama)) {
        list.add(k.nama);
      }
    }
    return list;
  }

  List<StokModel> get _produkTersaring {
    if (_kategoriAktif == 'Layanan Jasa') return [];
    return _semuaProduk.where((p) {
      final cocokKategori =
          _kategoriAktif == 'Semua' || p.kategori == _kategoriAktif;
      final q = _kataKunci.trim().toLowerCase();
      final cocokCari = q.isEmpty ||
          p.nama.toLowerCase().contains(q) ||
          p.kode.toLowerCase().contains(q);
      return cocokKategori && cocokCari;
    }).toList();
  }

  List<JasaModel> get _jasaTersaring {
    if (!_fiturJasaAktif) return [];
    if (_kategoriAktif != 'Semua' && _kategoriAktif != 'Layanan Jasa') return [];
    return _semuaJasa.where((j) {
      final q = _kataKunci.trim().toLowerCase();
      return q.isEmpty ||
          j.nama.toLowerCase().contains(q) ||
          j.kode.toLowerCase().contains(q);
    }).toList();
  }

  int get _subtotalKeranjang =>
      _keranjang.fold<int>(0, (sum, item) => sum + item.subtotal);

  int get _totalQtyKeranjang =>
      _keranjang.fold<int>(0, (sum, item) => sum + item.qty);

  bool _adaDiKeranjang(String tipe, String kode) {
    return _keranjang.any((e) => e.tipeItem == tipe && e.kodeItem == kode);
  }

  void _tampilkanSnack(String pesan, {bool isError = false}) {
    if (!mounted) return;
    _notifTimer?.cancel();

    setState(() {
      _pesanNotif = pesan;
      _notifIsError = isError;
    });

    _notifTimer = Timer(const Duration(milliseconds: 2600), () {
      _tutupNotif();
    });
  }

  void _tambahProdukKeKeranjang(StokModel produk) {
    final maxTersedia = _hitungMaxPorsiTersediaUntukProduk(produk);
    if (maxTersedia <= 0) {
      _tampilkanSnack(
        'Stok/bahan baku "${produk.nama}" sedang habis!',
        isError: true,
      );
      return;
    }

    final idx = _keranjang.indexWhere(
      (e) => e.tipeItem == 'produk' && e.kodeItem == produk.kode,
    );

    if (idx != -1) {
      if (_keranjang[idx].qty < maxTersedia) {
        setState(() {
          _keranjang[idx].qty += 1;
        });
      } else {
        _tampilkanSnack(
          'Jumlah sudah mencapai batas maksimal tersedia ($maxTersedia ${produk.satuan}).',
          isError: true,
        );
      }
    } else {
      setState(() {
        _keranjang.add(
          CartItemModel(
            tipeItem: 'produk',
            kodeItem: produk.kode,
            namaItem: produk.nama,
            satuan: produk.satuan,
            gambar: produk.gambar,
            hargaModal: produk.modal,
            hargaJual: produk.jual,
            hargaFleksibel: false,
            maxStok: maxTersedia,
            qty: 1,
          ),
        );
      });
    }
  }

  void _tambahJasaKeKeranjang(JasaModel jasa) {
    final idx = _keranjang.indexWhere(
      (e) => e.tipeItem == 'jasa' && e.kodeItem == jasa.kode,
    );

    setState(() {
      if (idx != -1) {
        _keranjang[idx].qty += 1;
      } else {
        _keranjang.add(
          CartItemModel(
            tipeItem: 'jasa',
            kodeItem: jasa.kode,
            namaItem: jasa.nama,
            satuan: 'pengerjaan',
            hargaModal: 0,
            hargaJual: jasa.harga,
            hargaFleksibel: jasa.hargaFleksibel,
            qty: 1,
          ),
        );
      }
    });

    if (jasa.hargaFleksibel && idx == -1) {
      KasirDialogs.bukaDialogEditTarifCustom(
        context: context,
        item: _keranjang.last,
        onApplied: () => setState(() {}),
      );
    }
  }

  void _kurangiItemKeranjang(int index, {VoidCallback? onSheetUpdated}) {
    setState(() {
      if (_keranjang[index].qty > 1) {
        _keranjang[index].qty -= 1;
      } else {
        _keranjang.removeAt(index);
      }
    });
    onSheetUpdated?.call();
  }

  void _tambahItemKeranjang(int index, {VoidCallback? onSheetUpdated}) {
    final item = _keranjang[index];
    if (item.tipeItem == 'produk') {
      final produkRef = _semuaProduk.cast<StokModel?>().firstWhere(
            (p) => p?.kode == item.kodeItem,
            orElse: () => null,
          );
      final batasDinamis = produkRef != null
          ? _hitungMaxPorsiTersediaUntukProduk(produkRef)
          : item.maxStok;
      if (item.qty >= batasDinamis) {
        _tampilkanSnack(
          'Mencapai batas stok/bahan baku ($batasDinamis ${item.satuan}).',
          isError: true,
        );
        return;
      }
    }
    setState(() => item.qty += 1);
    onSheetUpdated?.call();
  }

  void _bukaModalCheckout() {
    KasirDialogs.bukaModalCheckout(
      context: context,
      keranjang: _keranjang,
      subtotalKeranjang: _subtotalKeranjang,
      totalQtyKeranjang: _totalQtyKeranjang,
      bolehBeriDiskon: _bolehBeriDiskon,
      namaKasir: widget.user.nama,
      controller: _controller,
      profilToko: _profilToko,
      onNotify: _tampilkanSnack,
      onTransaksiSelesai: () async {
        setState(() => _keranjang.clear());
        await _muatDataKatalog();
      },
    );
  }

  void _bukaBottomSheetKeranjang() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setStateSheet) {
            return FractionallySizedBox(
              heightFactor: 0.85,
              child: KasirCartPanel(
                keranjang: _keranjang,
                subtotalKeranjang: _subtotalKeranjang,
                totalQtyKeranjang: _totalQtyKeranjang,
                isBottomSheet: true,
                onClearCart: () {
                  setState(() => _keranjang.clear());
                  setStateSheet(() {});
                },
                onDecrementItem: (idx) => _kurangiItemKeranjang(
                  idx,
                  onSheetUpdated: () => setStateSheet(() {}),
                ),
                onIncrementItem: (idx) => _tambahItemKeranjang(
                  idx,
                  onSheetUpdated: () => setStateSheet(() {}),
                ),
                onEditTarifCustom: (item) =>
                    KasirDialogs.bukaDialogEditTarifCustom(
                  context: context,
                  item: item,
                  onApplied: () {
                    setState(() {});
                    setStateSheet(() {});
                  },
                ),
                onCheckoutPressed: () {
                  Navigator.pop(ctx);
                  _bukaModalCheckout();
                },
              ),
            );
          },
        );
      },
    );
  }

  IconData _ikonUntukKategori(String namaKategori) {
    final lower = namaKategori.toLowerCase();
    if (lower == 'semua') return Icons.grid_view_rounded;
    if (lower.contains('jasa')) return Icons.handyman_rounded;
    if (lower.contains('makanan') || lower.contains('minuman')) {
      return Icons.fastfood_rounded;
    }
    if (lower.contains('sembako')) return Icons.shopping_bag_rounded;
    if (lower.contains('suku cadang') || lower.contains('teknis')) {
      return Icons.settings_suggest_rounded;
    }
    return Icons.inventory_2_rounded;
  }

  Widget _buildBannerStat(String angka, String label) {
    return Column(
      children: [
        Text(
          angka,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: KasirTheme.orangeAccent,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(fontSize: 11.5, color: Color(0xFFBAE6FD)),
        ),
      ],
    );
  }

  Widget _buildSearchField({required String hintText, required double height}) {
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: KasirTheme.iceSoft),
        boxShadow: [
          BoxShadow(
            color: KasirTheme.navyPrimary.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: TextField(
        controller: _searchCtrl,
        onChanged: (val) => setState(() => _kataKunci = val),
        style: const TextStyle(fontSize: 13.5),
        decoration: InputDecoration(
          hintText: hintText,
          hintStyle: const TextStyle(fontSize: 13, color: Color(0xFF94A3B8)),
          prefixIcon: const Icon(
            Icons.search_rounded,
            color: KasirTheme.navyPrimary,
            size: 20,
          ),
          suffixIcon: _kataKunci.isNotEmpty
              ? IconButton(
                  icon: const Icon(
                    Icons.close,
                    size: 17,
                    color: Color(0xFF94A3B8),
                  ),
                  onPressed: () {
                    _searchCtrl.clear();
                    setState(() => _kataKunci = '');
                  },
                )
              : null,
          border: InputBorder.none,
          contentPadding: EdgeInsets.symmetric(
            vertical: height >= 44 ? 12 : 10,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final namaUsaha = _profilToko?.namaUsaha ?? 'Usaha Maju Bersama';
    final jenisUsaha = _profilToko?.jenisUsaha ?? 'Campuran (Produk & Jasa)';
    final produkList = _produkTersaring;
    final jasaList = _jasaTersaring;

    final List gridItems = [
      ...jasaList.map((j) => {'tipe': 'jasa', 'data': j}),
      ...produkList.map((p) => {'tipe': 'produk', 'data': p}),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final isCompactScreen = width < 1024;
        final isTabletWide = width >= 1024 && width < 1260;

        final katalogPanel = Padding(
          padding: EdgeInsets.fromLTRB(
            isCompactScreen ? 16 : 24,
            isCompactScreen ? 14 : 20,
            isCompactScreen ? 16 : 20,
            isCompactScreen ? 84 : 20,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. TOP BAR
              if (isCompactScreen) ...[
                // Baris 1 (HP / Compact): Logo + Tombol Aksi mengisi ruang kosong
                Row(
                  children: [
                    _buildLogoTokoKotak(size: 40),
                    const SizedBox(width: 10),
                    if (width >= 520) ...[
                      // Jendela sedang / tablet: isi ruang dengan nama kasir + label tombol
                      Expanded(
                        child: Container(
                          height: 40,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: KasirTheme.iceSoft),
                          ),
                          child: Row(
                            children: [
                              const CircleAvatar(
                                radius: 12,
                                backgroundColor: KasirTheme.iceSoft,
                                child: Icon(
                                  Icons.person_rounded,
                                  size: 14,
                                  color: KasirTheme.navyPrimary,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  widget.user.nama,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: KasirTheme.textDark,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (_bolehKePanelAdmin) ...[
                        SizedBox(
                          height: 40,
                          child: OutlinedButton.icon(
                            onPressed: () {
                              _notifTimer?.cancel();
                              Navigator.pushReplacement(
                                context,
                                MaterialPageRoute(
                                  builder: (_) =>
                                      AdminLayoutView(user: widget.user),
                                ),
                              );
                            },
                            style: OutlinedButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: KasirTheme.navyPrimary,
                              side: const BorderSide(
                                color: KasirTheme.iceBorder,
                              ),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            icon: const Icon(
                              Icons.dashboard_customize_rounded,
                              size: 17,
                              color: KasirTheme.navyPrimary,
                            ),
                            label: const Text(
                              'Panel Admin',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                      ],
                      if (_bolehLihatRiwayat) ...[
                        SizedBox(
                          height: 40,
                          child: OutlinedButton.icon(
                            onPressed: () => KasirDialogs.bukaModalRiwayatKasir(
                              context: context,
                              controller: _controller,
                              profilToko: _profilToko,
                              onNotify: _tampilkanSnack,
                              bolehProsesRefund: _bolehProsesRefund,
                              namaKasir: widget.user.nama,
                              onRefundSelesai: _muatDataKatalog,
                            ),
                            style: OutlinedButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: KasirTheme.textDark,
                              side: const BorderSide(
                                color: KasirTheme.iceBorder,
                              ),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            icon: const Icon(
                              Icons.history_rounded,
                              size: 17,
                              color: KasirTheme.orangeAccent,
                            ),
                            label: const Text(
                              'Riwayat',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                      ],
                      SizedBox(
                        height: 40,
                        child: OutlinedButton.icon(
                          onPressed: () {
                            _notifTimer?.cancel();
                            Navigator.pushReplacement(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const LoginView(),
                              ),
                            );
                          },
                          style: OutlinedButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: const Color(0xFFDC2626),
                            side: const BorderSide(color: Color(0xFFFECACA)),
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          icon: const Icon(Icons.logout_rounded, size: 17),
                          label: const Text(
                            'Keluar',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ] else ...[
                      // Layar HP sempit: 3 tombol ikon melebar merata (Expanded)
                      if (_bolehKePanelAdmin) ...[
                        Expanded(
                          child: SizedBox(
                            height: 40,
                            child: OutlinedButton(
                              onPressed: () {
                                _notifTimer?.cancel();
                                Navigator.pushReplacement(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        AdminLayoutView(user: widget.user),
                                  ),
                                );
                              },
                              style: OutlinedButton.styleFrom(
                                backgroundColor: Colors.white,
                                foregroundColor: KasirTheme.navyPrimary,
                                side: const BorderSide(
                                  color: KasirTheme.iceBorder,
                                ),
                                padding: EdgeInsets.zero,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              child: const Icon(
                                Icons.dashboard_customize_rounded,
                                size: 18,
                                color: KasirTheme.navyPrimary,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                      ],
                      if (_bolehLihatRiwayat) ...[
                        Expanded(
                          child: SizedBox(
                            height: 40,
                            child: OutlinedButton(
                              onPressed: () =>
                                  KasirDialogs.bukaModalRiwayatKasir(
                                context: context,
                                controller: _controller,
                                profilToko: _profilToko,
                                onNotify: _tampilkanSnack,
                                bolehProsesRefund: _bolehProsesRefund,
                                namaKasir: widget.user.nama,
                                onRefundSelesai: _muatDataKatalog,
                              ),
                              style: OutlinedButton.styleFrom(
                                backgroundColor: Colors.white,
                                foregroundColor: KasirTheme.textDark,
                                side: const BorderSide(
                                  color: KasirTheme.iceBorder,
                                ),
                                padding: EdgeInsets.zero,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              child: const Icon(
                                Icons.history_rounded,
                                size: 18,
                                color: KasirTheme.orangeAccent,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                      ],
                      Expanded(
                        child: SizedBox(
                          height: 40,
                          child: OutlinedButton(
                            onPressed: () {
                              _notifTimer?.cancel();
                              Navigator.pushReplacement(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const LoginView(),
                                ),
                              );
                            },
                            style: OutlinedButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: const Color(0xFFDC2626),
                              side: const BorderSide(color: Color(0xFFFECACA)),
                              padding: EdgeInsets.zero,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            child: const Icon(Icons.logout_rounded, size: 17),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 10),
                // Baris 2 (HP / Compact): Search Bar penuh
                _buildSearchField(
                  hintText: 'Cari produk atau jasa...',
                  height: 42,
                ),
              ] else ...[
                // 1 Baris (Desktop / Tablet Lebar)
                Row(
                  children: [
                    _buildLogoTokoKotak(size: 44),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _buildSearchField(
                        hintText:
                            'Cari nama barang, kode produk, atau layanan jasa...',
                        height: 44,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      flex: 0,
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (_bolehKePanelAdmin) ...[
                              SizedBox(
                                height: 44,
                                child: OutlinedButton(
                                  onPressed: () {
                                    _notifTimer?.cancel();
                                    Navigator.pushReplacement(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) =>
                                            AdminLayoutView(user: widget.user),
                                      ),
                                    );
                                  },
                                  style: OutlinedButton.styleFrom(
                                    backgroundColor: Colors.white,
                                    foregroundColor: KasirTheme.navyPrimary,
                                    side: const BorderSide(
                                        color: KasirTheme.iceBorder),
                                    padding: EdgeInsets.symmetric(
                                      horizontal: isTabletWide ? 10 : 14,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(
                                        Icons.dashboard_customize_rounded,
                                        size: 18,
                                        color: KasirTheme.navyPrimary,
                                      ),
                                      if (!isTabletWide) ...[
                                        const SizedBox(width: 6),
                                        const Text(
                                          'Panel Admin',
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                            ],
                            if (_bolehLihatRiwayat) ...[
                              SizedBox(
                                height: 44,
                                child: OutlinedButton(
                                  onPressed: () =>
                                      KasirDialogs.bukaModalRiwayatKasir(
                                    context: context,
                                    controller: _controller,
                                    profilToko: _profilToko,
                                    onNotify: _tampilkanSnack,
                                    bolehProsesRefund: _bolehProsesRefund,
                                    namaKasir: widget.user.nama,
                                    onRefundSelesai: _muatDataKatalog,
                                  ),
                                  style: OutlinedButton.styleFrom(
                                    backgroundColor: Colors.white,
                                    foregroundColor: KasirTheme.textDark,
                                    side: const BorderSide(
                                        color: KasirTheme.iceBorder),
                                    padding: EdgeInsets.symmetric(
                                      horizontal: isTabletWide ? 10 : 14,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(
                                        Icons.history_rounded,
                                        size: 18,
                                        color: KasirTheme.orangeAccent,
                                      ),
                                      if (!isTabletWide) ...[
                                        const SizedBox(width: 6),
                                        const Text(
                                          'Riwayat',
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                            ],
                            Container(
                              height: 44,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 12),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: KasirTheme.iceSoft),
                              ),
                              child: Row(
                                children: [
                                  const CircleAvatar(
                                    radius: 13,
                                    backgroundColor: KasirTheme.iceSoft,
                                    child: Icon(
                                      Icons.person_rounded,
                                      size: 16,
                                      color: KasirTheme.navyPrimary,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  ConstrainedBox(
                                    constraints:
                                        const BoxConstraints(maxWidth: 110),
                                    child: Text(
                                      widget.user.nama,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                        color: KasirTheme.textDark,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            SizedBox(
                              height: 44,
                              child: OutlinedButton(
                                onPressed: () {
                                  _notifTimer?.cancel();
                                  Navigator.pushReplacement(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => const LoginView(),
                                    ),
                                  );
                                },
                                style: OutlinedButton.styleFrom(
                                  backgroundColor: Colors.white,
                                  foregroundColor: const Color(0xFFDC2626),
                                  side: const BorderSide(
                                    color: Color(0xFFFECACA),
                                  ),
                                  padding: EdgeInsets.symmetric(
                                    horizontal: isTabletWide ? 10 : 14,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(Icons.logout_rounded, size: 17),
                                    if (!isTabletWide) ...[
                                      const SizedBox(width: 6),
                                      const Text(
                                        'Keluar',
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ],
                                  ],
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

              // 2. BANNER TOKO DEEP NAVY
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: isCompactScreen ? 16 : 24,
                  vertical: isCompactScreen ? 14 : 18,
                ),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [KasirTheme.navyPrimary, KasirTheme.navyDark],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [
                    BoxShadow(
                      color: KasirTheme.navyPrimary.withValues(alpha: 0.2),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    _buildLogoTokoBulat(
                      radius: isCompactScreen ? 21 : 26,
                      namaUsaha: namaUsaha,
                      fontSizeInisial: isCompactScreen ? 17 : 20,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            namaUsaha,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: isCompactScreen ? 15.5 : 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            jenisUsaha,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFFBAE6FD),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (!isCompactScreen) ...[
                      _buildBannerStat(
                        '${_semuaProduk.length}'.padLeft(2, '0'),
                        'Total Produk',
                      ),
                      const SizedBox(width: 22),
                      _buildBannerStat(
                        '${_semuaKategori.length}'.padLeft(2, '0'),
                        'Kategori',
                      ),
                      if (_fiturJasaAktif) ...[
                        const SizedBox(width: 22),
                        _buildBannerStat(
                          '${_semuaJasa.length}'.padLeft(2, '0'),
                          'Layanan Jasa',
                        ),
                      ],
                    ],
                  ],
                ),
              ),

              // NOTIFIKASI INLINE
              AnimatedSize(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOut,
                child: _pesanNotif == null
                    ? const SizedBox.shrink()
                    : Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: _notifIsError
                                ? const Color(0xFFFEE2E2)
                                : const Color(0xFFDCFCE7),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: _notifIsError
                                  ? const Color(0xFFFCA5A5)
                                  : const Color(0xFF86EFAC),
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                _notifIsError
                                    ? Icons.error_outline_rounded
                                    : Icons.check_circle_outline_rounded,
                                color: _notifIsError
                                    ? const Color(0xFFDC2626)
                                    : const Color(0xFF15803D),
                                size: 19,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  _pesanNotif!,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: _notifIsError
                                        ? const Color(0xFF991B1B)
                                        : const Color(0xFF166534),
                                  ),
                                ),
                              ),
                              InkWell(
                                onTap: _tutupNotif,
                                child: Icon(
                                  Icons.close,
                                  size: 17,
                                  color: _notifIsError
                                      ? const Color(0xFFDC2626)
                                      : const Color(0xFF15803D),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
              ),

              const SizedBox(height: 14),

              // 3. KARTU KATEGORI HORIZONTAL
              SizedBox(
                height: 82,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _daftarTabKategori.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 10),
                  itemBuilder: (context, index) {
                    final namaKat = _daftarTabKategori[index];
                    final aktif = _kategoriAktif == namaKat;
                    return InkWell(
                      onTap: () => setState(() => _kategoriAktif = namaKat),
                      borderRadius: BorderRadius.circular(16),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        width: 108,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: aktif ? KasirTheme.navyPrimary : Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: aktif
                                ? KasirTheme.navyPrimary
                                : KasirTheme.iceBorder,
                            width: 1.4,
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(
                                color: aktif
                                    ? KasirTheme.orangeAccent
                                    : KasirTheme.iceBgLight,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                _ikonUntukKategori(namaKat),
                                size: 17,
                                color: aktif
                                    ? Colors.white
                                    : KasirTheme.navyPrimary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              namaKat,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.bold,
                                color: aktif
                                    ? Colors.white
                                    : KasirTheme.textDark,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),

              const SizedBox(height: 14),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    _kategoriAktif == 'Semua'
                        ? 'Daftar Produk & Layanan'
                        : _kategoriAktif,
                    style: const TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.bold,
                      color: KasirTheme.textDark,
                    ),
                  ),
                  Text(
                    '${gridItems.length} item tersedia',
                    style: const TextStyle(
                      fontSize: 12,
                      color: KasirTheme.textMuted,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 10),

              // 4. GRID KARTU PRODUK & JASA
              Expanded(
                child: _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : gridItems.isEmpty
                        ? const Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.search_off_rounded,
                                  size: 42,
                                  color: Color(0xFF94A3B8),
                                ),
                                SizedBox(height: 10),
                                Text(
                                  'Item tidak ditemukan',
                                  style: TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF334155),
                                  ),
                                ),
                              ],
                            ),
                          )
                        : GridView.builder(
                            padding: const EdgeInsets.only(top: 6, bottom: 12),
                            gridDelegate:
                                SliverGridDelegateWithMaxCrossAxisExtent(
                              maxCrossAxisExtent: isCompactScreen ? 195 : 235,
                              mainAxisSpacing: 14,
                              crossAxisSpacing: 14,
                              childAspectRatio: isCompactScreen ? 0.76 : 0.80,
                            ),
                            itemCount: gridItems.length,
                            itemBuilder: (context, index) {
                              final entry = gridItems[index];
                              final isJasa = entry['tipe'] == 'jasa';

                              if (isJasa) {
                                final jasa = entry['data'] as JasaModel;
                                final terpilih =
                                    _adaDiKeranjang('jasa', jasa.kode);
                                return KasirItemCard(
                                  nama: jasa.nama,
                                  subInfo: jasa.hargaFleksibel
                                      ? 'Tarif Custom • Fleksibel'
                                      : 'Tarif Tetap • Terkunci',
                                  harga: jasa.harga,
                                  isSelected: terpilih,
                                  isHabis: false,
                                  avatar: const KasirItemAvatar(
                                    pathGambar: null,
                                    radius: 32,
                                    isJasa: true,
                                  ),
                                  onTap: () => _tambahJasaKeKeranjang(jasa),
                                );
                              } else {
                                final produk = entry['data'] as StokModel;
                                final terpilih =
                                    _adaDiKeranjang('produk', produk.kode);
                                final bom = _isModeKuliner
                                    ? _mapBomProduk[produk.kode]
                                    : null;
                                final punyaResep =
                                    bom != null && bom.punyaResep;
                                final stokDinamis =
                                    _hitungMaxPorsiTersediaUntukProduk(produk);
                                final habis = stokDinamis <= 0;

                                return KasirItemCard(
                                  nama: produk.nama,
                                  subInfo: habis
                                      ? (punyaResep
                                          ? 'Bahan Baku Habis (0 ${produk.satuan})'
                                          : 'Stok Habis (0 ${produk.satuan})')
                                      : (punyaResep
                                          ? 'Siap $stokDinamis ${produk.satuan} • Resep'
                                          : 'Sisa ${produk.stok} ${produk.satuan} • ${produk.kode}'),
                                  harga: produk.jual,
                                  isSelected: terpilih,
                                  isHabis: habis,
                                  avatar: KasirItemAvatar(
                                    pathGambar: produk.gambar,
                                    radius: 32,
                                  ),
                                  onTap: () => _tambahProdukKeKeranjang(produk),
                                );
                              }
                            },
                          ),
              ),
            ],
          ),
        );

        // MODE HP / LAYAR SEMPIT: Katalog penuh + Floating Cart Bar
        if (isCompactScreen) {
          return Scaffold(
            backgroundColor: KasirTheme.iceBgLight,
            body: SafeArea(
              child: Stack(
                children: [
                  katalogPanel,
                  Positioned(
                    left: 16,
                    right: 16,
                    bottom: 14,
                    child: InkWell(
                      onTap: _bukaBottomSheetKeranjang,
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        height: 58,
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        decoration: BoxDecoration(
                          color: _keranjang.isEmpty
                              ? KasirTheme.navyPrimary
                              : KasirTheme.orangeAccent,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color: KasirTheme.navyDark.withValues(alpha: 0.2),
                              blurRadius: 14,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                const Icon(
                                  Icons.shopping_bag_rounded,
                                  color: Colors.white,
                                  size: 22,
                                ),
                                const SizedBox(width: 10),
                                Text(
                                  _keranjang.isEmpty
                                      ? 'Keranjang Kosong'
                                      : '$_totalQtyKeranjang Item di Keranjang',
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                            Row(
                              children: [
                                Text(
                                  KasirTheme.formatRupiah(_subtotalKeranjang),
                                  style: const TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                const Icon(
                                  Icons.keyboard_arrow_up_rounded,
                                  color: Colors.white,
                                  size: 22,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        // MODE TABLET LANDSCAPE & DESKTOP: 2 Kolom Berdampingan
        return Scaffold(
          backgroundColor: KasirTheme.iceBgLight,
          body: SafeArea(
            child: Row(
              children: [
                Expanded(
                  flex: isTabletWide ? 6 : 7,
                  child: katalogPanel,
                ),
                Expanded(
                  flex: isTabletWide ? 4 : 3,
                  child: KasirCartPanel(
                    keranjang: _keranjang,
                    subtotalKeranjang: _subtotalKeranjang,
                    totalQtyKeranjang: _totalQtyKeranjang,
                    onClearCart: () => setState(() => _keranjang.clear()),
                    onDecrementItem: _kurangiItemKeranjang,
                    onIncrementItem: _tambahItemKeranjang,
                    onEditTarifCustom: (item) =>
                        KasirDialogs.bukaDialogEditTarifCustom(
                      context: context,
                      item: item,
                      onApplied: () => setState(() {}),
                    ),
                    onCheckoutPressed: _bukaModalCheckout,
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