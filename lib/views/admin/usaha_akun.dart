import 'dart:async';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import '../../controllers/usaha_akun_controller.dart';
import '../../models/user_model.dart';
import '../../services/app_storage_service.dart';
import '../../services/sheets_sync_service.dart';

class AdminUsahaAkunView extends StatefulWidget {
  final UserModel currentUser;
  final VoidCallback? onProfilTersimpan;

  const AdminUsahaAkunView({
    super.key,
    required this.currentUser,
    this.onProfilTersimpan,
  });

  @override
  State<AdminUsahaAkunView> createState() => _AdminUsahaAkunViewState();
}

class _AdminUsahaAkunViewState extends State<AdminUsahaAkunView> {
  final UsahaAkunController _controller = UsahaAkunController();

  final TextEditingController _namaUsahaCtrl = TextEditingController();
  final TextEditingController _telpCtrl = TextEditingController();
  final TextEditingController _alamatCtrl = TextEditingController();
  final TextEditingController _webhookUrlCtrl = TextEditingController();

  String _jenisUsahaTerpilih = 'Campuran (Produk & Jasa)';
  String? _logoPath;
  List<UserModel> _daftarAkun = [];
  bool _isLoading = true;
  bool _isSavingUsaha = false;
  bool _isSyncingSheets = false;

  String? _notifPesan;
  bool _notifIsError = false;
  Timer? _notifTimer;

  final List<String> _opsiJenisUsaha = const [
    'Campuran (Produk & Jasa)',
    'Retail / Toko / Warung',
    'Kuliner / Kafe / F&B',
    'Bengkel / Servis & Teknis',
    'Salon / Barbershop / Kecantikan',
    'Laundry / Jasa Harian',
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
    _inisialisasiHalaman();
  }

  Future<void> _inisialisasiHalaman() async {
    await SheetsSyncService.instance.tarikDataDariSheets();
    if (mounted) {
      await _muatData();
    }
  }

  @override
  void dispose() {
    _notifTimer?.cancel();
    _namaUsahaCtrl.dispose();
    _telpCtrl.dispose();
    _alamatCtrl.dispose();
    _webhookUrlCtrl.dispose();
    super.dispose();
  }

  Future<void> _muatData() async {
    setState(() => _isLoading = true);
    final profil = await _controller.ambilProfilUsaha();
    final akunList = await _controller.ambilSemuaAkun();

    String savedUrl = SheetsSyncService.instance.webhookUrl;
    if (savedUrl.isEmpty) {
      savedUrl = await AppStorageService.instance.bacaWebhookUrl();
      SheetsSyncService.instance.webhookUrl = savedUrl;
    }

    if (!mounted) return;

    setState(() {
      _namaUsahaCtrl.text = profil.namaUsaha;
      _telpCtrl.text = profil.telepon;
      _alamatCtrl.text = profil.alamat;
      _logoPath = profil.logoPath;
      _webhookUrlCtrl.text = savedUrl;
      _jenisUsahaTerpilih = _opsiJenisUsaha.contains(profil.jenisUsaha)
          ? profil.jenisUsaha
          : _opsiJenisUsaha.first;
      _daftarAkun = akunList;
      _isLoading = false;
    });
  }

  String get _tanggalHariIni {
    final now = DateTime.now();
    final hari = _namaHari[now.weekday - 1];
    final bulan = _namaBulanSingkat[now.month - 1];
    return '$hari, ${now.day} $bulan ${now.year}';
  }

  bool get _adaLogoValid {
    if (_logoPath == null || _logoPath!.isEmpty) return false;
    if (_logoPath!.startsWith('http://') || _logoPath!.startsWith('https://')) {
      return true;
    }
    return File(_logoPath!).existsSync();
  }

  void _tampilkanNotif(String pesan, {bool isError = false}) {
    _notifTimer?.cancel();
    setState(() {
      _notifPesan = pesan;
      _notifIsError = isError;
    });
    _notifTimer = Timer(const Duration(milliseconds: 3800), () {
      if (mounted) setState(() => _notifPesan = null);
    });
  }

