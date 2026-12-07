enum UserRole { admin, kasir }

class UserModel {
  final int? id;
  final String nama;
  final String username;
  final String password;
  final UserRole role;

  const UserModel({
    this.id,
    required this.nama,
    required this.username,
    required this.password,
    required this.role,
  });

  factory UserModel.fromMap(Map<String, dynamic> map) {
    return UserModel(
      id: map['id'] as int?,
      nama: map['nama'] as String,
      username: map['username'] as String,
      password: map['password'] as String,
      role: map['role'] == 'admin' ? UserRole.admin : UserRole.kasir,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'nama': nama,
      'username': username,
      'password': password,
      'role': role == UserRole.admin ? 'admin' : 'kasir',
    };
  }
}