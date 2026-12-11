import '../models/role_model.dart';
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

  // ==================== MANAJEMEN ROLE & HAK AKSES ====================
  Future<List<RoleModel>> ambilSemuaRole() async {
    return await _dbService.getAllRoles();
  }

  Future<String?> tambahRoleBaru({
    required String namaRole,
    required String deskripsi,
    required List<String> hakAkses,
  }) async {
    final bersih = namaRole.trim();
    if (bersih.isEmpty) return 'Nama role wajib diisi.';
    if (hakAkses.isEmpty) return 'Pilih minimal 1 hak akses untuk role ini.';

    final semuaRole = await _dbService.getAllRoles();
    final bentrok = semuaRole.any(
      (r) => r.namaRole.trim().toLowerCase() == bersih.toLowerCase(),
    );
    if (bentrok) {
      return 'Role "$bersih" sudah ada. Gunakan nama role lain.';
    }

    await _dbService.insertRole(
      RoleModel(
        namaRole: bersih,
        deskripsi: deskripsi.trim(),
        hakAkses: hakAkses,
        isSystemRole: false,
      ),
    );

    SheetsSyncService.instance.jadwalkanSyncRole();
    return null;
  }

  Future<String?> editRole({
    required RoleModel roleLama,
    required String namaRoleBaru,
    required String deskripsiBaru,
    required List<String> hakAksesBaru,
  }) async {
    if (roleLama.id == null) return 'ID role tidak valid.';
    final bersih = namaRoleBaru.trim();
    if (bersih.isEmpty) return 'Nama role wajib diisi.';

    final isOwner = roleLama.namaRole.trim().toLowerCase() == 'admin' ||
        roleLama.namaRole.trim().toLowerCase() == 'owner';

    final aksesFinal = isOwner ? AppPermissions.semuaIzin : hakAksesBaru;
    if (aksesFinal.isEmpty) {
      return 'Pilih minimal 1 hak akses untuk role ini.';
    }

    final semuaRole = await _dbService.getAllRoles();
    final bentrok = semuaRole.any(
      (r) =>
          r.id != roleLama.id &&
          r.namaRole.trim().toLowerCase() == bersih.toLowerCase(),
    );
    if (bentrok) {
      return 'Nama role "$bersih" sudah digunakan role lain.';
    }

    final namaFinal = roleLama.isSystemRole ? roleLama.namaRole : bersih;

    await _dbService.updateRole(
      RoleModel(
        id: roleLama.id,
        namaRole: namaFinal,
        deskripsi: deskripsiBaru.trim(),
        hakAkses: aksesFinal,
        isSystemRole: roleLama.isSystemRole,
      ),
    );

    SheetsSyncService.instance.jadwalkanSyncRole();
    return null;
  }

  Future<String?> hapusRole(RoleModel target) async {
    if (target.id == null) return 'ID role tidak valid.';
    if (target.isSystemRole) {
      return 'Role bawaan sistem (${target.namaRole}) tidak dapat dihapus.';
    }

    final semuaAkun = await _dbService.getAllUsers();
    final masihDipakai = semuaAkun.any(
      (u) =>
          u.roleRaw.trim().toLowerCase() ==
          target.namaRole.trim().toLowerCase(),
    );
    if (masihDipakai) {
      return 'Role "${target.namaRole}" masih digunakan oleh akun pengguna. Ubah role akun tersebut terlebih dahulu.';
    }

    await _dbService.deleteRole(target.id!);
    SheetsSyncService.instance.jadwalkanSyncRole();
    return null;
  }

  // ==================== MANAJEMEN AKUN PENGGUNA ====================
  Future<List<UserModel>> ambilSemuaAkun() async {
    return await _dbService.getAllUsers();
  }

  Future<String?> tambahAkunBaru({
    required String nama,
    required String username,
    required String password,
    required String role,
  }) async {
    if (nama.trim().isEmpty) return 'Nama lengkap pengguna wajib diisi.';
    if (username.trim().isEmpty) return 'Username login wajib diisi.';
    if (username.contains(' ')) return 'Username tidak boleh mengandung spasi.';
    if (password.trim().length < 3) return 'Password minimal 3 karakter.';
    if (role.trim().isEmpty) return 'Pilih role / hak akses untuk akun ini.';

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
      role: role.trim(),
    );

    SheetsSyncService.instance.jadwalkanSyncAkun();
    return null;
  }

  Future<String?> editAkun({
    required int id,
    required String nama,
    required String username,
    required String password,
    required String role,
    String? passwordHashLama,
  }) async {
    if (nama.trim().isEmpty) return 'Nama lengkap pengguna wajib diisi.';
    if (username.trim().isEmpty) return 'Username login wajib diisi.';
    if (username.contains(' ')) return 'Username tidak boleh mengandung spasi.';
    if (role.trim().isEmpty) return 'Pilih role / hak akses untuk akun ini.';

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
      role: role.trim(),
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
    final jumlahAdmin = semua.where((u) => u.isOwner).length;
    if (target.isOwner && jumlahAdmin <= 1) {
      return 'Minimal harus tersisa 1 akun Admin Pemilik di sistem.';
    }

    await _dbService.deleteUser(target.id!);
    SheetsSyncService.instance.jadwalkanSyncAkun();
    return null;
  }
}