class RefundModel {
  final String id;
  final String idLaporan;
  final DateTime tanggal;
  final String kodeProduk;
  final String namaProduk;
  final int qtyRefund;
  final int nominalRefund;
  final int hppRefund;
  /// true = stok produk / bahan baku BOM dikembalikan
  /// false = barang rusak / makanan sudah dimasak (stok tidak kembali)
  final bool kembalikanStok;
  final String alasan;
  final String diprosesOleh;

  const RefundModel({
    required this.id,
    required this.idLaporan,
    required this.tanggal,
    required this.kodeProduk,
    required this.namaProduk,
    required this.qtyRefund,
    required this.nominalRefund,
    required this.hppRefund,
    required this.kembalikanStok,
    required this.alasan,
    required this.diprosesOleh,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'id_laporan': idLaporan,
      'tanggal': tanggal.toIso8601String(),
      'kode_produk': kodeProduk,
      'nama_produk': namaProduk,
      'qty_refund': qtyRefund,
      'nominal_refund': nominalRefund,
      'hpp_refund': hppRefund,
      'kembalikan_stok': kembalikanStok ? 1 : 0,
      'alasan': alasan,
      'diproses_oleh': diprosesOleh,
    };
  }

  factory RefundModel.fromMap(Map<String, dynamic> map) {
    return RefundModel(
      id: map['id']?.toString() ?? '',
      idLaporan: map['id_laporan']?.toString() ?? '',
      tanggal: DateTime.tryParse(map['tanggal']?.toString() ?? '') ??
          DateTime.now(),
      kodeProduk: map['kode_produk']?.toString() ?? '',
      namaProduk: map['nama_produk']?.toString() ?? '',
      qtyRefund: (map['qty_refund'] as num?)?.toInt() ?? 0,
      nominalRefund: (map['nominal_refund'] as num?)?.toInt() ?? 0,
      hppRefund: (map['hpp_refund'] as num?)?.toInt() ?? 0,
      kembalikanStok: (map['kembalikan_stok'] as num?)?.toInt() == 1,
      alasan: map['alasan']?.toString() ?? '',
      diprosesOleh: map['diproses_oleh']?.toString() ?? '',
    );
  }
}