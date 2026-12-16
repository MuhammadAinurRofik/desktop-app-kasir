import 'dart:io';
import 'package:material_ui/material_ui.dart';
import '../../../models/role_model.dart';
import '../../../models/toko_model.dart';
import '../../../models/user_model.dart';
import '../../../services/database_service.dart';
import '../../auth/login.dart';
import '../../kasir/pos.dart';

class AdminSidebar extends StatefulWidget {
  final int selectedIndex;
  final ValueChanged<int> onMenuSelected;
  final UserModel user;
  final int refreshTrigger;

  const AdminSidebar({
    super.key,
    required this.selectedIndex,
    required this.onMenuSelected,
    required this.user,
    this.refreshTrigger = 0,
  });

  @override
  State<AdminSidebar> createState() => _AdminSidebarState();
}

class _AdminSidebarState extends State<AdminSidebar> {
  // Palet warna TokuPOS (Deep Navy, Vibrant Orange & Soft Ice Blue)
  static const Color _navyPrimary = Color(0xFF0B4B6C);
  static const Color _navyDark = Color(0xFF073248);
  static const Color _navySurface = Color(0xFF0F577C);
  static const Color _navyBorder = Color(0xFF16638A);
  static const Color _orangeAccent = Color(0xFFF26E11);
  static const Color _iceTint = Color(0xFFBAE6FD);

  TokoModel? _profilToko;

  @override
  void initState() {
    super.initState();
    _muatProfilToko();
  }

