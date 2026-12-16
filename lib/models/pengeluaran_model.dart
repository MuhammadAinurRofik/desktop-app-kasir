class PengeluaranModel {
  final String id;
  final DateTime tanggal;
  final String jenis; // 'operasional' atau 'stok_terbuang'
  final String kategori; // Misal: 'Listrik & Air', 'Gaji', 'Bahan Habis Pakai', 'Barang Rusak / Kedaluwarsa'
  final String keterangan;
  final String? kodeProduk;
  final String? namaProduk;
  final int qtyProduk;
  final int nominal; // Biaya operasional atau (qtyProduk * hargaModal)
  final String dicatatOleh;

  PengeluaranModel({
    required this.id,
    required this.tanggal,
    required this.jenis,
    required this.kategori,
    required this.keterangan,
    this.kodeProduk,
    this.namaProduk,
    this.qtyProduk = 0,
    required this.nominal,
    required this.dicatatOleh,
  });

  bool get isStokTerbuang => jenis == 'stok_terbuang';

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'tanggal': tanggal.toIso8601String(),
      'jenis': jenis,
      'kategori': kategori,
      'keterangan': keterangan,
      'kode_produk': kodeProduk ?? '',
      'nama_produk': namaProduk ?? '',
      'qty_produk': qtyProduk,
      'nominal': nominal,
      'dicatat_oleh': dicatatOleh,
    };
  }

  factory PengeluaranModel.fromMap(Map<String, dynamic> map) {
    return PengeluaranModel(
      id: map['id']?.toString() ?? '',
      tanggal: DateTime.tryParse(map['tanggal']?.toString() ?? '') ?? DateTime.now(),
      jenis: map['jenis']?.toString() ?? 'operasional',
      kategori: map['kategori']?.toString() ?? 'Operasional Umum',
      keterangan: map['keterangan']?.toString() ?? '',
      kodeProduk: (map['kode_produk']?.toString() ?? '').isEmpty
          ? null
          : map['kode_produk'].toString(),
      namaProduk: (map['nama_produk']?.toString() ?? '').isEmpty
          ? null
          : map['nama_produk'].toString(),
      qtyProduk: int.tryParse(map['qty_produk']?.toString() ?? '0') ?? 0,
      nominal: int.tryParse(map['nominal']?.toString() ?? '0') ?? 0,
      dicatatOleh: map['dicatat_oleh']?.toString() ?? 'Admin',
    );
  }
}