import 'role_model.dart';

enum UserRole { admin, kasir }

class UserModel {
  final int? id;
  final String nama;
  final String username;
  final String password;
  final String roleRaw;
  final List<String> hakAkses;

  const UserModel({
    this.id,
    required this.nama,
    required this.username,
    required this.password,
    required this.roleRaw,
    this.hakAkses = const [],
  });

  /// Getter kompatibilitas untuk kode lama yang masih mengecek UserRole
  UserRole get role {
    final lower = roleRaw.trim().toLowerCase();
    if (lower == 'admin' || lower == 'owner') return UserRole.admin;
    return UserRole.kasir;
  }

  /// Cek apakah user ini merupakan Owner / Super Admin
  bool get isOwner {
    final lower = roleRaw.trim().toLowerCase();
    return lower == 'admin' || lower == 'owner';
  }

  /// Cek apakah user memiliki izin spesifik berdasarkan role-nya
  bool punyaAkses(String kodeIzin) {
    if (isOwner) return true;
    return hakAkses.contains(kodeIzin);
  }

  /// Cek apakah user punya akses ke area manajemen (Dashboard, Stok, Laporan, atau Pengaturan)
  bool get bisaMasukPanelManajemen {
    if (isOwner) return true;
    return punyaAkses(AppPermissions.lihatDashboard) ||
        punyaAkses(AppPermissions.lihatStok) ||
        punyaAkses(AppPermissions.kelolaStok) ||
        punyaAkses(AppPermissions.lihatLaporan) ||
        punyaAkses(AppPermissions.kelolaPengguna) ||
        punyaAkses(AppPermissions.pengaturanToko);
  }

  UserModel copyWith({
    int? id,
    String? nama,
    String? username,
    String? password,
    String? roleRaw,
    List<String>? hakAkses,
  }) {
    return UserModel(
      id: id ?? this.id,
      nama: nama ?? this.nama,
      username: username ?? this.username,
      password: password ?? this.password,
      roleRaw: roleRaw ?? this.roleRaw,
      hakAkses: hakAkses ?? List<String>.from(this.hakAkses),
    );
  }

  factory UserModel.fromMap(Map<String, dynamic> map) {
    final rawRole = (map['role'] ?? 'kasir').toString().trim();
    final lower = rawRole.toLowerCase();

    // Default fallback izin jika objek belum dibekali data dari tabel roles
    List<String> defaultIzin;
    if (lower == 'admin' || lower == 'owner') {
      defaultIzin = AppPermissions.semuaIzin;
    } else if (lower == 'kasir') {
      defaultIzin = AppPermissions.defaultIzinKasir;
    } else {
      defaultIzin = [];
    }

    return UserModel(
      id: map['id'] as int?,
      nama: (map['nama'] ?? '').toString(),
      username: (map['username'] ?? '').toString(),
      password: (map['password'] ?? '').toString(),
      roleRaw: rawRole.isEmpty ? 'kasir' : rawRole,
      hakAkses: defaultIzin,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'nama': nama,
      'username': username,
      'password': password,
      'role': roleRaw,
    };
  }
}