import 'dart:async';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import '../../controllers/usaha_akun_controller.dart';
import '../../models/role_model.dart';
import '../../models/user_model.dart';
import '../../services/app_storage_service.dart';
import '../../services/database_service.dart';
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
  List<RoleModel> _daftarRole = [];
  int _tabKananIndex = 0; // 0 = Daftar Akun, 1 = Role & Hak Akses
  bool _isLoading = true;
  bool _isSavingUsaha = false;
  bool _isSyncingSheets = false;
  bool _isPullingSheets = false;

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

  /// Mengecek apakah database lokal sudah punya data usaha (bukan HP baru yang kosong)
  Future<bool> _apakahDataLokalKosong() async {
    final stok = await DatabaseService.instance.getAllStok();
    final jasa = await DatabaseService.instance.getAllJasa();
    final transaksi = await DatabaseService.instance.getAllLaporan();
    return stok.isEmpty && jasa.isEmpty && transaksi.isEmpty;
  }

  Future<void> _muatData() async {
    setState(() => _isLoading = true);
    final profil = await _controller.ambilProfilUsaha();
    final akunList = await _controller.ambilSemuaAkun();
    final roleList = await _controller.ambilSemuaRole();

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
      _daftarRole = roleList;
      _isLoading = false;
    });
  }

  String _formatLabelRole(String rawRole) {
    final lower = rawRole.trim().toLowerCase();
    if (lower == 'admin' || lower == 'owner') return 'Admin Pemilik';
    if (lower == 'kasir') return 'Kasir POS';
    return rawRole;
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

    // PENGAMAN: Jangan kirim profil/role/akun ke Sheets jika data lokal masih kosong
    final lokalKosong = await _apakahDataLokalKosong();
    if (err == null && urlBersih.isNotEmpty) {
      if (!lokalKosong) {
        await SheetsSyncService.instance.sinkronkanProfilUsaha();
        await SheetsSyncService.instance.sinkronkanRoleSaja();
        await SheetsSyncService.instance.sinkronkanAkunSaja();
      }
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

    if (lokalKosong && urlBersih.isNotEmpty) {
      _tampilkanNotif(
        'Profil disimpan lokal. Pengiriman otomatis ke Google Sheets ditahan karena data lokal masih kosong—silakan klik "Tarik Data" terlebih dahulu.',
      );
      return;
    }

    _tampilkanNotif(
        'Profil usaha "${_namaUsahaCtrl.text.trim()}" berhasil disimpan & disinkronkan.');
  }

  /// TARIK DATA DARI GOOGLE SHEETS (AMAN UNTUK HP BARU)
  Future<void> _jalankanTarikDataSheets() async {
    final urlBersih = _webhookUrlCtrl.text.trim();
    if (urlBersih.isEmpty) {
      _tampilkanNotif(
          'Masukkan URL Web App Google Apps Script terlebih dahulu.',
          isError: true);
      return;
    }

    SheetsSyncService.instance.webhookUrl = urlBersih;
    await AppStorageService.instance.simpanWebhookUrl(urlBersih);

    setState(() => _isPullingSheets = true);
    final err =
        await SheetsSyncService.instance.tarikDataDariSheets(paksa: true);
    if (!mounted) return;
    setState(() => _isPullingSheets = false);

    if (err != null) {
      _tampilkanNotif(err, isError: true);
      return;
    }
    await _muatData();
    widget.onProfilTersimpan?.call();
    _tampilkanNotif(
        'Berhasil menarik data terbaru dari Google Sheets ke perangkat ini!');
  }

  /// KIRIM BACKUP KE GOOGLE SHEETS (DENGAN PENGECEKAN DATA KOSONG + DIALOG KONFIRMASI)
  Future<void> _konfirmasiKirimBackupSheets() async {
    final urlBersih = _webhookUrlCtrl.text.trim();
    if (urlBersih.isEmpty) {
      _tampilkanNotif(
          'Masukkan URL Web App Google Apps Script terlebih dahulu.',
          isError: true);
      return;
    }

    // PENGAMAN: Blokir kirim backup jika data lokal masih benar-benar kosong
    final lokalKosong = await _apakahDataLokalKosong();
    if (lokalKosong) {
      _tampilkanNotif(
        'Kirim Backup dibatalkan: data lokal masih kosong. Gunakan "Tarik Data" terlebih dahulu agar data di Google Sheets tetap aman.',
        isError: true,
      );
      return;
    }

    if (!mounted) return;
    final lanjut = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.cloud_upload_outlined, color: Color(0xFFD97706)),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Kirim Backup ke Google Sheets?',
                style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: const Text(
          'Data di Google Sheets akan diperbarui mengikuti data yang ada di perangkat ini.\n\n'
          'Pastikan ini adalah perangkat utama yang datanya sudah lengkap.',
          style: TextStyle(fontSize: 12.5, color: Color(0xFF475569)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child:
                const Text('Batal', style: TextStyle(color: Color(0xFF475569))),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF059669),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text('Ya, Kirim Backup'),
          ),
        ],
      ),
    );

    if (lanjut != true) return;
    await _jalankanSinkronisasiSheets();
  }

  Future<void> _jalankanSinkronisasiSheets() async {
    final urlBersih = _webhookUrlCtrl.text.trim();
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
        'Backup data Profil, Role, Akun, Stok & Katalog Jasa ke Google Sheets berhasil!');
  }

  // ==================== MODAL TAMBAH / EDIT ROLE ====================
  Future<void> _bukaModalFormRole({RoleModel? roleEdit}) async {
    final isEdit = roleEdit != null;
    final isOwnerRole = isEdit &&
        (roleEdit.namaRole.trim().toLowerCase() == 'admin' ||
            roleEdit.namaRole.trim().toLowerCase() == 'owner');

    final namaRoleCtrl = TextEditingController(text: roleEdit?.namaRole ?? '');
    final deskripsiCtrl =
        TextEditingController(text: roleEdit?.deskripsi ?? '');
    final Set<String> izinTerpilih = isEdit
        ? (isOwnerRole
            ? AppPermissions.semuaIzin.toSet()
            : roleEdit.hakAkses.toSet())
        : <String>{AppPermissions.aksesKasir, AppPermissions.lihatRiwayatKasir};

    String? errorModal;

    await showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setStateDialog) {
            return AlertDialog(
              backgroundColor: Colors.white,
              insetPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18)),
              titlePadding: const EdgeInsets.fromLTRB(18, 16, 12, 8),
              contentPadding: const EdgeInsets.fromLTRB(18, 8, 18, 8),
              actionsPadding: const EdgeInsets.fromLTRB(18, 8, 18, 16),
              title: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      isEdit
                          ? 'Atur Role & Hak Akses (${_formatLabelRole(roleEdit.namaRole)})'
                          : 'Buat Role & Hak Akses Baru',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0A0A0A),
                      ),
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
                width: 540,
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
                      const Text('Nama Role',
                          style: TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 6),
                      TextField(
                        controller: namaRoleCtrl,
                        enabled: !(isEdit && roleEdit.isSystemRole),
                        decoration: InputDecoration(
                          hintText:
                              'Contoh: Admin Gudang, Supervisor, Kepala Mekanik',
                          filled: isEdit && roleEdit.isSystemRole,
                          fillColor: const Color(0xFFF1F5F9),
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10)),
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 11),
                        ),
                      ),
                      if (isEdit && roleEdit.isSystemRole) ...[
                        const SizedBox(height: 4),
                        const Text(
                          'Nama role bawaan sistem tidak diubah agar tetap kompatibel dengan akun yang sudah ada.',
                          style:
                              TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                        ),
                      ],
                      const SizedBox(height: 12),
                      const Text('Keterangan Singkat (Opsional)',
                          style: TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 6),
                      TextField(
                        controller: deskripsiCtrl,
                        decoration: InputDecoration(
                          hintText:
                              'Contoh: Mengelola stok barang masuk & opname tanpa akses laporan laba',
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10)),
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 11),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          const Text(
                            'Checklist Hak Akses Fitur',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          if (!isOwnerRole)
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                TextButton(
                                  onPressed: () => setStateDialog(() {
                                    izinTerpilih
                                        .addAll(AppPermissions.semuaIzin);
                                  }),
                                  style: TextButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 4),
                                    minimumSize: Size.zero,
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                  ),
                                  child: const Text('Pilih Semua',
                                      style: TextStyle(fontSize: 11.5)),
                                ),
                                const Text('|',
                                    style: TextStyle(color: Color(0xFFCBD5E1))),
                                TextButton(
                                  onPressed: () => setStateDialog(() {
                                    izinTerpilih.clear();
                                  }),
                                  style: TextButton.styleFrom(
                                    foregroundColor: const Color(0xFFDC2626),
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 4),
                                    minimumSize: Size.zero,
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                  ),
                                  child: const Text('Kosongkan',
                                      style: TextStyle(fontSize: 11.5)),
                                ),
                              ],
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ...AppPermissions.daftarGrupIzin.map((grup) {
                        return Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                grup.judulGrup,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF1E293B),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                grup.deskripsiGrup,
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: Color(0xFF64748B),
                                ),
                              ),
                              const Divider(height: 14, color: Color(0xFFE2E8F0)),
                              ...grup.items.map((item) {
                                final aktif = isOwnerRole ||
                                    izinTerpilih.contains(item.kode);
                                return InkWell(
                                  onTap: isOwnerRole
                                      ? null
                                      : () {
                                          setStateDialog(() {
                                            if (aktif) {
                                              izinTerpilih.remove(item.kode);
                                            } else {
                                              izinTerpilih.add(item.kode);
                                              // Jika mencentang kelolaStok, otomatis aktifkan lihatStok
                                              if (item.kode ==
                                                  AppPermissions.kelolaStok) {
                                                izinTerpilih.add(
                                                    AppPermissions.lihatStok);
                                              }
                                            }
                                          });
                                        },
                                  borderRadius: BorderRadius.circular(8),
                                  child: Padding(
                                    padding:
                                        const EdgeInsets.symmetric(vertical: 4),
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        SizedBox(
                                          width: 24,
                                          height: 24,
                                          child: Checkbox(
                                            value: aktif,
                                            activeColor:
                                                const Color(0xFF4F46E5),
                                            onChanged: isOwnerRole
                                                ? null
                                                : (val) {
                                                    setStateDialog(() {
                                                      if (val == true) {
                                                        izinTerpilih
                                                            .add(item.kode);
                                                        if (item.kode ==
                                                            AppPermissions
                                                                .kelolaStok) {
                                                          izinTerpilih.add(
                                                              AppPermissions
                                                                  .lihatStok);
                                                        }
                                                      } else {
                                                        izinTerpilih
                                                            .remove(item.kode);
                                                      }
                                                    });
                                                  },
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                item.nama,
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600,
                                                  color: Color(0xFF0F172A),
                                                ),
                                              ),
                                              Text(
                                                item.keterangan,
                                                style: const TextStyle(
                                                  fontSize: 11,
                                                  color: Color(0xFF64748B),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              }),
                            ],
                          ),
                        );
                      }),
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
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10)),
                          ),
                          child: const Text('Batal',
                              style: TextStyle(color: Color(0xFF475569))),
                        ),
                      ),
                    ),
                    if (!isOwnerRole) ...[
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: SizedBox(
                          height: 42,
                          child: ElevatedButton(
                            onPressed: () async {
                              String? err;
                              if (isEdit) {
                                err = await _controller.editRole(
                                  roleLama: roleEdit,
                                  namaRoleBaru: namaRoleCtrl.text,
                                  deskripsiBaru: deskripsiCtrl.text,
                                  hakAksesBaru: izinTerpilih.toList(),
                                );
                              } else {
                                err = await _controller.tambahRoleBaru(
                                  namaRole: namaRoleCtrl.text,
                                  deskripsi: deskripsiCtrl.text,
                                  hakAkses: izinTerpilih.toList(),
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
                                    ? 'Hak akses role "${_formatLabelRole(roleEdit.namaRole)}" berhasil diperbarui & disinkronkan.'
                                    : 'Role baru "${namaRoleCtrl.text.trim()}" berhasil dibuat & disinkronkan.',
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
                              isEdit ? 'Simpan Hak Akses' : 'Simpan Role',
                              style:
                                  const TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _konfirmasiHapusRole(RoleModel target) async {
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Hapus Role?',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        content: Text(
          'Role "${target.namaRole}" akan dihapus permanen dari pengaturan hak akses.',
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
              final err = await _controller.hapusRole(target);
              if (err != null) {
                _tampilkanNotif(err, isError: true);
                return;
              }
              await _muatData();
              _tampilkanNotif('Role "${target.namaRole}" telah dihapus.',
                  isError: true);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text('Ya, Hapus Role'),
          ),
        ],
      ),
    );
  }

  // ==================== MODAL TAMBAH / EDIT AKUN ====================
  Future<void> _bukaModalFormAkun({UserModel? akunEdit}) async {
    if (_daftarRole.isEmpty) {
      _daftarRole = await _controller.ambilSemuaRole();
    }

    final isEdit = akunEdit != null;
    final namaCtrl = TextEditingController(text: akunEdit?.nama ?? '');
    final userCtrl = TextEditingController(text: akunEdit?.username ?? '');
    final passCtrl = TextEditingController(text: '');

    String roleTerpilih = akunEdit?.roleRaw ??
        (_daftarRole.any((r) => r.namaRole.toLowerCase() == 'kasir')
            ? 'kasir'
            : (_daftarRole.isNotEmpty ? _daftarRole.first.namaRole : 'kasir'));

    // Pastikan role terpilih selalu ada di daftar opsi dropdown
    final opsiRoles = List<RoleModel>.from(_daftarRole);
    if (!opsiRoles.any(
        (r) => r.namaRole.toLowerCase() == roleTerpilih.toLowerCase())) {
      opsiRoles.add(RoleModel(
        namaRole: roleTerpilih,
        deskripsi: 'Role pengguna',
        hakAkses: const [],
      ));
    }

    bool showPass = false;
    String? errorModal;

    if (!mounted) return;

    await showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setStateDialog) {
            final isSmallDialog = MediaQuery.of(ctx).size.width < 520;
            final roleObjekTerpilih = opsiRoles.firstWhere(
              (r) => r.namaRole.toLowerCase() == roleTerpilih.toLowerCase(),
              orElse: () => opsiRoles.first,
            );

            return AlertDialog(
              backgroundColor: Colors.white,
              insetPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18)),
              titlePadding: const EdgeInsets.fromLTRB(18, 16, 12, 8),
              contentPadding: const EdgeInsets.fromLTRB(18, 8, 18, 8),
              actionsPadding: const EdgeInsets.fromLTRB(18, 8, 18, 16),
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
                      const Text('Peran / Role Pengguna',
                          style: TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 6),
                      DropdownButtonFormField<String>(
                        initialValue: roleObjekTerpilih.namaRole,
                        isExpanded: true,
                        items: opsiRoles.map((r) {
                          return DropdownMenuItem<String>(
                            value: r.namaRole,
                            child: Text(
                              '${_formatLabelRole(r.namaRole)} (${r.hakAkses.length} izin)',
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 13, fontWeight: FontWeight.w600),
                            ),
                          );
                        }).toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setStateDialog(() => roleTerpilih = val);
                          }
                        },
                        decoration: InputDecoration(
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10)),
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 10),
                        ),
                      ),
                      if (roleObjekTerpilih.deskripsi.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 7),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: Text(
                            roleObjekTerpilih.deskripsi,
                            style: const TextStyle(
                                fontSize: 11, color: Color(0xFF475569)),
                          ),
                        ),
                      ],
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
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 42,
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(ctx),
                          style: OutlinedButton.styleFrom(
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10)),
                          ),
                          child: const Text('Batal',
                              style: TextStyle(color: Color(0xFF475569))),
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
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10)),
                          ),
                          child: Text(
                            isEdit ? 'Simpan Perubahan' : 'Buat Akun',
                            style: const TextStyle(fontWeight: FontWeight.bold),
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
    final sedangSibukSheets = _isSyncingSheets || _isPullingSheets;

    final formFields = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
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

        // INTEGRASI GOOGLE SHEETS BACKUP (DIPISAH: TARIK VS KIRIM)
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
                'Pada HP baru, gunakan "Tarik Data dari Cloud" terlebih dahulu agar data di Google Sheets tidak tertimpa.',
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
              if (isCompact) ...[
                ElevatedButton.icon(
                  onPressed:
                      sedangSibukSheets ? null : _jalankanTarikDataSheets,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF059669),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(9)),
                  ),
                  icon: const Icon(Icons.cloud_download_outlined, size: 17),
                  label: Text(
                    _isPullingSheets
                        ? 'Menarik Data...'
                        : 'Tarik Data dari Cloud',
                    style: const TextStyle(
                        fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed:
                      sedangSibukSheets ? null : _konfirmasiKirimBackupSheets,
                  style: OutlinedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: const Color(0xFF059669),
                    side: const BorderSide(color: Color(0xFF059669)),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(9)),
                  ),
                  icon: const Icon(Icons.cloud_upload_outlined, size: 17),
                  label: Text(
                    _isSyncingSheets
                        ? 'Mengirim Backup...'
                        : 'Kirim Backup ke Cloud',
                    style: const TextStyle(
                        fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                ),
              ] else
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: sedangSibukSheets
                            ? null
                            : _jalankanTarikDataSheets,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF059669),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(9)),
                        ),
                        icon:
                            const Icon(Icons.cloud_download_outlined, size: 16),
                        label: Text(
                          _isPullingSheets ? 'Menarik...' : 'Tarik Data',
                          style: const TextStyle(
                              fontSize: 11.5, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: sedangSibukSheets
                            ? null
                            : _konfirmasiKirimBackupSheets,
                        style: OutlinedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: const Color(0xFF059669),
                          side: const BorderSide(color: Color(0xFF059669)),
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(9)),
                        ),
                        icon: const Icon(Icons.cloud_upload_outlined, size: 16),
                        label: Text(
                          _isSyncingSheets ? 'Mengirim...' : 'Kirim Backup',
                          style: const TextStyle(
                              fontSize: 11.5, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ],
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

  Widget _buildDaftarAkunWidget({required bool isCompact}) {
    return ListView.separated(
      shrinkWrap: isCompact,
      physics: isCompact ? const NeverScrollableScrollPhysics() : null,
      itemCount: _daftarAkun.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final akun = _daftarAkun[index];
        final isAdmin = akun.isOwner;
        final isSedangLogin = akun.id == widget.currentUser.id;
        final labelRole = _formatLabelRole(akun.roleRaw);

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
                            labelRole,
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
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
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
  }

  Widget _buildDaftarRoleWidget({required bool isCompact}) {
    return ListView.separated(
      shrinkWrap: isCompact,
      physics: isCompact ? const NeverScrollableScrollPhysics() : null,
      itemCount: _daftarRole.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final role = _daftarRole[index];
        final isOwnerRole = role.namaRole.trim().toLowerCase() == 'admin' ||
            role.namaRole.trim().toLowerCase() == 'owner';
        final labelRole = _formatLabelRole(role.namaRole);
        final jumlahIzin = isOwnerRole
            ? AppPermissions.semuaIzin.length
            : role.hakAkses.length;

        return Container(
          padding: EdgeInsets.symmetric(
            horizontal: isCompact ? 12 : 16,
            vertical: isCompact ? 12 : 14,
          ),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: isOwnerRole
                    ? const Color(0xFFEEF2FF)
                    : const Color(0xFFFEF3C7),
                child: Icon(
                  isOwnerRole
                      ? Icons.verified_user_outlined
                      : Icons.admin_panel_settings_outlined,
                  size: 19,
                  color: isOwnerRole
                      ? const Color(0xFF4F46E5)
                      : const Color(0xFFD97706),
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
                            labelRole,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                        ),
                        if (role.isSystemRole) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFFE2E8F0),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Text(
                              'Bawaan',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF475569),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (role.deskripsi.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        role.deskripsi,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 11.5, color: Color(0xFF64748B)),
                      ),
                    ],
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE0E7FF),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        isOwnerRole
                            ? 'Akses Penuh ($jumlahIzin fitur)'
                            : '$jumlahIzin Hak Akses Aktif',
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF3730A3),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip:
                    isOwnerRole ? 'Lihat Hak Akses' : 'Edit Role & Hak Akses',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                onPressed: () => _bukaModalFormRole(roleEdit: role),
                icon: Icon(
                  isOwnerRole ? Icons.visibility_outlined : Icons.edit_outlined,
                  size: 18,
                  color: const Color(0xFF4F46E5),
                ),
              ),
              if (!role.isSystemRole)
                IconButton(
                  tooltip: 'Hapus Role',
                  padding: EdgeInsets.zero,
                  constraints:
                      const BoxConstraints(minWidth: 32, minHeight: 32),
                  onPressed: () => _konfirmasiHapusRole(role),
                  icon: const Icon(Icons.delete_outline_rounded,
                      size: 18, color: Color(0xFFDC2626)),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildPanelAkunPengguna({required bool isCompact}) {
    final isiTabAktif = _tabKananIndex == 0
        ? _buildDaftarAkunWidget(isCompact: isCompact)
        : _buildDaftarRoleWidget(isCompact: isCompact);

    final tombolTambahUtama = ElevatedButton.icon(
      onPressed: () {
        if (_tabKananIndex == 0) {
          _bukaModalFormAkun();
        } else {
          _bukaModalFormRole();
        }
      },
      style: ElevatedButton.styleFrom(
        backgroundColor: const Color(0xFF4F46E5),
        foregroundColor: Colors.white,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      icon: Icon(
        _tabKananIndex == 0
            ? Icons.person_add_alt_1_rounded
            : Icons.add_moderator_outlined,
        size: 17,
      ),
      label: Text(
        _tabKananIndex == 0 ? 'Tambah Akun' : 'Tambah Role',
        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
      ),
    );

    final tabSwitcher = Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(11),
      ),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              onTap: () => setState(() => _tabKananIndex = 0),
              borderRadius: BorderRadius.circular(8),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: _tabKananIndex == 0
                      ? Colors.white
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(8),
                  boxShadow: _tabKananIndex == 0
                      ? [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.05),
                            blurRadius: 4,
                            offset: const Offset(0, 1),
                          )
                        ]
                      : null,
                ),
                child: Text(
                  'Daftar Akun (${_daftarAkun.length})',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: _tabKananIndex == 0
                        ? const Color(0xFF0F172A)
                        : const Color(0xFF64748B),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: InkWell(
              onTap: () => setState(() => _tabKananIndex = 1),
              borderRadius: BorderRadius.circular(8),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: _tabKananIndex == 1
                      ? Colors.white
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(8),
                  boxShadow: _tabKananIndex == 1
                      ? [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.05),
                            blurRadius: 4,
                            offset: const Offset(0, 1),
                          )
                        ]
                      : null,
                ),
                child: Text(
                  'Role & Hak Akses (${_daftarRole.length})',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: _tabKananIndex == 1
                        ? const Color(0xFF4F46E5)
                        : const Color(0xFF64748B),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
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
                        'Atur akun login karyawan & checklist izin per role',
                        style:
                            TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(height: 40, child: tombolTambahUtama),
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
                        'Atur akun login karyawan & checklist izin per role',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style:
                            TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(height: 38, child: tombolTambahUtama),
              ],
            ),
          const SizedBox(height: 14),
          tabSwitcher,
          const SizedBox(height: 14),
          const Divider(height: 1, color: Color(0xFFF1F5F9)),
          const SizedBox(height: 12),
          if (isCompact)
            isiTabAktif
          else
            Expanded(child: isiTabAktif),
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