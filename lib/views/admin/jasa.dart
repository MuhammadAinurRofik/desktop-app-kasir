import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../../controllers/jasa_controller.dart';
import '../../models/jasa_model.dart';
import '../../models/role_model.dart';
import '../../models/user_model.dart';
import '../../services/sheets_sync_service.dart';

class AdminJasaView extends StatefulWidget {
  final UserModel? currentUser;

  const AdminJasaView({super.key, this.currentUser});

  @override
  State<AdminJasaView> createState() => _AdminJasaViewState();
}

class _AdminJasaViewState extends State<AdminJasaView> {
  final JasaController _jasaController = JasaController();
  List<JasaModel> _semuaJasa = [];
  bool _isLoading = true;
  bool _modulJasaAktif = true;
  String _filterTipe = 'Semua';

  String? _notifPesan;
  bool _notifIsError = false;
  Timer? _notifTimer;

  bool get _bolehKelolaJasa =>
      widget.currentUser?.punyaAkses(AppPermissions.kelolaStok) ?? true;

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

  final List<String> _opsiSatuanJasa = const [
    'per pengerjaan',
    'per unit / item',
    'per kg',
    'per jam',
    'per paket',
    'per kunjungan',
  ];

  @override
  void initState() {
    super.initState();
    _inisialisasiJasa();
  }

  Future<void> _inisialisasiJasa() async {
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
    final listJasa = await _jasaController.ambilSemuaJasa();
    final profil = await _jasaController.ambilProfilToko();
    if (!mounted) return;
    setState(() {
      _semuaJasa = listJasa;
      _modulJasaAktif = profil.fiturJasaAktif;
      _isLoading = false;
    });
  }

