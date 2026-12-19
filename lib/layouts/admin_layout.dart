import 'package:material_ui/material_ui.dart';
import '../models/role_model.dart';
import '../models/user_model.dart';
import '../views/admin/widgets/admin_sidebar.dart';
import '../views/admin/dashboard.dart';
import '../views/admin/stok.dart';
import '../views/admin/pembelian.dart';
import '../views/admin/jasa.dart';
import '../views/admin/laporan.dart';
import '../views/admin/pengeluaran.dart';
import '../views/admin/diskon.dart';
import '../views/admin/usaha_akun.dart';

class AdminLayoutView extends StatefulWidget {
  final UserModel user;

  const AdminLayoutView({super.key, required this.user});

  @override
  State<AdminLayoutView> createState() => _AdminLayoutViewState();
}

class _AdminLayoutViewState extends State<AdminLayoutView> {
  // Palet warna TokuPOS (Deep Navy, Vibrant Orange & Soft Ice Blue)
  static const Color _navyPrimary = Color(0xFF0B4B6C);
  static const Color _navyDark = Color(0xFF073248);
  static const Color _orangeAccent = Color(0xFFF26E11);
  static const Color _iceBgLight = Color(0xFFEEF7FC);

  late int _selectedIndex;
  int _sidebarRefreshCount = 0;

  final List<String> _judulHalaman = const [
    'Beranda',
    'Stok Barang',
    'Katalog Jasa',
    'Laporan Keuangan',
    'Diskon & Voucher',
    'Usaha & Akun',
    'Pengeluaran & Stok Keluar',
    'Pembelian & Supplier',
  ];

  @override
  void initState() {
    super.initState();
    _selectedIndex = _cariIndexPertamaDiizinkan();
  }

  int _cariIndexPertamaDiizinkan() {
    final u = widget.user;
    if (u.punyaAkses(AppPermissions.lihatDashboard)) return 0;
    if (u.punyaAkses(AppPermissions.lihatStok) ||
        u.punyaAkses(AppPermissions.kelolaStok)) {
      return 1;
    }
    if (u.punyaAkses(AppPermissions.kelolaPembelian)) return 7;
    if (u.punyaAkses(AppPermissions.lihatLaporan)) return 3;
    if (u.punyaAkses(AppPermissions.kelolaPengeluaran)) return 6;
    if (u.punyaAkses(AppPermissions.kelolaDiskon)) return 4;
    if (u.punyaAkses(AppPermissions.kelolaPengguna) ||
        u.punyaAkses(AppPermissions.pengaturanToko)) {
      return 5;
    }
    return 0;
  }

  Widget _buildActivePage() {
    switch (_selectedIndex) {
      case 0:
        return const AdminDashboardContent();
      case 1:
        return AdminStokView(currentUser: widget.user);
      case 2:
        return AdminJasaView(currentUser: widget.user);
      case 3:
        return AdminLaporanView(
          bolehProsesRefund:
              widget.user.punyaAkses(AppPermissions.prosesRefund),
        );
      case 4:
        return const AdminDiskonView();
      case 5:
        return AdminUsahaAkunView(
          currentUser: widget.user,
          onProfilTersimpan: () {
            setState(() {
              _sidebarRefreshCount++;
            });
          },
        );
      case 6:
        return PengeluaranView(user: widget.user);
      case 7:
        return AdminPembelianView(user: widget.user);
      default:
        return const AdminDashboardContent();
    }
  }

  @override
  Widget build(BuildContext context) {
    final safeIndex =
        (_selectedIndex >= 0 && _selectedIndex < _judulHalaman.length)
            ? _selectedIndex
            : 0;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isMobileOrPortrait = constraints.maxWidth < 850;

        if (isMobileOrPortrait) {
          return Scaffold(
            backgroundColor: _iceBgLight,
            appBar: AppBar(
              backgroundColor: _navyPrimary,
              foregroundColor: Colors.white,
              elevation: 0,
              title: Text(
                _judulHalaman[safeIndex],
                style: const TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.bold,
                  letterSpacing: -0.2,
                ),
              ),
              actions: [
                Padding(
                  padding: const EdgeInsets.only(right: 14),
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.18),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            decoration: const BoxDecoration(
                              color: _orangeAccent,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            widget.user.nama,
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            drawer: Drawer(
              width: 245,
              backgroundColor: _navyDark,
              child: SafeArea(
                child: AdminSidebar(
                  selectedIndex: _selectedIndex,
                  refreshTrigger: _sidebarRefreshCount,
                  user: widget.user,
                  onMenuSelected: (index) {
                    setState(() {
                      _selectedIndex = index;
                    });
                    Navigator.of(context).pop();
                  },
                ),
              ),
            ),
            body: _buildActivePage(),
          );
        }

        // Mode Tablet Landscape & Desktop
        return Scaffold(
          backgroundColor: _iceBgLight,
          body: Row(
            children: [
              AdminSidebar(
                selectedIndex: _selectedIndex,
                refreshTrigger: _sidebarRefreshCount,
                user: widget.user,
                onMenuSelected: (index) {
                  setState(() {
                    _selectedIndex = index;
                  });
                },
              ),
              Expanded(
                child: _buildActivePage(),
              ),
            ],
          ),
        );
      },
    );
  }
}