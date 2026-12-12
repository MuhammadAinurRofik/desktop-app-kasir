import 'package:material_ui/material_ui.dart';
import '../../controllers/auth_controller.dart';
import '../../layouts/admin_layout.dart';
import '../../models/role_model.dart';
import '../../models/user_model.dart';
import '../../services/database_service.dart';
import '../../services/sheets_sync_service.dart';
import '../kasir/pos.dart';

class LoginView extends StatefulWidget {
  const LoginView({super.key});

  @override
  State<LoginView> createState() => _LoginViewState();
}

class _LoginViewState extends State<LoginView> {
  final _authController = AuthController();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _passwordFocusNode = FocusNode();

  bool _sembunyikanPassword = true;
  bool _isLoading = false;
  String? _pesanError;

  // Palet warna TokuPOS (Deep Navy, Vibrant Orange & Soft Ice Blue)
  static const Color _navyPrimary = Color(0xFF0B4B6C);
  static const Color _navyDark = Color(0xFF073248);
  static const Color _orangeAccent = Color(0xFFF26E11);
  static const Color _iceBgLight = Color(0xFFEEF7FC);
  static const Color _textDark = Color(0xFF1E293B);

  @override
  void initState() {
    super.initState();
    SheetsSyncService.instance.tarikDataDariSheets();
  }

  Future<UserModel> _bekaliHakAksesUser(UserModel user) async {
    if (user.isOwner) {
      return user.copyWith(hakAkses: AppPermissions.semuaIzin);
    }

    final roleData = await DatabaseService.instance.getRoleByName(user.roleRaw);
    if (roleData != null) {
      return user.copyWith(hakAkses: roleData.hakAkses);
    }

    return user;
  }

