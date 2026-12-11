import 'package:material_ui/material_ui.dart';
import '../models/role_model.dart';
import '../models/user_model.dart';
import '../widgets/admin_sidebar.dart';
import '../views/admin/dashboard.dart';
import '../views/admin/stok.dart';
import '../views/admin/jasa.dart';
import '../views/admin/laporan.dart';
import '../views/admin/usaha_akun.dart';

class AdminLayoutView extends StatefulWidget {
  final UserModel user;

  const AdminLayoutView({super.key, required this.user});

  @override
  State<AdminLayoutView> createState() => _AdminLayoutViewState();
}

class _AdminLayoutViewState extends State<AdminLayoutView> {
  late int _selectedIndex;
  int _sidebarRefreshCount = 0;

  final List<String> _judulHalaman = const [
    'Beranda',
    'Stok Barang',
    'Katalog Jasa',
    'Laporan Keuangan',
    'Usaha & Akun',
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
    if (u.punyaAkses(AppPermissions.lihatLaporan)) return 3;
    if (u.punyaAkses(AppPermissions.kelolaPengguna) ||
        u.punyaAkses(AppPermissions.pengaturanToko)) {
      return 4;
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
        return const AdminLaporanView();
      case 4:
        return AdminUsahaAkunView(
          currentUser: widget.user,
          onProfilTersimpan: () {
            setState(() {
              _sidebarRefreshCount++;
            });
          },
        );
      default:
        return const AdminDashboardContent();
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isMobileOrPortrait = constraints.maxWidth < 850;

        if (isMobileOrPortrait) {
          return Scaffold(
            backgroundColor: const Color(0xFFF7F8FA),
            appBar: AppBar(
              backgroundColor: const Color(0xFF1F232C),
              foregroundColor: Colors.white,
              elevation: 0,
              title: Text(
                _judulHalaman[_selectedIndex],
                style:
                    const TextStyle(fontSize: 16.5, fontWeight: FontWeight.bold),
              ),
              actions: [
                Padding(
                  padding: const EdgeInsets.only(right: 14),
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        widget.user.nama,
                        style: const TextStyle(
                            fontSize: 11.5, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            drawer: Drawer(
              width: 260,
              backgroundColor: const Color(0xFF1F232C),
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
          backgroundColor: const Color(0xFFF7F8FA),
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