  Future<void> _pilihLogoUsaha() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.image,
      allowMultiple: false,
    );

    if (result != null && result.files.single.path != null) {
      final pathAsli = result.files.single.path!;
      String destPath = pathAsli;

      try {
        final saved = await AppStorageService.instance.simpanGambarPermanen(
          pathAsli,
          prefix: 'logo_usaha',
        );
        if (saved.isNotEmpty && File(saved).existsSync()) {
          destPath = saved;
        }
      } catch (_) {
        destPath = pathAsli;
      }

      if (!mounted) return;
      setState(() {
        _logoPath = destPath;
      });
    }
  }

  Future<void> _simpanIdentitasUsaha() async {
    setState(() => _isSavingUsaha = true);

    final urlBersih = _webhookUrlCtrl.text.trim();
    SheetsSyncService.instance.webhookUrl = urlBersih;
    await AppStorageService.instance.simpanWebhookUrl(urlBersih);

    // Jika logo adalah file lokal baru dan URL Apps Script sudah diisi, unggah ke Google Drive
    String? logoFinal = _logoPath;
    bool gagalUploadDrive = false;

    if (logoFinal != null &&
        logoFinal.isNotEmpty &&
        !logoFinal.startsWith('http://') &&
        !logoFinal.startsWith('https://') &&
        urlBersih.isNotEmpty) {
      final fileLogo = File(logoFinal);
      if (await fileLogo.exists()) {
        final urlDrive = await SheetsSyncService.instance
            .uploadGambarKeDrive(fileLogo, prefix: 'logo_usaha');
        if (urlDrive != null && urlDrive.isNotEmpty) {
          logoFinal = urlDrive;
          _logoPath = urlDrive;
        } else {
          gagalUploadDrive = true;
        }
      }
    }

    final err = await _controller.simpanProfilUsaha(
      namaUsaha: _namaUsahaCtrl.text,
      jenisUsaha: _jenisUsahaTerpilih,
      alamat: _alamatCtrl.text,
      telepon: _telpCtrl.text,
      logoPath: logoFinal,
    );

    // Sinkronkan Profil, Akun & tarik pembaruan terbaru dari Google Sheets
    if (err == null && urlBersih.isNotEmpty) {
      await SheetsSyncService.instance.sinkronkanProfilUsaha();
      await SheetsSyncService.instance.sinkronkanAkunSaja();
      await SheetsSyncService.instance.tarikDataDariSheets(paksa: true);
    }

    if (!mounted) return;
    setState(() => _isSavingUsaha = false);

    if (err != null) {
      _tampilkanNotif(err, isError: true);
      return;
    }

    await _muatData();
    widget.onProfilTersimpan?.call();

    if (gagalUploadDrive) {
      _tampilkanNotif(
        'Profil tersimpan lokal, namun unggah logo ke Google Drive gagal. Pastikan izin Drive di Apps Script sudah disetujui & di-deploy versi baru.',
        isError: true,
      );
      return;
    }

    _tampilkanNotif(
        'Profil usaha "${_namaUsahaCtrl.text.trim()}" berhasil disimpan & disinkronkan.');
  }

  Future<void> _jalankanSinkronisasiSheets() async {
    final urlBersih = _webhookUrlCtrl.text.trim();
    if (urlBersih.isEmpty) {
      _tampilkanNotif(
          'Masukkan URL Web App Google Apps Script terlebih dahulu.',
          isError: true);
      return;
    }

    SheetsSyncService.instance.webhookUrl = urlBersih;
    await AppStorageService.instance.simpanWebhookUrl(urlBersih);

    setState(() => _isSyncingSheets = true);
    final err = await SheetsSyncService.instance.sinkronkanMasterData();
    if (!mounted) return;
    setState(() => _isSyncingSheets = false);

    if (err != null) {
      _tampilkanNotif(err, isError: true);
      return;
    }
    await _muatData();
    widget.onProfilTersimpan?.call();
    _tampilkanNotif(
        'Sinkronisasi data Profil, Akun, Stok & Katalog Jasa ke Google Sheets berhasil!');
  }

  Future<void> _bukaModalFormAkun({UserModel? akunEdit}) async {
    final isEdit = akunEdit != null;
    final namaCtrl = TextEditingController(text: akunEdit?.nama ?? '');
    final userCtrl = TextEditingController(text: akunEdit?.username ?? '');
    // Kosongkan field password saat edit karena password tersimpan sebagai hash SHA-256
    final passCtrl = TextEditingController(text: '');
    UserRole roleTerpilih = akunEdit?.role ?? UserRole.kasir;
    bool showPass = false;
    String? errorModal;

    await showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setStateDialog) {
            final isSmallDialog = MediaQuery.of(ctx).size.width < 520;

            final opsiKasir = InkWell(
              onTap: () => setStateDialog(() => roleTerpilih = UserRole.kasir),
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(vertical: 11, horizontal: 12),
                decoration: BoxDecoration(
                  color: roleTerpilih == UserRole.kasir
                      ? const Color(0xFFECFDF5)
                      : Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: roleTerpilih == UserRole.kasir
                        ? const Color(0xFF059669)
                        : const Color(0xFFCBD5E1),
                    width: roleTerpilih == UserRole.kasir ? 1.5 : 1,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.point_of_sale_rounded,
                      size: 16,
                      color: roleTerpilih == UserRole.kasir
                          ? const Color(0xFF059669)
                          : const Color(0xFF64748B),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Kasir POS',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.bold,
                          color: roleTerpilih == UserRole.kasir
                              ? const Color(0xFF065F46)
                              : const Color(0xFF475569),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );

            final opsiAdmin = InkWell(
              onTap: () => setStateDialog(() => roleTerpilih = UserRole.admin),
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(vertical: 11, horizontal: 12),
                decoration: BoxDecoration(
                  color: roleTerpilih == UserRole.admin
                      ? const Color(0xFFEEF2FF)
                      : Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: roleTerpilih == UserRole.admin
                        ? const Color(0xFF4F46E5)
                        : const Color(0xFFCBD5E1),
                    width: roleTerpilih == UserRole.admin ? 1.5 : 1,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.admin_panel_settings_outlined,
                      size: 16,
                      color: roleTerpilih == UserRole.admin
                          ? const Color(0xFF4F46E5)
                          : const Color(0xFF64748B),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Admin Pemilik',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.bold,
                          color: roleTerpilih == UserRole.admin
                              ? const Color(0xFF3730A3)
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
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18)),
              titlePadding: const EdgeInsets.fromLTRB(22, 18, 16, 10),
              title: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      isEdit
                          ? 'Edit Akun Pengguna'
                          : 'Tambah Akun Pengguna Baru',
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
                width: 440,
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
                      const Text('Nama Lengkap Pengguna',
                          style: TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 6),
                      TextField(
                        controller: namaCtrl,
                        decoration: InputDecoration(
                          hintText: 'Contoh: Rina Sari (Kasir Pagi)',
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10)),
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 12),
                        ),
                      ),
                      const SizedBox(height: 14),
                      const Text('Peran / Hak Akses',
                          style: TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 6),
                      if (isSmallDialog) ...[
                        opsiKasir,
                        const SizedBox(height: 8),
                        opsiAdmin,
                      ] else
                        Row(
                          children: [
                            Expanded(child: opsiKasir),
                            const SizedBox(width: 10),
                            Expanded(child: opsiAdmin),
                          ],
                        ),
                      const SizedBox(height: 14),
                      if (isSmallDialog) ...[
                        const Text('Username Login',
                            style: TextStyle(
                                fontSize: 12, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 6),
                        TextField(
                          controller: userCtrl,
                          decoration: InputDecoration(
                            hintText: 'kasir2',
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10)),
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 12),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                            isEdit
                                ? 'Password Baru (Opsional)'
                                : 'Password / PIN',
                            style: const TextStyle(
                                fontSize: 12, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 6),
                        TextField(
                          controller: passCtrl,
                          obscureText: !showPass,
                          decoration: InputDecoration(
                            hintText: isEdit
                                ? 'Kosongkan jika tetap'
                                : 'Minimal 3 karakter',
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10)),
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 12),
                            suffixIcon: IconButton(
                              icon: Icon(
                                showPass
                                    ? Icons.visibility_off_outlined
                                    : Icons.visibility_outlined,
                                size: 17,
                              ),
                              onPressed: () =>
                                  setStateDialog(() => showPass = !showPass),
                            ),
                          ),
                        ),
                      ] else
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('Username Login',
                                      style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600)),
                                  const SizedBox(height: 6),
                                  TextField(
                                    controller: userCtrl,
                                    decoration: InputDecoration(
                                      hintText: 'kasir2',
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
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                      isEdit
                                          ? 'Password Baru (Opsional)'
                                          : 'Password / PIN',
                                      style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600)),
                                  const SizedBox(height: 6),
                                  TextField(
                                    controller: passCtrl,
                                    obscureText: !showPass,
                                    decoration: InputDecoration(
                                      hintText: isEdit
                                          ? 'Kosongkan jika tetap'
                                          : 'Min. 3 karakter',
                                      border: OutlineInputBorder(
                                          borderRadius:
                                              BorderRadius.circular(10)),
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                              horizontal: 12, vertical: 12),
                                      suffixIcon: IconButton(
                                        icon: Icon(
                                          showPass
                                              ? Icons.visibility_off_outlined
                                              : Icons.visibility_outlined,
                                          size: 17,
                                        ),
                                        onPressed: () => setStateDialog(
                                            () => showPass = !showPass),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      if (isEdit) ...[
                        const SizedBox(height: 8),
                        const Text(
                          'Password tersimpan dalam bentuk terenkripsi (SHA-256). Isi kolom password hanya jika ingin menggantinya.',
                          style: TextStyle(
                              fontSize: 11, color: Color(0xFF64748B)),
                        ),
                      ],
                    ],
                  ),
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
                    String? err;
                    if (isEdit && akunEdit.id != null) {
                      err = await _controller.editAkun(
                        id: akunEdit.id!,
                        nama: namaCtrl.text,
                        username: userCtrl.text,
                        password: passCtrl.text,
                        role: roleTerpilih,
                        passwordHashLama: akunEdit.password,
                      );
                    } else {
                      err = await _controller.tambahAkunBaru(
                        nama: namaCtrl.text,
                        username: userCtrl.text,
                        password: passCtrl.text,
                        role: roleTerpilih,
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
                          ? 'Data akun "${namaCtrl.text.trim()}" berhasil diperbarui & disinkronkan.'
                          : 'Akun "${namaCtrl.text.trim()}" berhasil ditambahkan & disinkronkan.',
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF4F46E5),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                  child: Text(isEdit ? 'Simpan Perubahan' : 'Buat Akun'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _konfirmasiHapusAkun(UserModel target) async {
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Hapus Akun Pengguna?',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        content: Text(
          'Akun "${target.nama}" (@${target.username}) akan dihapus permanen dari semua perangkat yang tersinkronisasi.',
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
              final err = await _controller.hapusAkun(target, widget.currentUser);
              if (err != null) {
                _tampilkanNotif(err, isError: true);
                return;
              }
              await _muatData();
              _tampilkanNotif('Akun "${target.nama}" telah dihapus.',
                  isError: true);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text('Ya, Hapus Akun'),
          ),
        ],
      ),
    );
  }

  Widget _buildPreviewLogo(bool adaLogoValid) {
    final fallbackInisial = Center(
      child: Text(
        _namaUsahaCtrl.text.trim().isNotEmpty
            ? _namaUsahaCtrl.text.trim()[0].toUpperCase()
            : 'U',
        style: const TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.bold,
          color: Color(0xFF3C4E4C),
        ),
      ),
    );

    if (!adaLogoValid || _logoPath == null) {
      return fallbackInisial;
    }

    final isUrl =
        _logoPath!.startsWith('http://') || _logoPath!.startsWith('https://');

    if (isUrl) {
      return Image.network(
        _logoPath!,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => fallbackInisial,
      );
    }

    return Image.file(
      File(_logoPath!),
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => fallbackInisial,
    );
  }

  Widget _buildPanelIdentitasUsaha(bool adaLogoValid,
      {required bool isCompact}) {
    final formFields = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // UPLOAD LOGO TOKO
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Row(
            children: [
              Container(
                width: 62,
                height: 62,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFCBD5E1)),
                ),
                clipBehavior: Clip.antiAlias,
                child: _buildPreviewLogo(adaLogoValid),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Logo Usaha / Toko',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 3),
                    const Text(
                      'Format JPG/PNG untuk header kasir & nota',
                      style: TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        OutlinedButton.icon(
                          onPressed: _pilihLogoUsaha,
                          style: OutlinedButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: const Color(0xFF0F172A),
                            side: const BorderSide(color: Color(0xFFCBD5E1)),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 6),
                            minimumSize: Size.zero,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8)),
                          ),
                          icon: const Icon(Icons.upload_file_rounded, size: 15),
                          label: Text(
                            adaLogoValid ? 'Ganti Logo' : 'Upload Logo',
                            style: const TextStyle(
                                fontSize: 11.5, fontWeight: FontWeight.w600),
                          ),
                        ),
                        if (adaLogoValid)
                          TextButton(
                            onPressed: () => setState(() => _logoPath = null),
                            style: TextButton.styleFrom(
                              foregroundColor: const Color(0xFFDC2626),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 6),
                              minimumSize: Size.zero,
                            ),
                            child: const Text('Hapus',
                                style: TextStyle(fontSize: 11.5)),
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

        const Text('Nama Usaha / Toko UMKM',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        TextField(
          controller: _namaUsahaCtrl,
          onChanged: (_) {
            if (!adaLogoValid) setState(() {});
          },
          style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
          decoration: InputDecoration(
            hintText: 'Contoh: Bengkel Maju / Kopi Senja / Toko Berkah',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          ),
        ),
        const SizedBox(height: 14),

        const Text('Kategori / Lini Bisnis',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        DropdownButtonFormField<String>(
          initialValue: _jenisUsahaTerpilih,
          isExpanded: true,
          items: _opsiJenisUsaha
              .map((j) => DropdownMenuItem(
                    value: j,
                    child: Text(j,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13)),
                  ))
              .toList(),
          onChanged: (val) => setState(() => _jenisUsahaTerpilih = val!),
          decoration: InputDecoration(
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          ),
        ),
        const SizedBox(height: 14),

        const Text('Nomor Telepon / WhatsApp Toko',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        TextField(
          controller: _telpCtrl,
          keyboardType: TextInputType.phone,
          style: const TextStyle(fontSize: 13),
          decoration: InputDecoration(
            hintText: 'Contoh: 0812-3456-7890',
            prefixIcon: const Icon(Icons.phone_outlined,
                size: 18, color: Color(0xFF64748B)),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          ),
        ),
        const SizedBox(height: 14),

        const Text('Alamat Singkat (Header Nota)',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        TextField(
          controller: _alamatCtrl,
          maxLines: 2,
          style: const TextStyle(fontSize: 13),
          decoration: InputDecoration(
            hintText: 'Jl. Raya Utama No. 12, Kecamatan...',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          ),
        ),
        const SizedBox(height: 18),

        // INTEGRASI GOOGLE SHEETS BACKUP
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFF0FDF4),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFBBF7D0)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Row(
                children: [
                  Icon(Icons.cloud_sync_outlined,
                      size: 18, color: Color(0xFF059669)),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Sinkronisasi Backup Google Sheets',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF065F46),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              const Text(
                'Tempel URL Web App Apps Script (/exec) untuk pencadangan transaksi, stok & akun otomatis saat online.',
                style: TextStyle(fontSize: 11, color: Color(0xFF047857)),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _webhookUrlCtrl,
                style: const TextStyle(fontSize: 12, fontFamily: 'monospace'),
                decoration: InputDecoration(
                  filled: true,
                  fillColor: Colors.white,
                  hintText: 'https://script.google.com/macros/s/.../exec',
                  hintStyle:
                      const TextStyle(fontSize: 11.5, color: Color(0xFF94A3B8)),
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(9)),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                ),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed:
                    _isSyncingSheets ? null : _jalankanSinkronisasiSheets,
                style: OutlinedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: const Color(0xFF059669),
                  side: const BorderSide(color: Color(0xFF059669)),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(9)),
                ),
                icon: const Icon(Icons.sync_rounded, size: 17),
                label: Text(
                  _isSyncingSheets
                      ? 'Menyinkronkan Data...'
                      : 'Sinkronkan Semua Data Sekarang',
                  style: const TextStyle(
                      fontSize: 12, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ),
      ],
    );

    return Container(
      padding: EdgeInsets.all(isCompact ? 16 : 24),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: const Color(0xFFEEF2FF),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Icon(Icons.storefront_rounded,
                    size: 21, color: Color(0xFF4F46E5)),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Identitas & Profil Usaha',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0A0A0A)),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Logo & identitas tampil di layar kasir serta struk nota',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(height: 1, color: Color(0xFFF1F5F9)),
          const SizedBox(height: 16),
          if (isCompact)
            formFields
          else
            Expanded(
              child: SingleChildScrollView(child: formFields),
            ),
          const SizedBox(height: 16),
          SizedBox(
            height: 44,
            child: ElevatedButton.icon(
              onPressed: _isSavingUsaha ? null : _simpanIdentitasUsaha,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF3C4E4C),
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(11)),
              ),
              icon: const Icon(Icons.save_outlined, size: 18),
              label: Text(
                _isSavingUsaha ? 'Menyimpan...' : 'Simpan Profil Usaha',
                style:
                    const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPanelAkunPengguna({required bool isCompact}) {
    final listAkunWidget = ListView.separated(
      shrinkWrap: isCompact,
      physics: isCompact ? const NeverScrollableScrollPhysics() : null,
      itemCount: _daftarAkun.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final akun = _daftarAkun[index];
        final isAdmin = akun.role == UserRole.admin;
        final isSedangLogin = akun.id == widget.currentUser.id;

        return Container(
          padding: EdgeInsets.symmetric(
            horizontal: isCompact ? 12 : 16,
            vertical: isCompact ? 12 : 14,
          ),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isSedangLogin
                  ? const Color(0xFFC7D2FE)
                  : const Color(0xFFE2E8F0),
            ),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: isAdmin
                    ? const Color(0xFFEEF2FF)
                    : const Color(0xFFD1FAE5),
                child: Text(
                  akun.nama.isNotEmpty ? akun.nama[0].toUpperCase() : 'U',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: isAdmin
                        ? const Color(0xFF4F46E5)
                        : const Color(0xFF059669),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            akun.nama,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                        ),
                        if (isSedangLogin) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFF4F46E5),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Text(
                              'Aktif',
                              style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 10,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: isAdmin
                                ? const Color(0xFFE0E7FF)
                                : const Color(0xFFD1FAE5),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            isAdmin ? 'Admin Pemilik' : 'Kasir POS',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.bold,
                              color: isAdmin
                                  ? const Color(0xFF3730A3)
                                  : const Color(0xFF065F46),
                            ),
                          ),
                        ),
                        Text(
                          'User: ${akun.username}',
                          style: const TextStyle(
                              fontSize: 12, color: Color(0xFF475569)),
                        ),
                        const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.lock_outline_rounded,
                                size: 13, color: Color(0xFF059669)),
                            SizedBox(width: 3),
                            Text(
                              'Terenkripsi',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF059669),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Edit Akun',
                padding: EdgeInsets.zero,
                constraints:
                    const BoxConstraints(minWidth: 32, minHeight: 32),
                onPressed: () => _bukaModalFormAkun(akunEdit: akun),
                icon: const Icon(Icons.edit_outlined,
                    size: 18, color: Color(0xFF4F46E5)),
              ),
              if (!isSedangLogin)
                IconButton(
                  tooltip: 'Hapus Akun',
                  padding: EdgeInsets.zero,
                  constraints:
                      const BoxConstraints(minWidth: 32, minHeight: 32),
                  onPressed: () => _konfirmasiHapusAkun(akun),
                  icon: const Icon(Icons.delete_outline_rounded,
                      size: 18, color: Color(0xFFDC2626)),
                ),
            ],
          ),
        );
      },
    );

    return Container(
      padding: EdgeInsets.all(isCompact ? 16 : 24),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (isCompact) ...[
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: const Color(0xFFECFDF5),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: const Icon(Icons.manage_accounts_rounded,
                      size: 21, color: Color(0xFF059669)),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Akun & Hak Akses Pengguna',
                        style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF0A0A0A)),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Kelola akun login Admin Pemilik dan Kasir POS',
                        style:
                            TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 40,
              child: ElevatedButton.icon(
                onPressed: () => _bukaModalFormAkun(),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF4F46E5),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
                icon: const Icon(Icons.person_add_alt_1_rounded, size: 17),
                label: const Text(
                  'Tambah Akun',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ] else
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: const Color(0xFFECFDF5),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: const Icon(Icons.manage_accounts_rounded,
                      size: 21, color: Color(0xFF059669)),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Akun & Hak Akses Pengguna',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF0A0A0A)),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Kelola akun login Admin Pemilik dan Kasir POS',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style:
                            TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  height: 38,
                  child: ElevatedButton.icon(
                    onPressed: () => _bukaModalFormAkun(),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF4F46E5),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                    icon: const Icon(Icons.person_add_alt_1_rounded, size: 17),
                    label: const Text(
                      'Tambah Akun',
                      style:
                          TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              ],
            ),
          const SizedBox(height: 16),
          const Divider(height: 1, color: Color(0xFFF1F5F9)),
          const SizedBox(height: 12),
          if (isCompact)
            listAkunWidget
          else
            Expanded(child: listAkunWidget),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final adaLogoValid = _adaLogoValid;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompact = constraints.maxWidth < 880;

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
                        size: 19,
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
                          size: 17,
                          color: _notifIsError
                              ? const Color(0xFFDC2626)
                              : const Color(0xFF059669),
                        ),
                      ),
                    ],
                  ),
                ),
        );

        // ============================================================
        // MODE HP / LAYAR SEMPIT (< 880 px): Vertikal 1 Kolom
        // ============================================================
        if (isCompact) {
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Usaha & Akun',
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
                notifBanner,
                if (_isLoading)
                  const Padding(
                    padding: EdgeInsets.all(32),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else ...[
                  _buildPanelIdentitasUsaha(adaLogoValid, isCompact: true),
                  const SizedBox(height: 16),
                  _buildPanelAkunPengguna(isCompact: true),
                ],
              ],
            ),
          );
        }

        // ============================================================
        // MODE TABLET & DESKTOP (>= 880 px): 2 Panel Berdampingan
        // ============================================================
        final targetHeight =
            constraints.maxHeight > 660 ? constraints.maxHeight : 660.0;

        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(32, 26, 32, 28),
          child: SizedBox(
            height: targetHeight - 54,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 1. HEADER ATAS
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Usaha & Akun',
                      style: TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0A0A0A),
                      ),
                    ),
                    Row(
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

                const SizedBox(height: 16),
                notifBanner,

                // 2. DUA PANEL BERDAMPINGAN
                Expanded(
                  child: _isLoading
                      ? const Center(child: CircularProgressIndicator())
                      : Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              flex: 5,
                              child: _buildPanelIdentitasUsaha(adaLogoValid,
                                  isCompact: false),
                            ),
                            const SizedBox(width: 20),
                            Expanded(
                              flex: 6,
                              child: _buildPanelAkunPengguna(isCompact: false),
                            ),
                          ],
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