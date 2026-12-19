class BahanBakuModel {
  final String id;
  final String nama;
  /// Satuan terkecil untuk takaran resep: 'gram', 'ml', 'pcs', 'butir', 'porsi'
  final String satuanTerkecil;
  /// Saldo stok saat ini dalam satuan terkecil (misal: 10000.0 gram)
  final double stokTersedia;
  /// Batas minimum peringatan stok bahan baku
  final double minStok;
  /// Harga modal per 1 satuan terkecil (misal: Rp 14.0 / gram)
  final double hargaPerSatuan;

  const BahanBakuModel({
    required this.id,
    required this.nama,
    required this.satuanTerkecil,
    required this.stokTersedia,
    this.minStok = 500,
    required this.hargaPerSatuan,
  });

  bool get isKritis => stokTersedia <= minStok;

  int get nilaiAsetTersisa => (stokTersedia * hargaPerSatuan).round();

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'nama': nama,
      'satuan_terkecil': satuanTerkecil,
      'stok_tersedia': stokTersedia,
      'min_stok': minStok,
      'harga_per_satuan': hargaPerSatuan,
    };
  }

  factory BahanBakuModel.fromMap(Map<String, dynamic> map) {
    return BahanBakuModel(
      id: map['id']?.toString() ?? '',
      nama: map['nama']?.toString() ?? '',
      satuanTerkecil: map['satuan_terkecil']?.toString() ?? 'gram',
      stokTersedia: (map['stok_tersedia'] as num?)?.toDouble() ?? 0.0,
      minStok: (map['min_stok'] as num?)?.toDouble() ?? 500.0,
      hargaPerSatuan: (map['harga_per_satuan'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class KomposisiResepModel {
  final int? id;
  final String kodeProduk;
  final String bahanBakuId;
  final String namaBahan;
  final String satuanTerkecil;
  /// Takaran pemakaian untuk 1 porsi menu jual (misal: 150.0 gram)
  final double takaranPerPorsi;
  /// Harga per satuan terkecil saat ini (di-join dari tabel bahan_baku)
  final double hargaPerSatuan;
  /// Stok tersedia saat ini (di-join dari tabel bahan_baku)
  final double stokTersedia;

  const KomposisiResepModel({
    this.id,
    required this.kodeProduk,
    required this.bahanBakuId,
    required this.namaBahan,
    required this.satuanTerkecil,
    required this.takaranPerPorsi,
    this.hargaPerSatuan = 0.0,
    this.stokTersedia = 0.0,
  });

  double get biayaBahanPerPorsi => takaranPerPorsi * hargaPerSatuan;

  /// Maksimal porsi yang sanggup dibuat dari bahan ini saja
  int get maksimalPorsiDariBahanIni {
    if (takaranPerPorsi <= 0) return 0;
    return (stokTersedia / takaranPerPorsi).floor();
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'kode_produk': kodeProduk,
      'bahan_baku_id': bahanBakuId,
      'nama_bahan': namaBahan,
      'satuan_terkecil': satuanTerkecil,
      'takaran_per_porsi': takaranPerPorsi,
    };
  }
}

class RingkasanBomProduk {
  final String kodeProduk;
  final bool punyaResep;
  final int hppOtomatis;
  final int porsiSiapJual;
  final String? bahanPembatas;
  final List<KomposisiResepModel> komposisi;

  const RingkasanBomProduk({
    required this.kodeProduk,
    required this.punyaResep,
    required this.hppOtomatis,
    required this.porsiSiapJual,
    this.bahanPembatas,
    this.komposisi = const [],
  });
}