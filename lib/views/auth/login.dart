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
  bool _sembunyikanPassword = true;
  bool _isLoading = false;
  String? _pesanError;

  @override
  void initState() {
    super.initState();
    // Tarik data terbaru (termasuk role, akun & profil usaha) di latar belakang
    // jika URL Google Apps Script sudah terkonfigurasi di perangkat ini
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
    setState(() {
      _isLoading = true;
      _pesanError = null;
    });

    UserModel? user = await _authController.login(
      _usernameController.text,
      _passwordController.text,
    );

    // Jika akun/password baru saja ditambahkan atau diubah dari perangkat lain,
    // coba tarik pembaruan dari Google Sheets sekali lalu cek ulang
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

    // Muat daftar hak akses berdasarkan role yang melekat pada akun ini
    final userDenganAkses = await _bekaliHakAksesUser(user);

    if (!mounted) return;
    setState(() => _isLoading = false);

    // Validasi jika role tidak memiliki satu pun hak akses aktif
    if (!userDenganAkses.isOwner && userDenganAkses.hakAkses.isEmpty) {
      setState(() {
        _pesanError =
            'Role "${userDenganAkses.roleRaw}" belum memiliki hak akses aktif. Hubungi Pemilik Usaha.';
      });
      return;
    }

    // Jika punya akses ke area manajemen (Dashboard / Stok / Laporan / Pengaturan)
    if (userDenganAkses.bisaMasukPanelManajemen) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => AdminLayoutView(user: userDenganAkses),
        ),
      );
    } else {
      // Khusus role operasional kasir murni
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
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFFE2E8F0),
              Color(0xFFCBD5E1),
              Color(0xFF94A3B8),
            ],
          ),
        ),
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Container(
              width: 380,
              padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 64),
              decoration: BoxDecoration(
                color: const Color(0xFFFCFCFC),
                borderRadius: BorderRadius.circular(18),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.12),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Agent Login',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF0A0A0A),
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 36),
                  if (_pesanError != null) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF1F2),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFFECDD3)),
                      ),
                      child: Text(
                        _pesanError!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFFBE123C),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  SizedBox(
                    height: 44,
                    child: TextField(
                      controller: _usernameController,
                      onSubmitted: (_) => _prosesLogin(),
                      style: const TextStyle(
                          fontSize: 13.5, color: Color(0xFF1E293B)),
                      decoration: InputDecoration(
                        hintText: 'Username',
                        hintStyle: const TextStyle(
                            color: Color(0xFF9CA3AF), fontSize: 13.5),
                        filled: true,
                        fillColor: Colors.white,
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 10),
                        suffixIcon: const Icon(
                          Icons.account_circle_outlined,
                          size: 19,
                          color: Color(0xFF8E959E),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: const BorderSide(
                              color: Color(0xFF8E959E), width: 1),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: const BorderSide(
                              color: Color(0xFF3C4E4C), width: 1.5),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 44,
                    child: TextField(
                      controller: _passwordController,
                      obscureText: _sembunyikanPassword,
                      onSubmitted: (_) => _prosesLogin(),
                      style: const TextStyle(
                          fontSize: 13.5, color: Color(0xFF1E293B)),
                      decoration: InputDecoration(
                        hintText: 'Password',
                        hintStyle: const TextStyle(
                            color: Color(0xFF9CA3AF), fontSize: 13.5),
                        filled: true,
                        fillColor: Colors.white,
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 10),
                        suffixIcon: IconButton(
                          padding: EdgeInsets.zero,
                          icon: Icon(
                            _sembunyikanPassword
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                            size: 19,
                            color: const Color(0xFF8E959E),
                          ),
                          onPressed: () {
                            setState(() =>
                                _sembunyikanPassword = !_sembunyikanPassword);
                          },
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: const BorderSide(
                              color: Color(0xFF8E959E), width: 1),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: const BorderSide(
                              color: Color(0xFF3C4E4C), width: 1.5),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    height: 44,
                    child: ElevatedButton(
                      onPressed: _isLoading ? null : _prosesLogin,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF3C4E4C),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: _isLoading
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white),
                            )
                          : const Text(
                              'Masuk',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w500,
                                letterSpacing: 0.2,
                              ),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}