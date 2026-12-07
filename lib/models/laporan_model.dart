class DetailLaporanModel {
  final int? id;
  final int? laporanId;
  final String tipeItem; // 'produk' atau 'jasa'
  final String kodeItem;
  final String namaItem;
  final int qty;
  final String satuan;
  final int hargaModal;
  final int hargaJual;
  final bool hargaFleksibel;

  DetailLaporanModel({
    this.id,
    this.laporanId,
    required this.tipeItem,
    required this.kodeItem,
    required this.namaItem,
    required this.qty,
    this.satuan = 'pcs',
    this.hargaModal = 0,
    required this.hargaJual,
    this.hargaFleksibel = false,
  });

  int get subtotal => hargaJual * qty;
  int get totalModal => hargaModal * qty;
  int get laba => subtotal - totalModal;

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      if (laporanId != null) 'transaksi_id': laporanId,
      'tipe_item': tipeItem,
      'kode_item': kodeItem,
      'nama_item': namaItem,
      'qty': qty,
      'satuan': satuan,
      'harga_modal': hargaModal,
      'harga_jual': hargaJual,
      'harga_fleksibel': hargaFleksibel ? 1 : 0,
    };
  }

  factory DetailLaporanModel.fromMap(Map<String, dynamic> map) {
    return DetailLaporanModel(
      id: map['id'] as int?,
      laporanId: map['transaksi_id'] as int?,
      tipeItem: map['tipe_item'] as String? ?? 'produk',
      kodeItem: map['kode_item'] as String? ?? '',
      namaItem: map['nama_item'] as String? ?? '',
      qty: (map['qty'] as num?)?.toInt() ?? 1,
      satuan: map['satuan'] as String? ?? 'pcs',
      hargaModal: (map['harga_modal'] as num?)?.toInt() ?? 0,
      hargaJual: (map['harga_jual'] as num?)?.toInt() ?? 0,
      hargaFleksibel: ((map['harga_fleksibel'] as num?)?.toInt() ?? 0) == 1,
    );
  }
}

class LaporanModel {
  final int? id;
  final String noNota;
  final DateTime tanggal;
  final String namaKasir;
  final String namaPelanggan;
  final String metodeBayar;
  final int totalModal;
  final int totalBayar;
  final int uangDiterima;
  final int kembalian;
  final String catatan;
  final List<DetailLaporanModel> items;

  LaporanModel({
    this.id,
    required this.noNota,
    required this.tanggal,
    required this.namaKasir,
    this.namaPelanggan = 'Pelanggan Umum',
    this.metodeBayar = 'Tunai',
    required this.totalModal,
    required this.totalBayar,
    required this.uangDiterima,
    required this.kembalian,
    this.catatan = '',
    this.items = const [],
  });

  int get labaBersih => totalBayar - totalModal;

  int get komponenJasa => items
      .where((e) => e.tipeItem == 'jasa')
      .fold<int>(0, (sum, e) => sum + e.subtotal);

  int get komponenBarang => items
      .where((e) => e.tipeItem != 'jasa')
      .fold<int>(0, (sum, e) => sum + e.subtotal);

  bool get memilikiJasaCustomAtauCatatan =>
      catatan.trim().isNotEmpty || items.any((e) => e.hargaFleksibel);

  String get ringkasanItemText {
    if (items.isEmpty) return '-';
    return items.map((e) {
      if (e.tipeItem == 'jasa') {
        if (e.hargaFleksibel) {
          return '${e.namaItem} — ${e.qty} ${e.satuan} x Rp ${_formatAngka(e.hargaJual)}';
        }
        return '${e.namaItem} (Tarif Tetap)';
      }
      return e.qty > 1 ? '${e.namaItem} (${e.qty}x)' : e.namaItem;
    }).join(' + ');
  }

  static String _formatAngka(int angka) {
    final str = angka.toString();
    final buffer = StringBuffer();
    for (int i = 0; i < str.length; i++) {
      if (i > 0 && (str.length - i) % 3 == 0) buffer.write('.');
      buffer.write(str[i]);
    }
    return buffer.toString();
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'no_nota': noNota,
      'tanggal': tanggal.toIso8601String(),
      'nama_kasir': namaKasir,
      'nama_pelanggan': namaPelanggan,
      'metode_bayar': metodeBayar,
      'total_modal': totalModal,
      'total_bayar': totalBayar,
      'uang_diterima': uangDiterima,
      'kembalian': kembalian,
      'catatan': catatan,
    };
  }

  factory LaporanModel.fromMap(
    Map<String, dynamic> map, {
    List<DetailLaporanModel> items = const [],
  }) {
    return LaporanModel(
      id: map['id'] as int?,
      noNota: map['no_nota'] as String? ?? '',
      tanggal: DateTime.tryParse(map['tanggal'] as String? ?? '') ?? DateTime.now(),
      namaKasir: map['nama_kasir'] as String? ?? '-',
      namaPelanggan: map['nama_pelanggan'] as String? ?? 'Pelanggan Umum',
      metodeBayar: map['metode_bayar'] as String? ?? 'Tunai',
      totalModal: (map['total_modal'] as num?)?.toInt() ?? 0,
      totalBayar: (map['total_bayar'] as num?)?.toInt() ?? 0,
      uangDiterima: (map['uang_diterima'] as num?)?.toInt() ?? 0,
      kembalian: (map['kembalian'] as num?)?.toInt() ?? 0,
      catatan: map['catatan'] as String? ?? '',
      items: items,
    );
  }
}