  String get _tanggalHariIni {
    final now = DateTime.now();
    final hari = _namaHari[now.weekday - 1];
    final bulan = _namaBulanSingkat[now.month - 1];
    return '$hari, ${now.day} $bulan ${now.year}';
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

  void _tampilkanNotif(String pesan, {bool isError = false}) {
    _notifTimer?.cancel();
    setState(() {
      _notifPesan = pesan;
      _notifIsError = isError;
    });
    _notifTimer = Timer(const Duration(milliseconds: 3500), () {
      if (mounted) setState(() => _notifPesan = null);
    });
  }

  int get _jumlahTarifTetap =>
      _semuaJasa.where((e) => !e.hargaFleksibel).length;
  int get _jumlahTarifCustom =>
      _semuaJasa.where((e) => e.hargaFleksibel).length;

  List<JasaModel> get _jasaTersaring {
    if (_filterTipe == 'Tarif Tetap') {
      return _semuaJasa.where((e) => !e.hargaFleksibel).toList();
    }
    if (_filterTipe == 'Tarif Custom') {
      return _semuaJasa.where((e) => e.hargaFleksibel).toList();
    }
    return _semuaJasa;
  }

  Future<void> _toggleModulJasa(bool val) async {
    if (!_bolehKelolaJasa) return;
    setState(() => _modulJasaAktif = val);
    await _jasaController.ubahStatusModulJasa(val);
    _tampilkanNotif(
      val
          ? 'Modul layanan jasa di layar kasir telah DIAKTIFKAN.'
          : 'Modul layanan jasa di layar kasir telah DINONAKTIFKAN.',
      isError: !val,
    );
  }

  Future<void> _bukaModalFormJasa({JasaModel? itemEdit}) async {
    if (!_bolehKelolaJasa) return;
    final isEdit = itemEdit != null;
    final namaCtrl = TextEditingController(text: itemEdit?.nama ?? '');
    final hargaCtrl = TextEditingController(
        text: itemEdit != null ? itemEdit.harga.toString() : '');
    final ketentuanCtrl = TextEditingController(
      text: itemEdit?.ketentuanKasir ?? 'Harga mati di kasir',
    );
    String satuanTerpilih =
        (itemEdit != null && _opsiSatuanJasa.contains(itemEdit.satuan))
            ? itemEdit.satuan
            : _opsiSatuanJasa.first;
    bool hargaFleksibel = itemEdit?.hargaFleksibel ?? false;
    String? errorModal;

    await showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setStateDialog) {
            final isSmallDialog = MediaQuery.of(ctx).size.width < 520;

            final opsiTetap = InkWell(
              onTap: () {
                setStateDialog(() {
                  hargaFleksibel = false;
                  if (ketentuanCtrl.text == 'Bisa disesuaikan di kasir') {
                    ketentuanCtrl.text = 'Harga mati di kasir';
                  }
                });
              },
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(vertical: 11, horizontal: 12),
                decoration: BoxDecoration(
                  color: !hargaFleksibel
                      ? const Color(0xFFEEF2FF)
                      : Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: !hargaFleksibel
                        ? const Color(0xFF4F46E5)
                        : const Color(0xFFCBD5E1),
                    width: !hargaFleksibel ? 1.5 : 1,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.lock_outline_rounded,
                      size: 16,
                      color: !hargaFleksibel
                          ? const Color(0xFF4F46E5)
                          : const Color(0xFF64748B),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Tarif Tetap (Terkunci)',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: !hargaFleksibel
                              ? const Color(0xFF4F46E5)
                              : const Color(0xFF475569),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );

            final opsiCustom = InkWell(
              onTap: () {
                setStateDialog(() {
                  hargaFleksibel = true;
                  if (ketentuanCtrl.text == 'Harga mati di kasir') {
                    ketentuanCtrl.text = 'Bisa disesuaikan di kasir';
                  }
                });
              },
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(vertical: 11, horizontal: 12),
                decoration: BoxDecoration(
                  color: hargaFleksibel
                      ? const Color(0xFFFFFBEB)
                      : Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: hargaFleksibel
                        ? const Color(0xFFD97706)
                        : const Color(0xFFCBD5E1),
                    width: hargaFleksibel ? 1.5 : 1,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.tune_rounded,
                      size: 16,
                      color: hargaFleksibel
                          ? const Color(0xFFD97706)
                          : const Color(0xFF64748B),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Tarif Custom (Fleksibel)',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: hargaFleksibel
                              ? const Color(0xFFB45309)
                              : const Color(0xFF475569),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );

            return AlertDialog(
              backgroundColor: Colors.white,
              insetPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18)),
              titlePadding: const EdgeInsets.fromLTRB(20, 18, 12, 10),
              contentPadding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              actionsPadding: const EdgeInsets.fromLTRB(20, 4, 20, 18),
              title: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      isEdit ? 'Edit Layanan Jasa' : 'Tambah Layanan Jasa Baru',
                      style: const TextStyle(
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
                width: 470,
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
                          ),
                          child: Text(errorModal!,
                              style: const TextStyle(
                                  fontSize: 12, color: Color(0xFFDC2626))),
                        ),
                        const SizedBox(height: 12),
                      ],
                      const Text('Nama Layanan Jasa',
                          style: TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 6),
                      TextField(
                        controller: namaCtrl,
                        decoration: InputDecoration(
                          hintText:
                              'Contoh: Ganti Oli Mesin & Cek Tekanan Ban',
                          hintStyle: const TextStyle(
                              fontSize: 12.5, color: Color(0xFF94A3B8)),
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10)),
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 12),
                        ),
                      ),
                      const SizedBox(height: 14),
                      const Text('Konsep Tarif di Kasir',
                          style: TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 6),
                      if (isSmallDialog) ...[
                        opsiTetap,
                        const SizedBox(height: 8),
                        opsiCustom,
                      ] else
                        Row(
                          children: [
                            Expanded(child: opsiTetap),
                            const SizedBox(width: 10),
                            Expanded(child: opsiCustom),
                          ],
                        ),
                      const SizedBox(height: 14),
                      if (isSmallDialog) ...[
                        const Text('Satuan Layanan',
                            style: TextStyle(
                                fontSize: 12, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 6),
                        DropdownButtonFormField<String>(
                          initialValue: satuanTerpilih,
                          isExpanded: true,
                          items: _opsiSatuanJasa
                              .map((s) => DropdownMenuItem(
                                  value: s,
                                  child: Text(s,
                                      style: const TextStyle(fontSize: 12.5))))
                              .toList(),
                          onChanged: (v) =>
                              setStateDialog(() => satuanTerpilih = v!),
                          decoration: InputDecoration(
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10)),
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 10),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          hargaFleksibel
                              ? 'Tarif Acuan Awal (Rp)'
                              : 'Tarif Baku (Rp)',
                          style: const TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          controller: hargaCtrl,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            hintText: '15000',
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10)),
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 12),
                          ),
                        ),
                      ] else
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('Satuan Layanan',
                                      style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600)),
                                  const SizedBox(height: 6),
                                  DropdownButtonFormField<String>(
                                    initialValue: satuanTerpilih,
                                    isExpanded: true,
                                    items: _opsiSatuanJasa
                                        .map((s) => DropdownMenuItem(
                                            value: s,
                                            child: Text(s,
                                                style: const TextStyle(
                                                    fontSize: 12.5))))
                                        .toList(),
                                    onChanged: (v) => setStateDialog(
                                        () => satuanTerpilih = v!),
                                    decoration: InputDecoration(
                                      border: OutlineInputBorder(
                                          borderRadius:
                                              BorderRadius.circular(10)),
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                              horizontal: 12, vertical: 10),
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
                                  Text(
                                    hargaFleksibel
                                        ? 'Tarif Acuan Awal (Rp)'
                                        : 'Tarif Baku (Rp)',
                                    style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600),
                                  ),
                                  const SizedBox(height: 6),
                                  TextField(
                                    controller: hargaCtrl,
                                    keyboardType: TextInputType.number,
                                    decoration: InputDecoration(
                                      hintText: '15000',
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
                          ],
                        ),
                      const SizedBox(height: 14),
                      const Text('Catatan / Ketentuan untuk Kasir',
                          style: TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 6),
                      TextField(
                        controller: ketentuanCtrl,
                        decoration: InputDecoration(
                          hintText:
                              'Contoh: Harga mati di kasir / Menyesuaikan tingkat kerusakan',
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10)),
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 12),
                        ),
                      ),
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
                          onPressed: () => Navigator.pop(ctx),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFF475569),
                            side: const BorderSide(color: Color(0xFFCBD5E1)),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10)),
                          ),
                          child: const Text('Batal',
                              style: TextStyle(fontWeight: FontWeight.w600)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: SizedBox(
                        height: 42,
                        child: ElevatedButton(
                          onPressed: () async {
                            await SheetsSyncService.instance
                                .tarikDataDariSheets(paksa: true);

                            final hargaAngka =
                                int.tryParse(hargaCtrl.text) ?? 0;
                            String? err;
                            if (isEdit) {
                              err = await _jasaController.editJasa(
                                JasaModel(
                                  id: itemEdit.id,
                                  kode: itemEdit.kode,
                                  nama: namaCtrl.text.trim(),
                                  satuan: satuanTerpilih,
                                  ketentuanKasir:
                                      ketentuanCtrl.text.trim().isEmpty
                                          ? (hargaFleksibel
                                              ? 'Bisa disesuaikan di kasir'
                                              : 'Harga mati di kasir')
                                          : ketentuanCtrl.text.trim(),
                                  harga: hargaAngka,
                                  hargaFleksibel: hargaFleksibel,
                                ),
                              );
                            } else {
                              err = await _jasaController.tambahJasa(
                                nama: namaCtrl.text,
                                satuan: satuanTerpilih,
                                ketentuanKasir: ketentuanCtrl.text,
                                harga: hargaAngka,
                                hargaFleksibel: hargaFleksibel,
                              );
                            }

                            if (err != null) {
                              setStateDialog(() => errorModal = err);
                              return;
                            }

                            if (ctx.mounted) Navigator.pop(ctx);
                            await _muatData();
                            _tampilkanNotif(
                              isEdit
                                  ? 'Layanan "${namaCtrl.text.trim()}" berhasil diperbarui.'
                                  : 'Layanan "${namaCtrl.text.trim()}" berhasil ditambahkan.',
                            );
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF4F46E5),
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10)),
                          ),
                          child: Text(
                            isEdit ? 'Simpan Perubahan' : 'Simpan Layanan',
                            style: const TextStyle(fontWeight: FontWeight.w600),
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

  Future<void> _konfirmasiHapusJasa(JasaModel item) async {
    if (!_bolehKelolaJasa) return;
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        insetPadding:
            const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Hapus Layanan Jasa?',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        content: Text(
          'Layanan "${item.nama}" (${item.kode}) akan dihapus dari katalog.',
          style: const TextStyle(fontSize: 13, color: Color(0xFF475569)),
        ),
        actions: [
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 40,
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(ctx),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF475569),
                      side: const BorderSide(color: Color(0xFFCBD5E1)),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                    child: const Text('Batal'),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: SizedBox(
                  height: 40,
                  child: ElevatedButton(
                    onPressed: () async {
                      Navigator.pop(ctx);
                      if (item.id != null) {
                        await SheetsSyncService.instance
                            .tarikDataDariSheets(paksa: true);
                        await _jasaController.hapusJasa(item.id!);
                        await _muatData();
                        _tampilkanNotif('Layanan "${item.nama}" telah dihapus.',
                            isError: true);
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFDC2626),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                    child: const Text('Ya, Hapus'),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatCardBox({
    required String judul,
    required Color judulColor,
    required String nilai,
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required Color borderColor,
    bool compact = false,
  }) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 14 : 22,
        vertical: compact ? 13 : 18,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  judul,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: compact ? 11 : 12,
                    fontWeight: FontWeight.w600,
                    color: judulColor,
                  ),
                ),
                const SizedBox(height: 5),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    nilai,
                    style: TextStyle(
                      fontSize: compact ? 16.5 : 21,
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFF0A0A0A),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            width: compact ? 34 : 38,
            height: compact ? 34 : 38,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: compact ? 17 : 19, color: iconColor),
          ),
        ],
      ),
    );
  }

  Widget _buildMobileJasaCard(JasaModel item) {
    return Container(
      padding: const EdgeInsets.all(15),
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
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  item.kode,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontFamily: 'monospace',
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF334155),
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: item.hargaFleksibel
                      ? const Color(0xFFFEF3C7)
                      : const Color(0xFFEEF2FF),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: item.hargaFleksibel
                        ? const Color(0xFFFDE68A)
                        : const Color(0xFFC7D2FE),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      item.hargaFleksibel
                          ? Icons.tune_rounded
                          : Icons.lock_outline_rounded,
                      size: 13,
                      color: item.hargaFleksibel
                          ? const Color(0xFFB45309)
                          : const Color(0xFF4F46E5),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      item.hargaFleksibel
                          ? 'Fleksibel di Kasir'
                          : 'Terkunci di Kasir',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: item.hargaFleksibel
                            ? const Color(0xFFB45309)
                            : const Color(0xFF4F46E5),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            item.nama,
            style: const TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.bold,
              color: Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 6),
          Text.rich(
            TextSpan(
              style: const TextStyle(fontSize: 12, color: Color(0xFF475569)),
              children: [
                const TextSpan(text: 'Satuan: '),
                TextSpan(
                  text: item.satuan,
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                ),
                TextSpan(text: '  •  ${item.ketentuanKasir}'),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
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
                      Text(
                        item.hargaFleksibel
                            ? 'Tarif Acuan'
                            : 'Tarif Baku (Harga Mati)',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: item.hargaFleksibel
                              ? const Color(0xFFD97706)
                              : const Color(0xFF4F46E5),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _formatRupiah(item.harga),
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                    ],
                  ),
                ),
                if (_bolehKelolaJasa) ...[
                  InkWell(
                    onTap: () => _bukaModalFormJasa(itemEdit: item),
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEEF2FF),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFC7D2FE)),
                      ),
                      child: const Text(
                        'Edit',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF4F46E5),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  InkWell(
                    onTap: () => _konfirmasiHapusJasa(item),
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF2F2),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFFECACA)),
                      ),
                      child: const Icon(
                        Icons.delete_outline_rounded,
                        size: 18,
                        color: Color(0xFFDC2626),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final listTampil = _jasaTersaring;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompact = constraints.maxWidth < 840;

        final modulSwitchChip = Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: _modulJasaAktif
                  ? const Color(0xFFC7D2FE)
                  : const Color(0xFFE2E8F0),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                _modulJasaAktif
                    ? Icons.check_circle_rounded
                    : Icons.pause_circle_outline_rounded,
                size: 15,
                color: _modulJasaAktif
                    ? const Color(0xFF4F46E5)
                    : const Color(0xFF94A3B8),
              ),
              const SizedBox(width: 6),
              Text(
                _modulJasaAktif
                    ? 'Modul Jasa Kasir: Aktif'
                    : 'Modul Jasa Kasir: Nonaktif',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: _modulJasaAktif
                      ? const Color(0xFF3730A3)
                      : const Color(0xFF64748B),
                ),
              ),
              if (_bolehKelolaJasa) ...[
                const SizedBox(width: 6),
                SizedBox(
                  height: 24,
                  width: 38,
                  child: FittedBox(
                    fit: BoxFit.contain,
                    child: Switch(
                      value: _modulJasaAktif,
                      activeTrackColor: const Color(0xFF4F46E5),
                      onChanged: _toggleModulJasa,
                    ),
                  ),
                ),
              ],
            ],
          ),
        );

        final dropdownFilter = Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFCBD5E1)),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: _filterTipe,
              isExpanded: isCompact,
              icon: const Icon(Icons.keyboard_arrow_down_rounded,
                  color: Color(0xFF334155)),
              items: const ['Semua', 'Tarif Tetap', 'Tarif Custom']
                  .map((t) => DropdownMenuItem(
                        value: t,
                        child: Text(
                          t == 'Semua' ? 'Semua konsep tarif' : t,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                            color: Color(0xFF1E293B),
                          ),
                        ),
                      ))
                  .toList(),
              onChanged: (val) => setState(() => _filterTipe = val!),
            ),
          ),
        );

        final btnTambahJasa = SizedBox(
          height: 40,
          child: ElevatedButton.icon(
            onPressed: () => _bukaModalFormJasa(),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF4F46E5),
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
            icon: const Icon(Icons.add_circle_outline, size: 17),
            label: const Text(
              'Tambah Layanan Jasa',
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
            ),
          ),
        );

        final notifBanner = AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          child: _notifPesan == null
              ? const SizedBox.shrink()
              : Container(
                  key: ValueKey(_notifPesan),
                  margin: const EdgeInsets.only(bottom: 12),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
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
                        size: 18,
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
                        child: Icon(
                          Icons.close_rounded,
                          size: 16,
                          color: _notifIsError
                              ? const Color(0xFFDC2626)
                              : const Color(0xFF059669),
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
                  'Katalog pelayanan jasa',
                  style: TextStyle(
                    fontSize: 18.5,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF0A0A0A),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    modulSwitchChip,
                    Row(
                      mainAxisSize: MainAxisSize.min,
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
                  ],
                ),

                const SizedBox(height: 14),

                _buildStatCardBox(
                  judul: 'Total layanan terdaftar',
                  judulColor: const Color(0xFF64748B),
                  nilai: '${_semuaJasa.length} Layanan',
                  icon: Icons.format_list_bulleted_rounded,
                  iconBg: const Color(0xFFF1F5F9),
                  iconColor: const Color(0xFF475569),
                  borderColor: const Color(0xFFE2E8F0),
                  compact: true,
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _buildStatCardBox(
                        judul: 'Tarif Tetap',
                        judulColor: const Color(0xFF4F46E5),
                        nilai: '$_jumlahTarifTetap',
                        icon: Icons.lock_outline_rounded,
                        iconBg: const Color(0xFFEEF2FF),
                        iconColor: const Color(0xFF4F46E5),
                        borderColor: const Color(0xFFC7D2FE),
                        compact: true,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _buildStatCardBox(
                        judul: 'Tarif Custom',
                        judulColor: const Color(0xFFD97706),
                        nilai: '$_jumlahTarifCustom',
                        icon: Icons.tune_rounded,
                        iconBg: const Color(0xFFFEF3C7),
                        iconColor: const Color(0xFFD97706),
                        borderColor: const Color(0xFFFDE68A),
                        compact: true,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 14),

                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.03),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Katalog Layanan & Konsep Tarif Jasa',
                        style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF0A0A0A)),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Daftar layanan tarif tetap maupun tarif custom sesuai kondisi lapangan.',
                        style:
                            TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                      ),
                      const SizedBox(height: 12),
                      dropdownFilter,
                      if (_bolehKelolaJasa) ...[
                        const SizedBox(height: 10),
                        btnTambahJasa,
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
                          child: const Icon(Icons.design_services_outlined,
                              size: 26, color: Color(0xFF64748B)),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Belum Ada Layanan Jasa Terdaftar',
                          style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF0A0A0A)),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _bolehKelolaJasa
                              ? 'Ketuk tombol "Tambah Layanan Jasa" untuk menambahkan daftar jasa.'
                              : 'Belum ada layanan jasa yang terdaftar di katalog.',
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
                        _buildMobileJasaCard(listTampil[index]),
                  ),
              ],
            ),
          );
        }

        final targetHeight =
            constraints.maxHeight > 660 ? constraints.maxHeight : 660.0;

        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(32, 26, 32, 28),
          child: SizedBox(
            height: targetHeight - 54,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Katalog pelayanan jasa',
                      style: TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0A0A0A),
                      ),
                    ),
                    Row(
                      children: [
                        modulSwitchChip,
                        const SizedBox(width: 18),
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

                const SizedBox(height: 18),

                Row(
                  children: [
                    Expanded(
                      child: _buildStatCardBox(
                        judul: 'Total layanan terdaftar',
                        judulColor: const Color(0xFF64748B),
                        nilai: '${_semuaJasa.length} Layanan',
                        icon: Icons.format_list_bulleted_rounded,
                        iconBg: const Color(0xFFF1F5F9),
                        iconColor: const Color(0xFF475569),
                        borderColor: const Color(0xFFE2E8F0),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: _buildStatCardBox(
                        judul: 'Jasa tarif tetap (Terkunci)',
                        judulColor: const Color(0xFF4F46E5),
                        nilai: '$_jumlahTarifTetap Layanan',
                        icon: Icons.lock_outline_rounded,
                        iconBg: const Color(0xFFEEF2FF),
                        iconColor: const Color(0xFF4F46E5),
                        borderColor: const Color(0xFFC7D2FE),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: _buildStatCardBox(
                        judul: 'Jasa tarif custom (Fleksibel)',
                        judulColor: const Color(0xFFD97706),
                        nilai: '$_jumlahTarifCustom Layanan',
                        icon: Icons.tune_rounded,
                        iconBg: const Color(0xFFFEF3C7),
                        iconColor: const Color(0xFFD97706),
                        borderColor: const Color(0xFFFDE68A),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 16),

                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.03),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Katalog Layanan & Konsep Tarif Jasa',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF0A0A0A),
                              ),
                            ),
                            SizedBox(height: 4),
                            Text.rich(
                              TextSpan(
                                style: TextStyle(
                                    fontSize: 12, color: Color(0xFF64748B)),
                                children: [
                                  TextSpan(text: 'Daftar layanan dengan '),
                                  TextSpan(
                                    text: 'Tarif Tetap',
                                    style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF1E293B)),
                                  ),
                                  TextSpan(
                                      text: ' (terkunci di kasir) maupun '),
                                  TextSpan(
                                    text: 'Tarif Custom',
                                    style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF1E293B)),
                                  ),
                                  TextSpan(
                                      text: ' (menyesuaikan kondisi lapangan)'),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 20),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          dropdownFilter,
                          if (_bolehKelolaJasa) ...[
                            const SizedBox(width: 10),
                            btnTambahJasa,
                          ],
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),
                notifBanner,

                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.03),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(28, 18, 28, 14),
                          child: Row(
                            children: [
                              const Expanded(
                                flex: 2,
                                child: Text(
                                  'KODE\nJASA',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF1E293B)),
                                ),
                              ),
                              const Expanded(
                                flex: 4,
                                child: Text(
                                  'NAMA LAYANAN SERVIS',
                                  style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF1E293B)),
                                ),
                              ),
                              const Expanded(
                                flex: 3,
                                child: Center(
                                  child: Text(
                                    'KONSEP TARIF',
                                    style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF1E293B)),
                                  ),
                                ),
                              ),
                              const Expanded(
                                flex: 4,
                                child: Text(
                                  'SATUAN & KETENTUAN KASIR',
                                  style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF1E293B)),
                                ),
                              ),
                              const Expanded(
                                flex: 3,
                                child: Align(
                                  alignment: Alignment.centerRight,
                                  child: Text(
                                    'TARIF BAKU / ACUAN',
                                    style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF1E293B)),
                                  ),
                                ),
                              ),
                              if (_bolehKelolaJasa)
                                const Expanded(
                                  flex: 2,
                                  child: Center(
                                    child: Text(
                                      'AKSI',
                                      style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.bold,
                                          color: Color(0xFF1E293B)),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const Divider(height: 1, color: Color(0xFFF1F5F9)),
                        Expanded(
                          child: _isLoading
                              ? const Center(child: CircularProgressIndicator())
                              : listTampil.isEmpty
                                  ? Center(
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Container(
                                            width: 54,
                                            height: 54,
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFF1F5F9),
                                              borderRadius:
                                                  BorderRadius.circular(14),
                                            ),
                                            child: const Icon(
                                                Icons.design_services_outlined,
                                                size: 26,
                                                color: Color(0xFF64748B)),
                                          ),
                                          const SizedBox(height: 12),
                                          const Text(
                                            'Belum Ada Layanan Jasa Terdaftar',
                                            style: TextStyle(
                                                fontSize: 14.5,
                                                fontWeight: FontWeight.bold,
                                                color: Color(0xFF0A0A0A)),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            _bolehKelolaJasa
                                                ? 'Klik tombol "Tambah Layanan Jasa" untuk mulai menambahkan daftar jasa.'
                                                : 'Belum ada layanan jasa yang terdaftar di katalog.',
                                            style: const TextStyle(
                                                fontSize: 12,
                                                color: Color(0xFF64748B)),
                                          ),
                                        ],
                                      ),
                                    )
                                  : ListView.separated(
                                      itemCount: listTampil.length,
                                      separatorBuilder: (_, _) => const Divider(
                                          height: 1, color: Color(0xFFF1F5F9)),
                                      itemBuilder: (context, index) {
                                        final item = listTampil[index];
                                        return Padding(
                                          padding: const EdgeInsets.symmetric(
                                              vertical: 16, horizontal: 28),
                                          child: Row(
                                            children: [
                                              Expanded(
                                                flex: 2,
                                                child: Center(
                                                  child: Text(
                                                    item.kode,
                                                    style: const TextStyle(
                                                      fontSize: 13,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      color: Color(0xFF0F172A),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                              Expanded(
                                                flex: 4,
                                                child: Padding(
                                                  padding:
                                                      const EdgeInsets.only(
                                                          right: 12),
                                                  child: Text(
                                                    item.nama,
                                                    style: const TextStyle(
                                                      fontSize: 13.5,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      color: Color(0xFF0F172A),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                              Expanded(
                                                flex: 3,
                                                child: Center(
                                                  child: Container(
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                        horizontal: 12,
                                                        vertical: 6),
                                                    decoration: BoxDecoration(
                                                      color: item.hargaFleksibel
                                                          ? const Color(
                                                              0xFFFEF3C7)
                                                          : const Color(
                                                              0xFFEEF2FF),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              8),
                                                      border: Border.all(
                                                        color: item
                                                                .hargaFleksibel
                                                            ? const Color(
                                                                0xFFFDE68A)
                                                            : const Color(
                                                                0xFFC7D2FE),
                                                      ),
                                                    ),
                                                    child: Row(
                                                      mainAxisSize:
                                                          MainAxisSize.min,
                                                      children: [
                                                        Icon(
                                                          item.hargaFleksibel
                                                              ? Icons
                                                                  .tune_rounded
                                                              : Icons
                                                                  .lock_outline_rounded,
                                                          size: 14,
                                                          color: item
                                                                  .hargaFleksibel
                                                              ? const Color(
                                                                  0xFFB45309)
                                                              : const Color(
                                                                  0xFF4F46E5),
                                                        ),
                                                        const SizedBox(
                                                            width: 6),
                                                        Text(
                                                          item.hargaFleksibel
                                                              ? 'Fleksibel\ndi Kasir'
                                                              : 'Terkunci\ndi Kasir',
                                                          textAlign:
                                                              TextAlign.center,
                                                          style: TextStyle(
                                                            fontSize: 11,
                                                            height: 1.2,
                                                            fontWeight:
                                                                FontWeight.bold,
                                                            color: item
                                                                    .hargaFleksibel
                                                                ? const Color(
                                                                    0xFFB45309)
                                                                : const Color(
                                                                    0xFF4F46E5),
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                              ),
                                              Expanded(
                                                flex: 4,
                                                child: Text.rich(
                                                  TextSpan(
                                                    style: const TextStyle(
                                                        fontSize: 12.5,
                                                        color:
                                                            Color(0xFF334155)),
                                                    children: [
                                                      const TextSpan(
                                                          text: 'Satuan: '),
                                                      TextSpan(
                                                        text: item.satuan,
                                                        style: const TextStyle(
                                                            fontWeight:
                                                                FontWeight.bold,
                                                            color: Color(
                                                                0xFF0F172A)),
                                                      ),
                                                      TextSpan(
                                                          text:
                                                              ' • ${item.ketentuanKasir}'),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                              Expanded(
                                                flex: 3,
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.end,
                                                  children: [
                                                    Text(
                                                      _formatRupiah(item.harga),
                                                      style: const TextStyle(
                                                        fontSize: 13.5,
                                                        fontWeight:
                                                            FontWeight.bold,
                                                        color:
                                                            Color(0xFF0F172A),
                                                      ),
                                                    ),
                                                    const SizedBox(height: 2),
                                                    Text(
                                                      item.hargaFleksibel
                                                          ? 'Tarif Acuan'
                                                          : 'Harga Mati',
                                                      style: TextStyle(
                                                        fontSize: 10.5,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        color: item
                                                                .hargaFleksibel
                                                            ? const Color(
                                                                0xFFD97706)
                                                            : const Color(
                                                                0xFF4F46E5),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              if (_bolehKelolaJasa)
                                                Expanded(
                                                  flex: 2,
                                                  child: Row(
                                                    mainAxisAlignment:
                                                        MainAxisAlignment
                                                            .center,
                                                    children: [
                                                      InkWell(
                                                        onTap: () =>
                                                            _bukaModalFormJasa(
                                                                itemEdit: item),
                                                        borderRadius:
                                                            BorderRadius
                                                                .circular(6),
                                                        child: Container(
                                                          padding:
                                                              const EdgeInsets
                                                                  .symmetric(
                                                                  horizontal:
                                                                      10,
                                                                  vertical: 6),
                                                          decoration:
                                                              BoxDecoration(
                                                            color: const Color(
                                                                0xFFEEF2FF),
                                                            borderRadius:
                                                                BorderRadius
                                                                    .circular(
                                                                        6),
                                                            border: Border.all(
                                                                color: const Color(
                                                                    0xFFC7D2FE)),
                                                          ),
                                                          child: const Text(
                                                            'Edit',
                                                            style: TextStyle(
                                                              fontSize: 11.5,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .bold,
                                                              color: Color(
                                                                  0xFF4F46E5),
                                                            ),
                                                          ),
                                                        ),
                                                      ),
                                                      const SizedBox(width: 6),
                                                      InkWell(
                                                        onTap: () =>
                                                            _konfirmasiHapusJasa(
                                                                item),
                                                        borderRadius:
                                                            BorderRadius
                                                                .circular(6),
                                                        child: Container(
                                                          padding:
                                                              const EdgeInsets
                                                                  .all(6),
                                                          decoration:
                                                              BoxDecoration(
                                                            color: const Color(
                                                                0xFFFEF2F2),
                                                            borderRadius:
                                                                BorderRadius
                                                                    .circular(
                                                                        6),
                                                            border: Border.all(
                                                                color: const Color(
                                                                    0xFFFECACA)),
                                                          ),
                                                          child: const Icon(
                                                            Icons
                                                                .delete_outline_rounded,
                                                            size: 16,
                                                            color: Color(
                                                                0xFFDC2626),
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                            ],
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