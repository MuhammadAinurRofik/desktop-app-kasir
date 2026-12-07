class JasaModel {
  final int? id;
  final String kode;
  final String nama;
  final String satuan;
  final String ketentuanKasir;
  final int harga;
  final bool hargaFleksibel;

  JasaModel({
    this.id,
    required this.kode,
    required this.nama,
    this.satuan = 'per pengerjaan',
    this.ketentuanKasir = 'Harga mati di kasir',
    required this.harga,
    this.hargaFleksibel = false,
  });

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'kode': kode,
      'nama': nama,
      'kategori': satuan,
      'estimasi_durasi': ketentuanKasir,
      'harga': harga,
      'harga_fleksibel': hargaFleksibel ? 1 : 0,
    };
  }

  factory JasaModel.fromMap(Map<String, dynamic> map) {
    final fleksibel = ((map['harga_fleksibel'] as num?)?.toInt() ?? 0) == 1;
    final rawSatuan = map['kategori'] as String? ?? '';
    final rawKetentuan = map['estimasi_durasi'] as String? ?? '';

    return JasaModel(
      id: map['id'] as int?,
      kode: map['kode'] as String? ?? '',
      nama: map['nama'] as String? ?? '',
      satuan: (rawSatuan.isEmpty || rawSatuan == 'Layanan Umum')
          ? 'per pengerjaan'
          : rawSatuan,
      ketentuanKasir: (rawKetentuan.isEmpty || rawKetentuan == '-')
          ? (fleksibel ? 'Bisa dinego/ubah di kasir' : 'Harga mati di kasir')
          : rawKetentuan,
      harga: (map['harga'] as num?)?.toInt() ?? 0,
      hargaFleksibel: fleksibel,
    );
  }
}