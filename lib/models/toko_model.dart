class TokoModel {
  final int id;
  final String namaUsaha;
  final String jenisUsaha;
  final String telepon;
  final String alamat;
  final String? logoPath;
  final bool fiturJasaAktif;

  TokoModel({
    this.id = 1,
    required this.namaUsaha,
    required this.jenisUsaha,
    this.telepon = '',
    this.alamat = '',
    this.logoPath,
    this.fiturJasaAktif = true,
  });

  factory TokoModel.fromMap(Map<String, dynamic> map) {
    return TokoModel(
      id: map['id'] ?? 1,
      namaUsaha: map['nama_usaha'] ?? 'Usaha Maju Bersama',
      jenisUsaha: map['jenis_usaha'] ?? 'Campuran (Produk & Jasa)',
      telepon: map['telepon'] ?? '',
      alamat: map['alamat'] ?? '',
      logoPath: map['logo_path'],
      fiturJasaAktif: (map['fitur_jasa_aktif'] ?? 1) == 1,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'nama_usaha': namaUsaha,
      'jenis_usaha': jenisUsaha,
      'telepon': telepon,
      'alamat': alamat,
      'logo_path': logoPath,
      'fitur_jasa_aktif': fiturJasaAktif ? 1 : 0,
    };
  }
}