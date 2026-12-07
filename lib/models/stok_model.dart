class StokModel {
  final int? id;
  final String kode;
  final String nama;
  final String kategori;
  final String satuan;
  final String rak;
  final String? gambar;
  final int modal;
  final int jual;
  final int stok;
  final int minStok;

  StokModel({
    this.id,
    required this.kode,
    required this.nama,
    required this.kategori,
    this.satuan = 'pcs',
    this.rak = '-',
    this.gambar,
    required this.modal,
    required this.jual,
    required this.stok,
    required this.minStok,
  });

  int get margin => jual - modal;
  bool get isKritis => stok <= minStok;

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'kode': kode,
      'nama': nama,
      'kategori': kategori,
      'satuan': satuan,
      'rak': rak,
      'gambar': gambar,
      'modal': modal,
      'jual': jual,
      'stok': stok,
      'min_stok': minStok,
    };
  }

  factory StokModel.fromMap(Map<String, dynamic> map) {
    return StokModel(
      id: map['id'] as int?,
      kode: map['kode'] as String? ?? '',
      nama: map['nama'] as String? ?? '',
      kategori: map['kategori'] as String? ?? 'Umum',
      satuan: map['satuan'] as String? ?? 'pcs',
      rak: map['rak'] as String? ?? '-',
      gambar: map['gambar'] as String?,
      modal: (map['modal'] as num?)?.toInt() ?? 0,
      jual: (map['jual'] as num?)?.toInt() ?? 0,
      stok: (map['stok'] as num?)?.toInt() ?? 0,
      minStok: (map['min_stok'] as num?)?.toInt() ?? 0,
    );
  }
}