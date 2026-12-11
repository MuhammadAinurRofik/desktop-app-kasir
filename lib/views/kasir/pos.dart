import 'package:material_ui/material_ui.dart';
import 'dart:io';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';
import '../../controllers/kasir_controller.dart';
import '../../layouts/admin_layout.dart';
import '../../models/jasa_model.dart';
import '../../models/kategori_model.dart';
import '../../models/laporan_model.dart';
import '../../models/role_model.dart';
import '../../models/stok_model.dart';
import '../../models/toko_model.dart';
import '../../models/user_model.dart';
import '../../services/sheets_sync_service.dart';
import '../../services/struk_service.dart';
import '../auth/login.dart';

class KasirPosView extends StatefulWidget {
  final UserModel user;

  const KasirPosView({super.key, required this.user});

  @override
  State<KasirPosView> createState() => _KasirPosViewState();
}

class _KasirPosViewState extends State<KasirPosView> {
  final KasirController _controller = KasirController();
  final TextEditingController _searchCtrl = TextEditingController();

  TokoModel? _profilToko;
  List<StokModel> _semuaProduk = [];
  List<JasaModel> _semuaJasa = [];
  List<KategoriModel> _semuaKategori = [];

  final List<CartItemModel> _keranjang = [];
  String _kategoriAktif = 'Semua';
  String _kataKunci = '';
  bool _isLoading = true;

  static const Color _accentAmber = Color(0xFFF5B82E);
  static const Color _accentAmberSoft = Color(0xFFFFFBEB);
  static const Color _accentAmberBorder = Color(0xFFFDE68A);
  static const Color _checkoutGreen = Color(0xFF16A34A);
  static const Color _darkBannerBg = Color(0xFF282936);

  final List<String> _namaBulanSingkat = const [
    'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
    'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'
  ];

  bool get _bolehLihatRiwayat =>
      widget.user.punyaAkses(AppPermissions.lihatRiwayatKasir);

  bool get _bolehBeriDiskon =>
      widget.user.punyaAkses(AppPermissions.beriDiskon);