  Future<void> _prosesLogin() async {
    if (_usernameController.text.trim().isEmpty ||
        _passwordController.text.trim().isEmpty) {
      setState(() {
        _pesanError = 'Masukkan username dan kata sandi terlebih dahulu.';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _pesanError = null;
    });

    UserModel? user = await _authController.login(
      _usernameController.text,
      _passwordController.text,
    );

    if (user == null) {
      await SheetsSyncService.instance.tarikDataDariSheets(paksa: true);
      user = await _authController.login(
        _usernameController.text,
        _passwordController.text,
      );
    }

    if (!mounted) return;

    if (user == null) {
      setState(() {
        _isLoading = false;
        _pesanError = 'Username atau kata sandi salah!';
      });
      return;
    }

    final userDenganAkses = await _bekaliHakAksesUser(user);

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (!userDenganAkses.isOwner && userDenganAkses.hakAkses.isEmpty) {
      setState(() {
        _pesanError =
            'Role "${userDenganAkses.roleRaw}" belum memiliki hak akses aktif. Hubungi Pemilik Usaha.';
      });
      return;
    }

    if (userDenganAkses.bisaMasukPanelManajemen) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => AdminLayoutView(user: userDenganAkses),
        ),
      );
    } else {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => KasirPosView(user: userDenganAkses),
        ),
      );
    }
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    _passwordFocusNode.dispose();
    super.dispose();
  }

  Widget _buildBrandHeader({bool isDesktopPanel = false}) {
    final textColor = isDesktopPanel ? Colors.white : _textDark;
    final subTextColor =
        isDesktopPanel ? const Color(0xFFBAE6FD) : const Color(0xFF64748B);

    return Column(
      crossAxisAlignment:
          isDesktopPanel ? CrossAxisAlignment.start : CrossAxisAlignment.center,
      children: [
        Container(
          width: 68,
          height: 68,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: _navyDark.withValues(alpha: isDesktopPanel ? 0.35 : 0.14),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Image.asset(
              'assets/images/logo_app.png',
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) {
                return Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [_navyPrimary, _navyDark],
                    ),
                  ),
                  child: const Icon(
                    Icons.point_of_sale_rounded,
                    color: Colors.white,
                    size: 32,
                  ),
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 18),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Toku',
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w800,
                color: textColor,
                letterSpacing: -0.5,
              ),
            ),
            const Text(
              'POS',
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w800,
                color: _orangeAccent,
                letterSpacing: -0.5,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          'Sistem Kasir & Manajemen Usaha Terpadu',
          textAlign: isDesktopPanel ? TextAlign.left : TextAlign.center,
          style: TextStyle(
            fontSize: 13.5,
            color: subTextColor,
            height: 1.4,
          ),
        ),
      ],
    );
  }

  Widget _buildDesktopFeatureItem(IconData icon, String title, String subtitle) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(
            color: _orangeAccent.withValues(alpha: 0.18),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: _orangeAccent, size: 18),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(
                  color: Color(0xFFCBD5E1),
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLoginForm({required bool showMobileHeader}) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showMobileHeader) ...[
          _buildBrandHeader(isDesktopPanel: false),
          const SizedBox(height: 28),
        ] else ...[
          const Text(
            'Selamat Datang Kembali',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: _textDark,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Masuk menggunakan akun kasir atau pemilik usaha Anda.',
            style: TextStyle(
              fontSize: 13,
              color: Color(0xFF64748B),
            ),
          ),
          const SizedBox(height: 28),
        ],

        if (_pesanError != null) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: BoxDecoration(
              color: const Color(0xFFFEF2F2),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFFECACA)),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.error_outline_rounded,
                  size: 18,
                  color: Color(0xFFDC2626),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _pesanError!,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: Color(0xFFB91C1C),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
        ],

        // Input Username
        const Text(
          'Username',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: Color(0xFF334155),
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _usernameController,
          textInputAction: TextInputAction.next,
          onSubmitted: (_) => _passwordFocusNode.requestFocus(),
          style: const TextStyle(
            fontSize: 14,
            color: _textDark,
            fontWeight: FontWeight.w500,
          ),
          decoration: InputDecoration(
            hintText: 'Masukkan username Anda',
            hintStyle: const TextStyle(
              color: Color(0xFF94A3B8),
              fontSize: 13.5,
              fontWeight: FontWeight.w400,
            ),
            filled: true,
            fillColor: _iceBgLight,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            prefixIcon: const Icon(
              Icons.person_outline_rounded,
              size: 20,
              color: _navyPrimary,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Color(0xFFD6E8F5), width: 1.2),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: _navyPrimary, width: 1.6),
            ),
          ),
        ),
        const SizedBox(height: 18),

        // Input Password
        const Text(
          'Kata Sandi',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: Color(0xFF334155),
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _passwordController,
          focusNode: _passwordFocusNode,
          obscureText: _sembunyikanPassword,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _prosesLogin(),
          style: const TextStyle(
            fontSize: 14,
            color: _textDark,
            fontWeight: FontWeight.w500,
          ),
          decoration: InputDecoration(
            hintText: 'Masukkan kata sandi',
            hintStyle: const TextStyle(
              color: Color(0xFF94A3B8),
              fontSize: 13.5,
              fontWeight: FontWeight.w400,
            ),
            filled: true,
            fillColor: _iceBgLight,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            prefixIcon: const Icon(
              Icons.lock_outline_rounded,
              size: 20,
              color: _navyPrimary,
            ),
            suffixIcon: IconButton(
              icon: Icon(
                _sembunyikanPassword
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
                size: 20,
                color: const Color(0xFF64748B),
              ),
              onPressed: () {
                setState(() => _sembunyikanPassword = !_sembunyikanPassword);
              },
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Color(0xFFD6E8F5), width: 1.2),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: _navyPrimary, width: 1.6),
            ),
          ),
        ),
        const SizedBox(height: 26),

        // Tombol Masuk (Vibrant Orange seperti tombol Add to Cart pada referensi)
        SizedBox(
          height: 50,
          child: ElevatedButton(
            onPressed: _isLoading ? null : _prosesLogin,
            style: ElevatedButton.styleFrom(
              backgroundColor: _orangeAccent,
              disabledBackgroundColor: _orangeAccent.withValues(alpha: 0.6),
              foregroundColor: Colors.white,
              elevation: 2,
              shadowColor: _orangeAccent.withValues(alpha: 0.35),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: _isLoading
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: Colors.white,
                    ),
                  )
                : const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'Masuk ke Aplikasi',
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.2,
                        ),
                      ),
                      SizedBox(width: 8),
                      Icon(
                        Icons.arrow_forward_rounded,
                        size: 18,
                        color: Colors.white,
                      ),
                    ],
                  ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _iceBgLight,
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFFF3FAFE),
              Color(0xFFE3F2FA),
              Color(0xFFD6EBF7),
            ],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final isDesktop = constraints.maxWidth >= 760;

                  // Tampilan Desktop / Tablet Lebar
                  if (isDesktop) {
                    return Container(
                      width: 820,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [
                          BoxShadow(
                            color: _navyPrimary.withValues(alpha: 0.12),
                            blurRadius: 32,
                            offset: const Offset(0, 14),
                          ),
                        ],
                      ),
                      child: IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Panel Branding Kiri (Deep Navy seperti banner promo referensi)
                            Expanded(
                              flex: 5,
                              child: Container(
                                padding: const EdgeInsets.all(40),
                                decoration: const BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: [
                                      _navyPrimary,
                                      _navyDark,
                                    ],
                                  ),
                                  borderRadius: BorderRadius.only(
                                    topLeft: Radius.circular(24),
                                    bottomLeft: Radius.circular(24),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    _buildBrandHeader(isDesktopPanel: true),
                                    const SizedBox(height: 36),
                                    Column(
                                      children: [
                                        _buildDesktopFeatureItem(
                                          Icons.inventory_2_outlined,
                                          'Produk & Layanan Jasa',
                                          'Kelola stok barang dan katalog jasa dalam satu transaksi.',
                                        ),
                                        const SizedBox(height: 18),
                                        _buildDesktopFeatureItem(
                                          Icons.print_outlined,
                                          'Cetak Struk & WhatsApp',
                                          'Dukungan printer thermal Bluetooth dan kirim nota digital.',
                                        ),
                                        const SizedBox(height: 18),
                                        _buildDesktopFeatureItem(
                                          Icons.cloud_sync_outlined,
                                          'Sinkronisasi Multi-Perangkat',
                                          'Data laporan, akun & hak akses terhubung otomatis.',
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),

                            // Panel Form Login Kanan
                            Expanded(
                              flex: 6,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 44, vertical: 48),
                                child: _buildLoginForm(showMobileHeader: false),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }

                  // Tampilan Mobile / Layar Sempit
                  return ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 410),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 26, vertical: 34),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [
                          BoxShadow(
                            color: _navyPrimary.withValues(alpha: 0.1),
                            blurRadius: 24,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: _buildLoginForm(showMobileHeader: true),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}