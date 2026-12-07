import '../models/toko_model.dart';
import '../models/user_model.dart';
import '../services/database_service.dart';
import '../services/sheets_sync_service.dart';

class UsahaAkunController {
  final DatabaseService _dbService = DatabaseService.instance;

  // ==================== PROFIL USAHA UMKM ====================
  Future<TokoModel> ambilProfilUsaha() async {
    return await _dbService.getPengaturanToko();
  }

  Future<String?> simpanProfilUsaha({
    required String namaUsaha,
    required String jenisUsaha,
    required String alamat,
    required String telepon,
    String? logoPath,
  }) async {
    if (namaUsaha.trim().isEmpty) {
      return 'Nama usaha / toko wajib diisi.';
    }

    final profilSaatIni = await _dbService.getPengaturanToko();
    final profilUpdate = TokoModel(
      id: 1,
      namaUsaha: namaUsaha.trim(),
      jenisUsaha: jenisUsaha,
      alamat: alamat.trim(),
      telepon: telepon.trim(),
      logoPath: logoPath,
      fiturJasaAktif: profilSaatIni.fiturJasaAktif,
    );

    await _dbService.updatePengaturanToko(profilUpdate);
    return null;
  }

  // ==================== MANAJEMEN AKUN & HAK AKSES ====================
  Future<List<UserModel>> ambilSemuaAkun() async {
    return await _dbService.getAllUsers();
  }

  Future<String?> tambahAkunBaru({
    required String nama,
    required String username,
    required String password,
    required UserRole role,
  }) async {
    if (nama.trim().isEmpty) return 'Nama lengkap pengguna wajib diisi.';
    if (username.trim().isEmpty) return 'Username login wajib diisi.';
    if (username.contains(' ')) return 'Username tidak boleh mengandung spasi.';
    if (password.trim().length < 3) return 'Password minimal 3 karakter.';

    final semua = await _dbService.getAllUsers();
    final sudahAda = semua.any(
      (u) => u.username.toLowerCase() == username.trim().toLowerCase(),
    );
    if (sudahAda) {
      return 'Username "${username.trim()}" sudah digunakan akun lain.';
    }

    await _dbService.insertUser(
      nama: nama,
      username: username,
      password: password,
      role: role.name,
    );

    SheetsSyncService.instance.jadwalkanSyncAkun();
    return null;
  }

  Future<String?> editAkun({
    required int id,
    required String nama,
    required String username,
    required String password,
    required UserRole role,
    String? passwordHashLama,
  }) async {
    if (nama.trim().isEmpty) return 'Nama lengkap pengguna wajib diisi.';
    if (username.trim().isEmpty) return 'Username login wajib diisi.';
    if (username.contains(' ')) return 'Username tidak boleh mengandung spasi.';

    final passwordBersih = password.trim();
    if (passwordBersih.isEmpty &&
        (passwordHashLama == null || passwordHashLama.isEmpty)) {
      return 'Password minimal 3 karakter.';
    }
    if (passwordBersih.isNotEmpty && passwordBersih.length < 3) {
      return 'Password minimal 3 karakter.';
    }

    final semua = await _dbService.getAllUsers();
    final bentrok = semua.any(
      (u) =>
          u.id != id &&
          u.username.toLowerCase() == username.trim().toLowerCase(),
    );
    if (bentrok) {
      return 'Username "${username.trim()}" sudah digunakan akun lain.';
    }

    final passwordFinal =
        passwordBersih.isEmpty ? passwordHashLama! : passwordBersih;

    await _dbService.updateUser(
      id: id,
      nama: nama,
      username: username,
      password: passwordFinal,
      role: role.name,
    );

    SheetsSyncService.instance.jadwalkanSyncAkun();
    return null;
  }

  Future<String?> hapusAkun(UserModel target, UserModel currentUser) async {
    if (target.id == null) return 'ID akun tidak valid.';
    if (target.id == currentUser.id) {
      return 'Anda tidak dapat menghapus akun yang sedang digunakan login.';
    }

    final semua = await _dbService.getAllUsers();
    final jumlahAdmin = semua.where((u) => u.role == UserRole.admin).length;
    if (target.role == UserRole.admin && jumlahAdmin <= 1) {
      return 'Minimal harus tersisa 1 akun Admin Pemilik di sistem.';
    }

    await _dbService.deleteUser(target.id!);
    SheetsSyncService.instance.jadwalkanSyncAkun();
    return null;
  }
}