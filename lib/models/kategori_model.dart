class KategoriModel {
  final int? id;
  final String nama;

  KategoriModel({
    this.id,
    required this.nama,
  });

  factory KategoriModel.fromMap(Map<String, dynamic> map) {
    return KategoriModel(
      id: map['id'] as int?,
      nama: map['nama'] as String? ?? '',
    );
  }
}