  @override
  void didUpdateWidget(covariant AdminSidebar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshTrigger != widget.refreshTrigger) {
      _muatProfilToko();
    }
  }

  Future<void> _muatProfilToko() async {
    final data = await DatabaseService.instance.getPengaturanToko();
    if (!mounted) return;
    setState(() {
      _profilToko = data;
    });
  }

  String get _labelRoleUser {
    final raw = widget.user.roleRaw.trim();
    final lower = raw.toLowerCase();
    if (lower == 'admin' || lower == 'owner') return 'Admin Pemilik';
    if (lower == 'kasir') return 'Kasir POS';
    return raw.isEmpty ? 'Staf' : raw;
  }

  Widget _buildLogoToko(String? logoPath, String namaUsaha) {
    final fallbackInisial = Center(
      child: Text(
        namaUsaha.isNotEmpty ? namaUsaha[0].toUpperCase() : 'T',
        style: const TextStyle(
          fontSize: 19,
          fontWeight: FontWeight.bold,
          color: Colors.white,
        ),
      ),
    );

    if (logoPath == null || logoPath.isEmpty) {
      return Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: _orangeAccent,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: _orangeAccent.withValues(alpha: 0.3),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: fallbackInisial,
      );
    }

    final isUrl =
        logoPath.startsWith('http://') || logoPath.startsWith('https://');
    final isFileLokal = !isUrl && File(logoPath).existsSync();

    if (!isUrl && !isFileLokal) {
      return Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: _orangeAccent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: fallbackInisial,
      );
    }

    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      clipBehavior: Clip.antiAlias,
      child: isUrl
          ? Image.network(
              logoPath,
              fit: BoxFit.cover,
              gaplessPlayback: true,
              errorBuilder: (_, _, _) => Container(
                color: _orangeAccent,
                child: fallbackInisial,
              ),
            )
          : Image.file(
              File(logoPath),
              fit: BoxFit.cover,
              gaplessPlayback: true,
              errorBuilder: (_, _, _) => Container(
                color: _orangeAccent,
                child: fallbackInisial,
              ),
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final namaUsaha = _profilToko?.namaUsaha ?? 'Usaha Maju Bersama';
    final jenisUsaha = _profilToko?.jenisUsaha ?? 'Panel Admin TokuPOS';
    final logoPath = _profilToko?.logoPath;

    final user = widget.user;
    final bolehBeranda = user.punyaAkses(AppPermissions.lihatDashboard);
    final bolehStok = user.punyaAkses(AppPermissions.lihatStok) ||
        user.punyaAkses(AppPermissions.kelolaStok);
    final bolehPembelian = user.punyaAkses(AppPermissions.kelolaPembelian) ||
        user.punyaAkses(AppPermissions.kelolaStok);
    final bolehJasa = user.punyaAkses(AppPermissions.lihatStok) ||
        user.punyaAkses(AppPermissions.kelolaStok);
    final bolehLaporan = user.punyaAkses(AppPermissions.lihatLaporan);
    final bolehPengeluaran = user.punyaAkses(AppPermissions.kelolaPengeluaran);
    final bolehDiskon = user.punyaAkses(AppPermissions.kelolaDiskon);
    final bolehPengaturan = user.punyaAkses(AppPermissions.kelolaPengguna) ||
        user.punyaAkses(AppPermissions.pengaturanToko);
    final bolehKasir = user.punyaAkses(AppPermissions.aksesKasir);

    final adaMenuUtama = bolehBeranda ||
        bolehStok ||
        bolehPembelian ||
        bolehJasa ||
        bolehLaporan ||
        bolehPengeluaran ||
        bolehDiskon ||
        bolehKasir;

    return Container(
      width: 245,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_navyPrimary, _navyDark],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. HEADER LOGO & NAMA TOKO
          Container(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
            decoration: const BoxDecoration(
              border: Border(
                bottom: BorderSide(color: _navyBorder, width: 1),
              ),
            ),
            child: Row(
              children: [
                _buildLogoToko(logoPath, namaUsaha),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        namaUsaha,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        jenisUsaha,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          color: _iceTint,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // 2. DAFTAR MENU NAVIGASI SESUAI HAK AKSES ROLE
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              children: [
                if (adaMenuUtama) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                    child: Text(
                      'MENU UTAMA',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.8,
                        color: _iceTint.withValues(alpha: 0.65),
                      ),
                    ),
                  ),
                  if (bolehBeranda)
                    _buildMenuItem(
                      index: 0,
                      icon: Icons.home_rounded,
                      label: 'Beranda',
                    ),
                  if (bolehStok)
                    _buildMenuItem(
                      index: 1,
                      icon: Icons.inventory_2_rounded,
                      label: 'Stok Barang',
                    ),
                  if (bolehPembelian)
                    _buildMenuItem(
                      index: 7,
                      icon: Icons.add_shopping_cart_rounded,
                      label: 'Pembelian & Supplier',
                    ),
                  if (bolehJasa)
                    _buildMenuItem(
                      index: 2,
                      icon: Icons.handyman_rounded,
                      label: 'Katalog Jasa',
                    ),
                  if (bolehLaporan)
                    _buildMenuItem(
                      index: 3,
                      icon: Icons.receipt_long_rounded,
                      label: 'Laporan',
                    ),
                  if (bolehPengeluaran)
                    _buildMenuItem(
                      index: 6,
                      icon: Icons.account_balance_wallet_rounded,
                      label: 'Pengeluaran & Stok Keluar',
                    ),
                  if (bolehDiskon)
                    _buildMenuItem(
                      index: 4,
                      icon: Icons.local_offer_rounded,
                      label: 'Diskon & Voucher',
                    ),
                  if (bolehKasir)
                    Padding(
                      padding: const EdgeInsets.only(top: 4, bottom: 6),
                      child: InkWell(
                        onTap: () {
                          Navigator.pushReplacement(
                            context,
                            MaterialPageRoute(
                              builder: (_) => KasirPosView(user: widget.user),
                            ),
                          );
                        },
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 12),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: _iceTint.withValues(alpha: 0.35),
                            ),
                          ),
                          child: const Row(
                            children: [
                              Icon(
                                Icons.point_of_sale_rounded,
                                size: 19,
                                color: Color(0xFF7DD3FC),
                              ),
                              SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  'Layar Kasir (POS)',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                              Icon(
                                Icons.open_in_new_rounded,
                                size: 14,
                                color: Color(0xFF7DD3FC),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
                if (bolehPengaturan) ...[
                  const SizedBox(height: 14),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                    child: Text(
                      'PENGATURAN',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.8,
                        color: _iceTint.withValues(alpha: 0.65),
                      ),
                    ),
                  ),
                  _buildMenuItem(
                    index: 5,
                    icon: Icons.store_mall_directory_rounded,
                    label: 'Usaha & Akun',
                  ),
                ],
              ],
            ),
          ),

          // 3. PROFIL PENGGUNA AKTIF & TOMBOL KELUAR
          Container(
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(
              border: Border(
                top: BorderSide(color: _navyBorder, width: 1),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: _navySurface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.08),
                    ),
                  ),
                  child: Row(
                    children: [
                      const CircleAvatar(
                        radius: 16,
                        backgroundColor: _orangeAccent,
                        child: Icon(
                          Icons.admin_panel_settings_rounded,
                          size: 18,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.user.nama,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _labelRoleUser,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 10.5,
                                color: Color(0xFF7DD3FC),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () {
                    Navigator.pushReplacement(
                      context,
                      MaterialPageRoute(builder: (_) => const LoginView()),
                    );
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFFFECACA),
                    side: BorderSide(
                      color: const Color(0xFFFCA5A5).withValues(alpha: 0.45),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  icon: const Icon(Icons.logout_rounded, size: 17),
                  label: const Text(
                    'Keluar Akun',
                    style:
                        TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMenuItem({
    required int index,
    required IconData icon,
    required String label,
  }) {
    final bool isActive = widget.selectedIndex == index;

    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: InkWell(
        onTap: () => widget.onMenuSelected(index),
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: isActive ? _orangeAccent : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            boxShadow: isActive
                ? [
                    BoxShadow(
                      color: _orangeAccent.withValues(alpha: 0.3),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : null,
          ),
          child: Row(
            children: [
              Icon(
                icon,
                size: 19,
                color: isActive ? Colors.white : _iceTint,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: isActive ? FontWeight.bold : FontWeight.w500,
                    color: isActive
                        ? Colors.white
                        : Colors.white.withValues(alpha: 0.88),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}