  bool get _bolehKePanelAdmin {
    final u = widget.user;
    return u.punyaAkses(AppPermissions.lihatDashboard) ||
        u.punyaAkses(AppPermissions.lihatStok) ||
        u.punyaAkses(AppPermissions.kelolaStok) ||
        u.punyaAkses(AppPermissions.lihatLaporan) ||
        u.punyaAkses(AppPermissions.kelolaPengguna) ||
        u.punyaAkses(AppPermissions.pengaturanToko);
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

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _muatDataKatalog() async {
    setState(() => _isLoading = true);
    final toko = await _controller.ambilProfilToko();
    final produk = await _controller.ambilSemuaProduk();
    final jasa = await _controller.ambilSemuaJasa();
    final kategori = await _controller.ambilSemuaKategori();

    if (!mounted) return;
    setState(() {
      _profilToko = toko;
      _semuaProduk = produk;
      _semuaJasa = jasa;
      _semuaKategori = kategori;
      _isLoading = false;
    });
  }

  String _formatRupiah(int angka) {
    final negatif = angka < 0;
    final str = angka.abs().toString();
    final buffer = StringBuffer();
    for (int i = 0; i < str.length; i++) {
      if (i > 0 && (str.length - i) % 3 == 0) buffer.write('.');
      buffer.write(str[i]);
    }
    return '${negatif ? '-' : ''}Rp $buffer';
  }

  String _formatTanggalJam(DateTime dt) {
    final bln = _namaBulanSingkat[dt.month - 1];
    final jam = dt.hour.toString().padLeft(2, '0');
    final mnt = dt.minute.toString().padLeft(2, '0');
    return '${dt.day} $bln ${dt.year} • $jam:$mnt WIB';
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
    final fallback = const Icon(
      Icons.storefront_rounded,
      color: Colors.white,
      size: 22,
    );

    if (!_adaLogoToko || logoPath == null) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: _accentAmber,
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
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      clipBehavior: Clip.antiAlias,
      child: isUrl
          ? Image.network(
              logoPath,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => Container(
                color: _accentAmber,
                child: fallback,
              ),
            )
          : Image.file(
              File(logoPath),
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => Container(
                color: _accentAmber,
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
      namaUsaha.isNotEmpty ? namaUsaha[0].toUpperCase() : 'U',
      style: TextStyle(
        fontSize: fontSizeInisial,
        fontWeight: FontWeight.bold,
        color: const Color(0xFF0F172A),
      ),
    );

    if (!_adaLogoToko || logoPath == null) {
      return CircleAvatar(
        radius: radius,
        backgroundColor: _accentAmber,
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

  void _tambahProdukKeKeranjang(StokModel produk) {
    if (produk.stok <= 0) {
      _tampilkanSnack('Stok "${produk.nama}" sedang habis!', isError: true);
      return;
    }

    final idx = _keranjang.indexWhere(
      (e) => e.tipeItem == 'produk' && e.kodeItem == produk.kode,
    );

    setState(() {
      if (idx != -1) {
        if (_keranjang[idx].qty < produk.stok) {
          _keranjang[idx].qty += 1;
        } else {
          _tampilkanSnack(
              'Jumlah sudah mencapai batas stok tersedia (${produk.stok} ${produk.satuan}).',
              isError: true);
        }
      } else {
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
            maxStok: produk.stok,
            qty: 1,
          ),
        );
      }
    });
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
      final itemBaru = _keranjang.last;
      _bukaDialogEditTarifCustom(itemBaru);
    }
  }

  Future<void> _bukaDialogEditTarifCustom(CartItemModel item,
      {VoidCallback? onUpdated}) async {
    final tarifCtrl = TextEditingController(text: item.hargaJual.toString());
    final qtyCtrl = TextEditingController(text: item.qty.toString());

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Expanded(
              child: Text(
                'Sesuaikan Tarif Jasa Custom',
                style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold),
              ),
            ),
            IconButton(
              onPressed: () => Navigator.pop(ctx),
              icon: const Icon(Icons.close, size: 19),
            ),
          ],
        ),
        content: SizedBox(
          width: 380,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _accentAmberSoft,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: _accentAmberBorder),
                ),
                child: Text(
                  item.namaItem,
                  style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF78350F)),
                ),
              ),
              const SizedBox(height: 14),
              const Text('Tarif Jasa Sesuai Kondisi Lapangan (Rp)',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              TextField(
                controller: tarifCtrl,
                keyboardType: TextInputType.number,
                autofocus: true,
                style:
                    const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                decoration: InputDecoration(
                  prefixText: 'Rp ',
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10)),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                ),
              ),
              const SizedBox(height: 12),
              const Text('Jumlah Pengerjaan / Titik / Satuan',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              TextField(
                controller: qtyCtrl,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10)),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child:
                const Text('Batal', style: TextStyle(color: Color(0xFF64748B))),
          ),
          ElevatedButton(
            onPressed: () {
              final tarifBaru =
                  int.tryParse(tarifCtrl.text.trim()) ?? item.hargaJual;
              final qtyBaru =
                  (int.tryParse(qtyCtrl.text.trim()) ?? 1).clamp(1, 999);
              setState(() {
                item.hargaJual = tarifBaru < 0 ? 0 : tarifBaru;
                item.qty = qtyBaru;
              });
              onUpdated?.call();
              Navigator.pop(ctx);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: _accentAmber,
              foregroundColor: const Color(0xFF0F172A),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text('Terapkan Tarif',
                style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  void _tampilkanSnack(String pesan, {bool isError = false}) {
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content:
            Text(pesan, style: const TextStyle(fontWeight: FontWeight.w600)),
        backgroundColor:
            isError ? const Color(0xFFDC2626) : const Color(0xFF0F172A),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(milliseconds: 2400),
      ),
    );
  }

  // =========================================================================
  // DIALOG CETAK PRINTER THERMAL BLUETOOTH & KIRIM WHATSAPP
  // =========================================================================

  Future<void> _bukaDialogPrinterThermal(LaporanModel nota) async {
    final isMobile = StrukService.instance.isMobilePlatform;
    List<BluetoothInfo> daftarPrinter = [];
    String? errorBluetooth;
    bool sedangMemuat = isMobile;
    bool sedangCetak = false;
    bool ukuran80mm = false;
    String? macTerpilih = StrukService.instance.connectedMacAddress;

    await showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setStateDialog) {
            Future<void> muatPrinterMobile() async {
              setStateDialog(() {
                sedangMemuat = true;
                errorBluetooth = null;
              });
              try {
                final list =
                    await StrukService.instance.ambilDaftarPrinterBluetooth();
                if (!ctx.mounted) return;
                setStateDialog(() {
                  daftarPrinter = list;
                  if (macTerpilih == null && list.isNotEmpty) {
                    macTerpilih = list.first.macAdress;
                  }
                  sedangMemuat = false;
                });
              } catch (e) {
                if (!ctx.mounted) return;
                setStateDialog(() {
                  errorBluetooth =
                      e.toString().replaceFirst('Exception: ', '');
                  sedangMemuat = false;
                });
              }
            }

            if (isMobile &&
                sedangMemuat &&
                daftarPrinter.isEmpty &&
                errorBluetooth == null) {
              Future.microtask(muatPrinterMobile);
            }

            return AlertDialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18)),
              title: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        const Icon(Icons.print_rounded,
                            color: Color(0xFF0F172A), size: 22),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            isMobile
                                ? 'Cetak Printer Thermal Bluetooth'
                                : 'Cetak Printer Thermal / Kasir',
                            style: const TextStyle(
                                fontSize: 15.5, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: sedangCetak ? null : () => Navigator.pop(ctx),
                    icon: const Icon(Icons.close, size: 20),
                  ),
                ],
              ),
              content: SizedBox(
                width: 430,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Lebar Kertas Thermal:',
                      style: TextStyle(
                          fontSize: 12.5, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ChoiceChip(
                          label: const Text('58 mm (Standar)',
                              style: TextStyle(fontSize: 12)),
                          selected: !ukuran80mm,
                          selectedColor: _accentAmber,
                          onSelected: (_) =>
                              setStateDialog(() => ukuran80mm = false),
                        ),
                        ChoiceChip(
                          label: const Text('80 mm (Lebar)',
                              style: TextStyle(fontSize: 12)),
                          selected: ukuran80mm,
                          selectedColor: _accentAmber,
                          onSelected: (_) =>
                              setStateDialog(() => ukuran80mm = true),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    if (!isMobile) ...[
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: const Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Mode Desktop / Windows',
                              style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF0F172A)),
                            ),
                            SizedBox(height: 4),
                            Text(
                              'Klik "Pilih Printer & Cetak" untuk mencetak langsung ke printer thermal USB maupun Bluetooth yang terhubung ke Windows.',
                              style: TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFF475569),
                                  height: 1.4),
                            ),
                          ],
                        ),
                      ),
                    ] else ...[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Perangkat Printer Terpasang (Paired):',
                            style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF475569)),
                          ),
                          TextButton.icon(
                            onPressed: sedangMemuat || sedangCetak
                                ? null
                                : muatPrinterMobile,
                            icon: const Icon(Icons.refresh_rounded, size: 16),
                            label: const Text('Refresh',
                                style: TextStyle(fontSize: 12)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      if (sedangMemuat)
                        const Padding(
                          padding: EdgeInsets.all(24),
                          child: Center(child: CircularProgressIndicator()),
                        )
                      else if (errorBluetooth != null)
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEF2F2),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFFFCA5A5)),
                          ),
                          child: Text(
                            errorBluetooth!,
                            style: const TextStyle(
                                fontSize: 12, color: Color(0xFFDC2626)),
                          ),
                        )
                      else if (daftarPrinter.isEmpty)
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: const Text(
                            'Belum ada printer Bluetooth yang terhubung.\nSilakan pairing printer thermal Anda di Pengaturan Bluetooth HP terlebih dahulu, lalu tekan Refresh.',
                            style: TextStyle(
                                fontSize: 12,
                                color: Color(0xFF64748B),
                                height: 1.4),
                          ),
                        )
                      else
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxHeight: 200),
                          child: ListView.separated(
                            shrinkWrap: true,
                            itemCount: daftarPrinter.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 8),
                            itemBuilder: (context, idx) {
                              final bt = daftarPrinter[idx];
                              final aktif = macTerpilih == bt.macAdress;
                              return InkWell(
                                onTap: () => setStateDialog(
                                    () => macTerpilih = bt.macAdress),
                                borderRadius: BorderRadius.circular(12),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 10),
                                  decoration: BoxDecoration(
                                    color: aktif
                                        ? _accentAmberSoft
                                        : const Color(0xFFF8FAFC),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: aktif
                                          ? _accentAmber
                                          : const Color(0xFFE2E8F0),
                                      width: aktif ? 1.5 : 1,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.bluetooth_connected_rounded,
                                        size: 20,
                                        color: aktif
                                            ? const Color(0xFFD97706)
                                            : const Color(0xFF64748B),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              bt.name,
                                              style: const TextStyle(
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.bold),
                                            ),
                                            Text(
                                              bt.macAdress,
                                              style: const TextStyle(
                                                  fontSize: 11,
                                                  color: Color(0xFF64748B)),
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (aktif)
                                        const Icon(Icons.check_circle_rounded,
                                            color: _checkoutGreen, size: 20),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: sedangCetak ? null : () => Navigator.pop(ctx),
                  child: const Text('Batal',
                      style: TextStyle(color: Color(0xFF64748B))),
                ),
                ElevatedButton.icon(
                  onPressed: (sedangCetak || (isMobile && macTerpilih == null))
                      ? null
                      : () async {
                          setStateDialog(() {
                            sedangCetak = true;
                            errorBluetooth = null;
                          });
                          try {
                            if (!isMobile) {
                              final dicetak = await StrukService.instance
                                  .cetakViaPrinterSistem(
                                nota: nota,
                                profilToko: _profilToko,
                                ukuran80mm: ukuran80mm,
                              );
                              if (ctx.mounted) Navigator.pop(ctx);
                              if (dicetak) {
                                _tampilkanSnack(
                                    'Struk ${nota.noNota} dikirim ke printer!');
                              }
                            } else {
                              await StrukService.instance.cetakKePrinterThermal(
                                nota: nota,
                                profilToko: _profilToko,
                                macAddress: macTerpilih!,
                                ukuran80mm: ukuran80mm,
                              );
                              if (ctx.mounted) Navigator.pop(ctx);
                              _tampilkanSnack(
                                  'Struk ${nota.noNota} berhasil dicetak ke printer thermal!');
                            }
                          } catch (e) {
                            if (ctx.mounted) {
                              setStateDialog(() {
                                sedangCetak = false;
                                errorBluetooth = e
                                    .toString()
                                    .replaceFirst('Exception: ', '');
                              });
                            }
                          }
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0F172A),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                  icon: const Icon(Icons.print_rounded, size: 18),
                  label: Text(
                    sedangCetak
                        ? 'Menyiapkan...'
                        : (isMobile
                            ? 'Cetak Sekarang'
                            : 'Pilih Printer & Cetak'),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _bukaDialogKirimWhatsApp(LaporanModel nota) async {
    final noWaCtrl = TextEditingController();

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Expanded(
              child: Text(
                'Kirim Struk Digital via WhatsApp',
                style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold),
              ),
            ),
            IconButton(
              onPressed: () => Navigator.pop(ctx),
              icon: const Icon(Icons.close, size: 20),
            ),
          ],
        ),
        content: SizedBox(
          width: 400,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Nomor WhatsApp Pelanggan (Opsional)',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: noWaCtrl,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                  hintText:
                      'Contoh: 081234567890 (kosongkan untuk pilih kontak)',
                  hintStyle:
                      const TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
                  prefixIcon: const Icon(Icons.phone_android_rounded, size: 18),
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10)),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFF0FDF4),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFBBF7D0)),
                ),
                child: const Text(
                  'Teks nota lengkap berisi rincian item, total bayar, dan kembalian akan otomatis disiapkan di kolom chat WhatsApp.',
                  style: TextStyle(
                      fontSize: 11.5, color: Color(0xFF166534), height: 1.35),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child:
                const Text('Batal', style: TextStyle(color: Color(0xFF64748B))),
          ),
          ElevatedButton.icon(
            onPressed: () async {
              final noWa = noWaCtrl.text.trim();
              Navigator.pop(ctx);
              try {
                await StrukService.instance.kirimStrukKeWhatsApp(
                  nota: nota,
                  profilToko: _profilToko,
                  nomorWaPelanggan: noWa,
                );
              } catch (e) {
                _tampilkanSnack(
                  e.toString().replaceFirst('Exception: ', ''),
                  isError: true,
                );
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF16A34A),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
            icon: const Icon(Icons.send_rounded, size: 17),
            label: const Text('Buka WhatsApp',
                style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  /// Deretan 3 Tombol Cetak Struk (Thermal Bluetooth, PDF/Bagikan, WhatsApp)
  Widget _buildBarisAksiCetakStruk(LaporanModel nota) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'CETAK & BAGIKAN STRUK TRANSAKSI',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.4,
            color: Color(0xFF64748B),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _bukaDialogPrinterThermal(nota),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF0F172A),
                  side: const BorderSide(color: Color(0xFFCBD5E1)),
                  padding:
                      const EdgeInsets.symmetric(vertical: 11, horizontal: 6),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
                icon: const Icon(Icons.print_rounded,
                    size: 17, color: Color(0xFF0F172A)),
                label: const FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text('Thermal BT',
                      style:
                          TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () async {
                  try {
                    await StrukService.instance.buatDanBagikanStrukPdf(
                      nota: nota,
                      profilToko: _profilToko,
                    );
                  } catch (e) {
                    _tampilkanSnack('Gagal membuat struk PDF: $e',
                        isError: true);
                  }
                },
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFFBE123C),
                  side: const BorderSide(color: Color(0xFFFECDD3)),
                  backgroundColor: const Color(0xFFFFF1F2),
                  padding:
                      const EdgeInsets.symmetric(vertical: 11, horizontal: 6),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
                icon: const Icon(Icons.picture_as_pdf_rounded,
                    size: 17, color: Color(0xFFBE123C)),
                label: const FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text('Struk PDF',
                      style:
                          TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _bukaDialogKirimWhatsApp(nota),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF15803D),
                  side: const BorderSide(color: Color(0xFFBBF7D0)),
                  backgroundColor: const Color(0xFFF0FDF4),
                  padding:
                      const EdgeInsets.symmetric(vertical: 11, horizontal: 6),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
                icon: const Icon(Icons.chat_rounded,
                    size: 17, color: Color(0xFF16A34A)),
                label: const FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text('WhatsApp',
                      style:
                          TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// Modal Riwayat Transaksi Kasir (HANYA LIHAT / READ-ONLY TANPA AKSI EDIT/HAPUS)
  Future<void> _bukaModalRiwayatKasir() async {
    if (!_bolehLihatRiwayat) return;
    await SheetsSyncService.instance.tarikDataDariSheets();
    final semuaRiwayat = await _controller.ambilRiwayatTransaksiKasir();
    if (!mounted) return;

    bool hanyaHariIni = true;
    String cariNota = '';

    await showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setStateDialog) {
            final now = DateTime.now();
            final listTampil = semuaRiwayat.where((trx) {
              if (hanyaHariIni) {
                final samaHari = trx.tanggal.year == now.year &&
                    trx.tanggal.month == now.month &&
                    trx.tanggal.day == now.day;
                if (!samaHari) return false;
              }
              if (cariNota.trim().isNotEmpty) {
                final q = cariNota.toLowerCase();
                final cocokNota = trx.noNota.toLowerCase().contains(q);
                final cocokPelanggan =
                    trx.namaPelanggan.toLowerCase().contains(q);
                final cocokItem =
                    trx.items.any((i) => i.namaItem.toLowerCase().contains(q));
                if (!cocokNota && !cocokPelanggan && !cocokItem) return false;
              }
              return true;
            }).toList();

            return AlertDialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20)),
              titlePadding: const EdgeInsets.fromLTRB(20, 18, 16, 10),
              title: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: _accentAmberSoft,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(Icons.history_rounded,
                              color: Color(0xFFD97706), size: 20),
                        ),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Riwayat Transaksi Kasir',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF0F172A)),
                              ),
                              Text(
                                'Klik nota untuk pratinjau & cetak ulang struk',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    fontSize: 11, color: Color(0xFF64748B)),
                              ),
                            ],
                          ),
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
                width: 680,
                height: 460,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        SizedBox(
                          width: 340,
                          height: 40,
                          child: TextField(
                            onChanged: (val) =>
                                setStateDialog(() => cariNota = val),
                            style: const TextStyle(fontSize: 13),
                            decoration: InputDecoration(
                              hintText: 'Cari no. nota, pelanggan, atau item...',
                              hintStyle: const TextStyle(
                                  fontSize: 12.5, color: Color(0xFF94A3B8)),
                              prefixIcon: const Icon(Icons.search,
                                  size: 18, color: Color(0xFF94A3B8)),
                              contentPadding:
                                  const EdgeInsets.symmetric(horizontal: 12),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                                borderSide:
                                    const BorderSide(color: Color(0xFFCBD5E1)),
                              ),
                            ),
                          ),
                        ),
                        ChoiceChip(
                          label: const Text('Hari Ini',
                              style: TextStyle(
                                  fontSize: 12, fontWeight: FontWeight.w600)),
                          selected: hanyaHariIni,
                          selectedColor: _accentAmber,
                          showCheckmark: false,
                          onSelected: (_) =>
                              setStateDialog(() => hanyaHariIni = true),
                        ),
                        ChoiceChip(
                          label: const Text('Semua Riwayat',
                              style: TextStyle(
                                  fontSize: 12, fontWeight: FontWeight.w600)),
                          selected: !hanyaHariIni,
                          selectedColor: _accentAmber,
                          showCheckmark: false,
                          onSelected: (_) =>
                              setStateDialog(() => hanyaHariIni = false),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: listTampil.isEmpty
                          ? Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.receipt_long_outlined,
                                      size: 40, color: Color(0xFF94A3B8)),
                                  const SizedBox(height: 10),
                                  Text(
                                    hanyaHariIni
                                        ? 'Belum ada transaksi hari ini'
                                        : 'Riwayat transaksi tidak ditemukan',
                                    style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF334155)),
                                  ),
                                ],
                              ),
                            )
                          : ListView.separated(
                              itemCount: listTampil.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 10),
                              itemBuilder: (context, index) {
                                final nota = listTampil[index];
                                return InkWell(
                                  onTap: () => _bukaDetailStrukReadOnly(nota),
                                  borderRadius: BorderRadius.circular(14),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 14, vertical: 12),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFF8FAFC),
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                          color: const Color(0xFFE2E8F0)),
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          flex: 4,
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                nota.noNota,
                                                style: const TextStyle(
                                                  fontSize: 12.5,
                                                  fontFamily: 'monospace',
                                                  fontWeight: FontWeight.bold,
                                                  color: Color(0xFF0F172A),
                                                ),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                nota.ringkasanItemText,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600,
                                                  color: Color(0xFF334155),
                                                ),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                _formatTanggalJam(nota.tanggal),
                                                style: const TextStyle(
                                                    fontSize: 11,
                                                    color: Color(0xFF64748B)),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.end,
                                          children: [
                                            Text(
                                              _formatRupiah(nota.totalBayar),
                                              style: const TextStyle(
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.bold,
                                                  color: Color(0xFF0F172A)),
                                            ),
                                            const SizedBox(height: 4),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 7,
                                                      vertical: 2),
                                              decoration: BoxDecoration(
                                                color: Colors.white,
                                                borderRadius:
                                                    BorderRadius.circular(6),
                                                border: Border.all(
                                                    color: const Color(
                                                        0xFFCBD5E1)),
                                              ),
                                              child: Text(
                                                nota.metodeBayar,
                                                style: const TextStyle(
                                                    fontSize: 10.5,
                                                    fontWeight: FontWeight.bold,
                                                    color: Color(0xFF334155)),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(width: 4),
                                        const Icon(Icons.chevron_right_rounded,
                                            size: 19, color: Color(0xFF94A3B8)),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
              actions: [
                ElevatedButton(
                  onPressed: () => Navigator.pop(ctx),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0F172A),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                  child: const Text('Tutup'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  /// Modal Pratinjau Struk Read-Only + Cetak Ulang Struk
  Future<void> _bukaDetailStrukReadOnly(LaporanModel nota) async {
    final namaUsaha = _profilToko?.namaUsaha ?? 'Usaha Maju Bersama';
    final alamatUsaha = _profilToko?.alamat ?? '';
    final telpUsaha = _profilToko?.telepon ?? '';

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        titlePadding: const EdgeInsets.fromLTRB(20, 16, 14, 8),
        title: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Detail & Cetak Ulang Struk',
              style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0F172A)),
            ),
            IconButton(
              onPressed: () => Navigator.pop(ctx),
              icon: const Icon(Icons.close, size: 20, color: Color(0xFF64748B)),
            ),
          ],
        ),
        content: SizedBox(
          width: 410,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_adaLogoToko) ...[
                        Center(
                          child: _buildLogoTokoKotak(size: 44),
                        ),
                        const SizedBox(height: 8),
                      ],
                      Text(
                        namaUsaha.toUpperCase(),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            fontSize: 14, fontWeight: FontWeight.bold),
                      ),
                      if (alamatUsaha.isNotEmpty)
                        Text(
                          alamatUsaha,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              fontSize: 11, color: Color(0xFF64748B)),
                        ),
                      if (telpUsaha.isNotEmpty)
                        Text(
                          'WA/Telp: $telpUsaha',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              fontSize: 11, color: Color(0xFF64748B)),
                        ),
                      const Divider(height: 20),
                      _barisStruk('No. Nota', nota.noNota, isBold: true),
                      const SizedBox(height: 4),
                      _barisStruk('Waktu', _formatTanggalJam(nota.tanggal)),
                      const SizedBox(height: 4),
                      _barisStruk('Kasir', nota.namaKasir),
                      const SizedBox(height: 4),
                      _barisStruk('Pelanggan', nota.namaPelanggan),
                      const Divider(height: 20),
                      ...nota.items.map(
                        (i) => Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  '${i.qty}x ${i.namaItem}',
                                  style: const TextStyle(
                                      fontSize: 12, color: Color(0xFF334155)),
                                ),
                              ),
                              Text(
                                _formatRupiah(i.subtotal),
                                style: const TextStyle(
                                    fontSize: 12, fontWeight: FontWeight.w600),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (nota.catatan.trim().isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: _accentAmberSoft,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: _accentAmberBorder),
                          ),
                          child: Text(
                            'Catatan: ${nota.catatan}',
                            style: const TextStyle(
                                fontSize: 11.5, color: Color(0xFF78350F)),
                          ),
                        ),
                      ],
                      const Divider(height: 20),
                      _barisStruk('Total Bayar', _formatRupiah(nota.totalBayar),
                          isBold: true, fontSize: 13.5),
                      const SizedBox(height: 4),
                      _barisStruk('Dibayar (${nota.metodeBayar})',
                          _formatRupiah(nota.uangDiterima)),
                      const SizedBox(height: 4),
                      _barisStruk('Kembalian', _formatRupiah(nota.kembalian)),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                _buildBarisAksiCetakStruk(nota),
              ],
            ),
          ),
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0F172A),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }

  Widget _barisStruk(String label, String val,
      {bool isBold = false, double fontSize = 12}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label,
            style: TextStyle(
                fontSize: fontSize, color: const Color(0xFF64748B))),
        Flexible(
          child: Text(
            val,
            textAlign: TextAlign.end,
            style: TextStyle(
              fontSize: fontSize,
              fontWeight: isBold ? FontWeight.bold : FontWeight.w600,
              color: const Color(0xFF0F172A),
            ),
          ),
        ),
      ],
    );
  }

  /// Modal Checkout & Pembayaran
  Future<void> _bukaModalCheckout() async {
    if (_keranjang.isEmpty) return;

    final pelangganCtrl = TextEditingController();
    final potonganCtrl = TextEditingController(text: '0');
    final uangCtrl = TextEditingController(text: _subtotalKeranjang.toString());
    final catatanCtrl = TextEditingController();

    String metodeBayar = 'Tunai';
    String? errorBayar;
    bool sedangProses = false;

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setStateDialog) {
            final subtotal = _subtotalKeranjang;
            final potongan = _bolehBeriDiskon
                ? (int.tryParse(potonganCtrl.text.trim()) ?? 0)
                    .clamp(0, subtotal)
                : 0;
            final totalTagihan = subtotal - potongan;
            final uangDiterima = int.tryParse(uangCtrl.text.trim()) ?? 0;
            final kembalian =
                metodeBayar == 'Tunai' ? (uangDiterima - totalTagihan) : 0;

            return AlertDialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20)),
              titlePadding: const EdgeInsets.fromLTRB(22, 18, 16, 10),
              title: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Expanded(
                    child: Text(
                      'Pembayaran & Cetak Nota',
                      style: TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0F172A)),
                    ),
                  ),
                  IconButton(
                    onPressed: sedangProses ? null : () => Navigator.pop(ctx),
                    icon: const Icon(Icons.close,
                        size: 20, color: Color(0xFF64748B)),
                  ),
                ],
              ),
              content: SizedBox(
                width: 480,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (errorBayar != null) ...[
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEE2E2),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(errorBayar!,
                              style: const TextStyle(
                                  fontSize: 12, color: Color(0xFFDC2626))),
                        ),
                        const SizedBox(height: 12),
                      ],
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: _accentAmberSoft,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: _accentAmberBorder),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'TOTAL TAGIHAN',
                                    style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF92400E)),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '$_totalQtyKeranjang item dalam keranjang',
                                    style: const TextStyle(
                                        fontSize: 12,
                                        color: Color(0xFF78350F)),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              _formatRupiah(totalTagihan),
                              style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF0F172A)),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      if (_bolehBeriDiskon)
                        Row(
                          children: [
                            Expanded(
                              flex: 3,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('Nama Pelanggan',
                                      style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600)),
                                  const SizedBox(height: 6),
                                  TextField(
                                    controller: pelangganCtrl,
                                    decoration: InputDecoration(
                                      hintText: 'Pelanggan Umum',
                                      border: OutlineInputBorder(
                                          borderRadius:
                                              BorderRadius.circular(10)),
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                              horizontal: 12, vertical: 11),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              flex: 2,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('Potongan (Rp)',
                                      style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600)),
                                  const SizedBox(height: 6),
                                  TextField(
                                    controller: potonganCtrl,
                                    keyboardType: TextInputType.number,
                                    onChanged: (_) {
                                      final potBaru = (int.tryParse(
                                                  potonganCtrl.text.trim()) ??
                                              0)
                                          .clamp(0, subtotal);
                                      final tagihanBaru = subtotal - potBaru;
                                      if (metodeBayar != 'Tunai') {
                                        uangCtrl.text = tagihanBaru.toString();
                                      }
                                      setStateDialog(() {});
                                    },
                                    decoration: InputDecoration(
                                      prefixText: 'Rp ',
                                      border: OutlineInputBorder(
                                          borderRadius:
                                              BorderRadius.circular(10)),
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                              horizontal: 12, vertical: 11),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        )
                      else ...[
                        const Text('Nama Pelanggan',
                            style: TextStyle(
                                fontSize: 12, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 6),
                        TextField(
                          controller: pelangganCtrl,
                          decoration: InputDecoration(
                            hintText: 'Pelanggan Umum',
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10)),
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 11),
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),
                      const Text('Metode Pembayaran',
                          style: TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 6),
                      Row(
                        children: ['Tunai', 'QRIS', 'Transfer'].map((m) {
                          final aktif = metodeBayar == m;
                          return Expanded(
                            child: Padding(
                              padding:
                                  EdgeInsets.only(right: m == 'Transfer' ? 0 : 8),
                              child: InkWell(
                                onTap: () {
                                  setStateDialog(() {
                                    metodeBayar = m;
                                    if (m != 'Tunai') {
                                      uangCtrl.text = totalTagihan.toString();
                                    }
                                  });
                                },
                                borderRadius: BorderRadius.circular(10),
                                child: Container(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 11),
                                  decoration: BoxDecoration(
                                    color: aktif
                                        ? _accentAmber
                                        : const Color(0xFFF8FAFC),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: aktif
                                          ? _accentAmber
                                          : const Color(0xFFCBD5E1),
                                    ),
                                  ),
                                  child: Center(
                                    child: Text(
                                      m,
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.bold,
                                        color: aktif
                                            ? const Color(0xFF0F172A)
                                            : const Color(0xFF475569),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 14),
                      if (metodeBayar == 'Tunai') ...[
                        const Text('Uang Tunai Diterima (Rp)',
                            style: TextStyle(
                                fontSize: 12, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 6),
                        TextField(
                          controller: uangCtrl,
                          keyboardType: TextInputType.number,
                          onChanged: (_) => setStateDialog(() {}),
                          style: const TextStyle(
                              fontSize: 15, fontWeight: FontWeight.bold),
                          decoration: InputDecoration(
                            prefixText: 'Rp ',
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10)),
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 12),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          children: [
                            ActionChip(
                              label: const Text('Uang Pas',
                                  style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600)),
                              onPressed: () => setStateDialog(
                                  () => uangCtrl.text = totalTagihan.toString()),
                            ),
                            ActionChip(
                              label: const Text('Rp 50.000',
                                  style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600)),
                              onPressed: () => setStateDialog(
                                  () => uangCtrl.text = '50000'),
                            ),
                            ActionChip(
                              label: const Text('Rp 100.000',
                                  style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600)),
                              onPressed: () => setStateDialog(
                                  () => uangCtrl.text = '100000'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                            color: kembalian >= 0
                                ? const Color(0xFFECFDF5)
                                : const Color(0xFFFEF2F2),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                kembalian >= 0
                                    ? 'Kembalian Pelanggan'
                                    : 'Uang Tunai Kurang',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: kembalian >= 0
                                      ? const Color(0xFF065F46)
                                      : const Color(0xFF991B1B),
                                ),
                              ),
                              Text(
                                _formatRupiah(kembalian.abs()),
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.bold,
                                  color: kembalian >= 0
                                      ? const Color(0xFF059669)
                                      : const Color(0xFFDC2626),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],
                      const Text(
                        'Catatan Pengerjaan / Keterangan Transaksi',
                        style: TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: catatanCtrl,
                        maxLines: 2,
                        decoration: InputDecoration(
                          hintText:
                              'Contoh: Detail pengerjaan atau keterangan...',
                          hintStyle: const TextStyle(
                              fontSize: 12, color: Color(0xFF94A3B8)),
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10)),
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 10),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: sedangProses ? null : () => Navigator.pop(ctx),
                  child: const Text('Batal',
                      style: TextStyle(color: Color(0xFF64748B))),
                ),
                ElevatedButton.icon(
                  onPressed: sedangProses
                      ? null
                      : () async {
                          if (metodeBayar == 'Tunai' &&
                              uangDiterima < totalTagihan) {
                            setStateDialog(() {
                              errorBayar =
                                  'Nominal uang tunai masih kurang dari total tagihan.';
                            });
                            return;
                          }

                          setStateDialog(() => sedangProses = true);

                          await SheetsSyncService.instance
                              .tarikDataDariSheets(paksa: true);

                          String catatanFinal = catatanCtrl.text.trim();
                          if (potongan > 0 && catatanFinal.isEmpty) {
                            catatanFinal =
                                'Potongan harga sebesar ${_formatRupiah(potongan)}';
                          }

                          final notaSelesai =
                              await _controller.simpanTransaksiKasir(
                            keranjang: List<CartItemModel>.from(_keranjang),
                            namaKasir: widget.user.nama,
                            namaPelanggan: pelangganCtrl.text,
                            metodeBayar: metodeBayar,
                            potonganHarga: potongan,
                            uangDiterima: uangDiterima,
                            catatan: catatanFinal,
                          );

                          if (ctx.mounted) Navigator.pop(ctx);
                          setState(() => _keranjang.clear());
                          await _muatDataKatalog();
                          if (mounted) {
                            _bukaModalStrukBerhasil(notaSelesai);
                          }
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _checkoutGreen,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 18, vertical: 12),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                  icon: const Icon(Icons.check_circle_outline, size: 18),
                  label: Text(
                    sedangProses ? 'Menyimpan...' : 'Selesaikan Pembayaran',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  /// Modal Struk Transaksi Berhasil + Cetak Thermal Bluetooth / PDF / WhatsApp
  Future<void> _bukaModalStrukBerhasil(LaporanModel nota) async {
    final namaUsaha = _profilToko?.namaUsaha ?? 'Usaha Maju Bersama';
    final alamatUsaha = _profilToko?.alamat ?? '';
    final telpUsaha = _profilToko?.telepon ?? '';

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        content: SizedBox(
          width: 410,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: const BoxDecoration(
                    color: Color(0xFFDCFCE7),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.check_rounded,
                      size: 32, color: _checkoutGreen),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Transaksi Berhasil Dicatat!',
                  style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF0F172A)),
                ),
                const SizedBox(height: 4),
                Text(
                  nota.noNota,
                  style: const TextStyle(
                      fontSize: 12.5,
                      fontFamily: 'monospace',
                      color: Color(0xFF64748B)),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_adaLogoToko) ...[
                        Center(
                          child: _buildLogoTokoKotak(size: 44),
                        ),
                        const SizedBox(height: 8),
                      ],
                      Text(
                        namaUsaha.toUpperCase(),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            fontSize: 13.5, fontWeight: FontWeight.bold),
                      ),
                      if (alamatUsaha.isNotEmpty)
                        Text(
                          alamatUsaha,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              fontSize: 11, color: Color(0xFF64748B)),
                        ),
                      if (telpUsaha.isNotEmpty)
                        Text(
                          'WA/Telp: $telpUsaha',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              fontSize: 11, color: Color(0xFF64748B)),
                        ),
                      const Divider(height: 20),
                      ...nota.items.map(
                        (i) => Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  '${i.qty}x ${i.namaItem}',
                                  style: const TextStyle(
                                      fontSize: 12, color: Color(0xFF334155)),
                                ),
                              ),
                              Text(
                                _formatRupiah(i.subtotal),
                                style: const TextStyle(
                                    fontSize: 12, fontWeight: FontWeight.w600),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const Divider(height: 20),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Total Bayar',
                              style: TextStyle(
                                  fontSize: 13, fontWeight: FontWeight.bold)),
                          Text(_formatRupiah(nota.totalBayar),
                              style: const TextStyle(
                                  fontSize: 14, fontWeight: FontWeight.bold)),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Dibayar (${nota.metodeBayar})',
                              style: const TextStyle(
                                  fontSize: 12, color: Color(0xFF64748B))),
                          Text(_formatRupiah(nota.uangDiterima),
                              style: const TextStyle(fontSize: 12)),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Kembalian',
                              style: TextStyle(
                                  fontSize: 12, color: Color(0xFF64748B))),
                          Text(
                            _formatRupiah(nota.kembalian),
                            style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.bold,
                                color: _checkoutGreen),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                _buildBarisAksiCetakStruk(nota),
              ],
            ),
          ),
        ),
        actions: [
          SizedBox(
            width: double.infinity,
            height: 42,
            child: ElevatedButton(
              onPressed: () => Navigator.pop(ctx),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0F172A),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
              ),
              child: const Text('Transaksi Baru',
                  style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
    );
  }

  /// Bottom Sheet Keranjang khusus layar sempit / HP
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
              child: _buildPanelKeranjang(
                isBottomSheet: true,
                onStateChanged: () => setStateSheet(() {}),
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

  Widget _buildAvatarBulatProduk(String? pathGambar,
      {double radius = 34, bool isJasa = false}) {
    if (isJasa) {
      return CircleAvatar(
        radius: radius,
        backgroundColor: const Color(0xFFEEF2FF),
        child: Icon(Icons.build_circle_rounded,
            size: radius * 1.1, color: const Color(0xFF4F46E5)),
      );
    }

    if (pathGambar != null && pathGambar.isNotEmpty) {
      if (pathGambar.startsWith('http://') ||
          pathGambar.startsWith('https://')) {
        return CircleAvatar(
          radius: radius,
          backgroundColor: const Color(0xFFF1F5F9),
          backgroundImage: NetworkImage(pathGambar),
          onBackgroundImageError: (_, _) {},
        );
      }

      if (File(pathGambar).existsSync()) {
        return CircleAvatar(
          radius: radius,
          backgroundColor: const Color(0xFFF1F5F9),
          backgroundImage: FileImage(File(pathGambar)),
        );
      }
    }

    return CircleAvatar(
      radius: radius,
      backgroundColor: const Color(0xFFF1F5F9),
      child: Icon(Icons.inventory_2_outlined,
          size: radius * 0.9, color: const Color(0xFF64748B)),
    );
  }

  Widget _buildPanelKeranjang({
    bool isBottomSheet = false,
    VoidCallback? onStateChanged,
    VoidCallback? onCheckoutPressed,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: isBottomSheet
            ? const BorderRadius.vertical(top: Radius.circular(24))
            : const BorderRadius.horizontal(left: Radius.circular(26)),
        boxShadow: isBottomSheet
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 16,
                  offset: const Offset(-4, 0),
                ),
              ],
      ),
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (isBottomSheet)
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color: const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Text(
                    'Keranjang',
                    style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0F172A)),
                  ),
                  if (_totalQtyKeranjang > 0) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: _checkoutGreen,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '$_totalQtyKeranjang',
                        style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.bold,
                            color: Colors.white),
                      ),
                    ),
                  ],
                ],
              ),
              if (_keranjang.isNotEmpty)
                IconButton(
                  tooltip: 'Kosongkan Keranjang',
                  onPressed: () {
                    setState(() => _keranjang.clear());
                    onStateChanged?.call();
                  },
                  icon: const Icon(Icons.delete_sweep_outlined,
                      size: 21, color: Color(0xFFDC2626)),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: _keranjang.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 60,
                          height: 60,
                          decoration: const BoxDecoration(
                            color: _accentAmberSoft,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.shopping_basket_outlined,
                              size: 28, color: _accentAmber),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Keranjang Masih Kosong',
                          style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF334155)),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Pilih produk atau jasa untuk mulai transaksi.',
                          textAlign: TextAlign.center,
                          style:
                              TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
                        ),
                      ],
                    ),
                  )
                : ListView.separated(
                    itemCount: _keranjang.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final item = _keranjang[index];
                      return Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: const Color(0xFFF1F5F9)),
                        ),
                        child: Row(
                          children: [
                            _buildAvatarBulatProduk(
                              item.gambar,
                              radius: 20,
                              isJasa: item.tipeItem == 'jasa',
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${item.qty} × ${item.namaItem}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF0F172A),
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Row(
                                    children: [
                                      InkWell(
                                        onTap: () {
                                          setState(() {
                                            if (item.qty > 1) {
                                              item.qty -= 1;
                                            } else {
                                              _keranjang.removeAt(index);
                                            }
                                          });
                                          onStateChanged?.call();
                                        },
                                        child: Container(
                                          width: 28,
                                          height: 28,
                                          decoration: BoxDecoration(
                                            color: Colors.white,
                                            borderRadius:
                                                BorderRadius.circular(7),
                                            border: Border.all(
                                                color: const Color(0xFFCBD5E1)),
                                          ),
                                          child:
                                              const Icon(Icons.remove, size: 15),
                                        ),
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 10),
                                        child: Text(
                                          '${item.qty}',
                                          style: const TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.bold),
                                        ),
                                      ),
                                      InkWell(
                                        onTap: () {
                                          if (item.tipeItem == 'produk' &&
                                              item.qty >= item.maxStok) {
                                            _tampilkanSnack(
                                                'Mencapai batas stok (${item.maxStok}).',
                                                isError: true);
                                            return;
                                          }
                                          setState(() => item.qty += 1);
                                          onStateChanged?.call();
                                        },
                                        child: Container(
                                          width: 28,
                                          height: 28,
                                          decoration: BoxDecoration(
                                            color: _accentAmber,
                                            borderRadius:
                                                BorderRadius.circular(7),
                                          ),
                                          child: const Icon(Icons.add,
                                              size: 15, color: Colors.white),
                                        ),
                                      ),
                                      if (item.hargaFleksibel) ...[
                                        const SizedBox(width: 8),
                                        InkWell(
                                          onTap: () =>
                                              _bukaDialogEditTarifCustom(
                                            item,
                                            onUpdated: onStateChanged,
                                          ),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 7, vertical: 4),
                                            decoration: BoxDecoration(
                                              color: _accentAmberSoft,
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                              border: Border.all(
                                                  color: _accentAmberBorder),
                                            ),
                                            child: const Text(
                                              'Ubah Tarif',
                                              style: TextStyle(
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.bold,
                                                color: Color(0xFFB45309),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              _formatRupiah(item.subtotal),
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFFD97706),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: _accentAmberSoft.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: _accentAmberBorder, width: 1.2),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Subtotal',
                        style: TextStyle(
                            fontSize: 12.5, color: Color(0xFF475569))),
                    Text(
                      _formatRupiah(_subtotalKeranjang),
                      style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0F172A)),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Jumlah Item',
                        style: TextStyle(
                            fontSize: 12.5, color: Color(0xFF475569))),
                    Text(
                      '$_totalQtyKeranjang item',
                      style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFFD97706)),
                    ),
                  ],
                ),
                const Divider(height: 16, color: _accentAmberBorder),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Total',
                      style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0F172A)),
                    ),
                    Text(
                      _formatRupiah(_subtotalKeranjang),
                      style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFFD97706)),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 50,
            child: ElevatedButton(
              onPressed: _keranjang.isEmpty
                  ? null
                  : (onCheckoutPressed ?? _bukaModalCheckout),
              style: ElevatedButton.styleFrom(
                backgroundColor: _checkoutGreen,
                disabledBackgroundColor: const Color(0xFFCBD5E1),
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
              ),
              child: const Text(
                'Bayar / Checkout',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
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
        final isCompactScreen = width < 860;
        final isTabletWide = width >= 860 && width < 1180;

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
              // 1. TOP BAR RESPONSIF
              Row(
                children: [
                  _buildLogoTokoKotak(size: 44),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Container(
                      height: 44,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.03),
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
                          hintText: isCompactScreen
                              ? 'Cari produk atau jasa...'
                              : 'Cari nama barang, kode produk, atau layanan jasa...',
                          hintStyle: const TextStyle(
                              fontSize: 13, color: Color(0xFF94A3B8)),
                          prefixIcon: const Icon(Icons.search_rounded,
                              color: _accentAmber, size: 20),
                          suffixIcon: _kataKunci.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.close,
                                      size: 17, color: Color(0xFF94A3B8)),
                                  onPressed: () {
                                    _searchCtrl.clear();
                                    setState(() => _kataKunci = '');
                                  },
                                )
                              : null,
                          border: InputBorder.none,
                          contentPadding:
                              const EdgeInsets.symmetric(vertical: 12),
                        ),
                      ),
                    ),
                  ),

                  // Tombol Kembali ke Panel Admin (jika role punya izin manajemen)
                  if (_bolehKePanelAdmin) ...[
                    const SizedBox(width: 8),
                    SizedBox(
                      height: 44,
                      child: OutlinedButton(
                        onPressed: () {
                          Navigator.pushReplacement(
                            context,
                            MaterialPageRoute(
                              builder: (_) => AdminLayoutView(user: widget.user),
                            ),
                          );
                        },
                        style: OutlinedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: const Color(0xFF4F46E5),
                          side: const BorderSide(color: Color(0xFFC7D2FE)),
                          padding: EdgeInsets.symmetric(
                              horizontal: isCompactScreen ? 10 : 14),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.dashboard_customize_rounded,
                                size: 18, color: Color(0xFF4F46E5)),
                            if (!isCompactScreen) ...[
                              const SizedBox(width: 6),
                              const Text('Panel Admin',
                                  style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.bold)),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],

                  // Tombol Riwayat (hanya tampil jika role punya izin lihatRiwayatKasir)
                  if (_bolehLihatRiwayat) ...[
                    const SizedBox(width: 8),
                    SizedBox(
                      height: 44,
                      child: OutlinedButton(
                        onPressed: _bukaModalRiwayatKasir,
                        style: OutlinedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: const Color(0xFF1E293B),
                          side: const BorderSide(color: Color(0xFFE2E8F0)),
                          padding: EdgeInsets.symmetric(
                              horizontal: isCompactScreen ? 10 : 14),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.history_rounded,
                                size: 18, color: Color(0xFFD97706)),
                            if (!isCompactScreen) ...[
                              const SizedBox(width: 6),
                              const Text('Riwayat',
                                  style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.bold)),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],

                  if (!isCompactScreen) ...[
                    const SizedBox(width: 8),
                    Container(
                      height: 44,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Row(
                        children: [
                          const CircleAvatar(
                            radius: 13,
                            backgroundColor: _accentAmberSoft,
                            child: Icon(Icons.person_rounded,
                                size: 16, color: Color(0xFFB45309)),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            widget.user.nama,
                            style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF1E293B)),
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(width: 8),
                  SizedBox(
                    height: 44,
                    child: OutlinedButton(
                      onPressed: () {
                        Navigator.pushReplacement(
                          context,
                          MaterialPageRoute(builder: (_) => const LoginView()),
                        );
                      },
                      style: OutlinedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: const Color(0xFFDC2626),
                        side: const BorderSide(color: Color(0xFFFECACA)),
                        padding: EdgeInsets.symmetric(
                            horizontal: isCompactScreen ? 10 : 14),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.logout_rounded, size: 17),
                          if (!isCompactScreen) ...[
                            const SizedBox(width: 6),
                            const Text('Keluar',
                                style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.bold)),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 14),

              // 2. BANNER TOKO GELAP
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: isCompactScreen ? 16 : 24,
                  vertical: isCompactScreen ? 14 : 18,
                ),
                decoration: BoxDecoration(
                  color: _darkBannerBg,
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.08),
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
                                fontSize: 12, color: Color(0xFFCBD5E1)),
                          ),
                        ],
                      ),
                    ),
                    if (!isCompactScreen) ...[
                      _buildBannerStat(
                          '${_semuaProduk.length}'.padLeft(2, '0'),
                          'Total Produk'),
                      const SizedBox(width: 22),
                      _buildBannerStat(
                          '${_semuaKategori.length}'.padLeft(2, '0'),
                          'Kategori'),
                      if (_fiturJasaAktif) ...[
                        const SizedBox(width: 22),
                        _buildBannerStat(
                            '${_semuaJasa.length}'.padLeft(2, '0'),
                            'Layanan Jasa'),
                      ],
                    ],
                  ],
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
                            horizontal: 10, vertical: 8),
                        decoration: BoxDecoration(
                          color: aktif ? _accentAmber : Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: aktif
                                ? _accentAmber
                                : const Color(0xFFFEF3C7),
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
                                    ? Colors.white.withValues(alpha: 0.25)
                                    : _accentAmberSoft,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                _ikonUntukKategori(namaKat),
                                size: 17,
                                color: aktif
                                    ? Colors.white
                                    : const Color(0xFFD97706),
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
                                    : const Color(0xFF1E293B),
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
                        color: Color(0xFF0F172A)),
                  ),
                  Text(
                    '${gridItems.length} item tersedia',
                    style: const TextStyle(
                        fontSize: 12, color: Color(0xFF64748B)),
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
                                Icon(Icons.search_off_rounded,
                                    size: 42, color: Color(0xFF94A3B8)),
                                SizedBox(height: 10),
                                Text(
                                  'Item tidak ditemukan',
                                  style: TextStyle(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF334155)),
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
                                return _buildItemCard(
                                  nama: jasa.nama,
                                  subInfo: jasa.hargaFleksibel
                                      ? 'Tarif Custom • Fleksibel'
                                      : 'Tarif Tetap • Terkunci',
                                  harga: jasa.harga,
                                  isSelected: terpilih,
                                  isHabis: false,
                                  avatar: _buildAvatarBulatProduk(null,
                                      radius: 32, isJasa: true),
                                  onTap: () => _tambahJasaKeKeranjang(jasa),
                                );
                              } else {
                                final produk = entry['data'] as StokModel;
                                final terpilih =
                                    _adaDiKeranjang('produk', produk.kode);
                                final habis = produk.stok <= 0;
                                return _buildItemCard(
                                  nama: produk.nama,
                                  subInfo: habis
                                      ? 'Stok Habis (0 ${produk.satuan})'
                                      : 'Sisa ${produk.stok} ${produk.satuan} • ${produk.kode}',
                                  harga: produk.jual,
                                  isSelected: terpilih,
                                  isHabis: habis,
                                  avatar: _buildAvatarBulatProduk(produk.gambar,
                                      radius: 32),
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
            backgroundColor: const Color(0xFFF7F8FA),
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
                              ? const Color(0xFF1E293B)
                              : _checkoutGreen,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.18),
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
                                const Icon(Icons.shopping_bag_rounded,
                                    color: Colors.white, size: 22),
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
                                  _formatRupiah(_subtotalKeranjang),
                                  style: const TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                const Icon(Icons.keyboard_arrow_up_rounded,
                                    color: Colors.white, size: 22),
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
          backgroundColor: const Color(0xFFF7F8FA),
          body: SafeArea(
            child: Row(
              children: [
                Expanded(
                  flex: isTabletWide ? 6 : 7,
                  child: katalogPanel,
                ),
                Expanded(
                  flex: isTabletWide ? 4 : 3,
                  child: _buildPanelKeranjang(),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildBannerStat(String angka, String label) {
    return Column(
      children: [
        Text(
          angka,
          style: const TextStyle(
              fontSize: 20, fontWeight: FontWeight.bold, color: _accentAmber),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(fontSize: 11.5, color: Color(0xFFCBD5E1)),
        ),
      ],
    );
  }

  Widget _buildItemCard({
    required String nama,
    required String subInfo,
    required int harga,
    required bool isSelected,
    required bool isHabis,
    required Widget avatar,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: isHabis ? null : onTap,
      borderRadius: BorderRadius.circular(18),
      child: Stack(
        alignment: Alignment.topCenter,
        children: [
          Container(
            margin: const EdgeInsets.only(top: 28),
            padding: const EdgeInsets.fromLTRB(12, 42, 12, 12),
            decoration: BoxDecoration(
              color: isHabis
                  ? const Color(0xFFF1F5F9)
                  : (isSelected ? _accentAmber : Colors.white),
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  children: [
                    Text(
                      nama,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        height: 1.25,
                        color: isHabis
                            ? const Color(0xFF94A3B8)
                            : (isSelected
                                ? Colors.white
                                : const Color(0xFF0F172A)),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      subInfo,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 10.5,
                        color: isHabis
                            ? const Color(0xFFEF4444)
                            : (isSelected
                                ? Colors.white.withValues(alpha: 0.9)
                                : const Color(0xFF94A3B8)),
                      ),
                    ),
                  ],
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        _formatRupiah(harga),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: isHabis
                              ? const Color(0xFF94A3B8)
                              : (isSelected
                                  ? Colors.white
                                  : const Color(0xFF0F172A)),
                        ),
                      ),
                    ),
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: isHabis
                            ? const Color(0xFFCBD5E1)
                            : (isSelected ? Colors.white : _accentAmber),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.add_rounded,
                        size: 18,
                        color: isHabis
                            ? Colors.white
                            : (isSelected ? _accentAmber : Colors.white),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.10),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: avatar,
          ),
        ],
      ),
    );
  }
}