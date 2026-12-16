class SupplierModel {
  final String id;
  final String nama;
  final String telepon;
  final String alamat;
  final String kategoriPemasok; // Misal: 'Sembako & Bahan Baku', 'Sparepart & Oli', 'Kemasan & Umum'

  SupplierModel({
    required this.id,
    required this.nama,
    this.telepon = '',
    this.alamat = '',
    this.kategoriPemasok = 'Umum',
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'nama': nama,
      'telepon': telepon,
      'alamat': alamat,
      'kategori_pemasok': kategoriPemasok,
    };
  }

  factory SupplierModel.fromMap(Map<String, dynamic> map) {
    return SupplierModel(
      id: map['id']?.toString() ?? '',
      nama: map['nama']?.toString() ?? '',
      telepon: map['telepon']?.toString() ?? '',
      alamat: map['alamat']?.toString() ?? '',
      kategoriPemasok: map['kategori_pemasok']?.toString() ?? 'Umum',
    );
  }
}

class DetailPembelianModel {
  final int? id;
  final String pembelianId;
  final String tipeItem; // 'produk_jual' atau 'bahan_baku'
  final String kodeItem; // Kode produk dari StokModel, atau 'BHN-...' untuk bahan baku
  final String namaItem;
  final String satuan;
  final int qty;
  final int hargaBeliSatuan;

  DetailPembelianModel({
    this.id,
    required this.pembelianId,
    required this.tipeItem,
    required this.kodeItem,
    required this.namaItem,
    required this.satuan,
    required this.qty,
    required this.hargaBeliSatuan,
  });

  bool get isProdukJual => tipeItem == 'produk_jual';
  int get subtotal => qty * hargaBeliSatuan;

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'pembelian_id': pembelianId,
      'tipe_item': tipeItem,
      'kode_item': kodeItem,
      'nama_item': namaItem,
      'satuan': satuan,
      'qty': qty,
      'harga_beli_satuan': hargaBeliSatuan,
    };
  }

  factory DetailPembelianModel.fromMap(Map<String, dynamic> map) {
    return DetailPembelianModel(
      id: map['id'] is int ? map['id'] as int : int.tryParse('${map['id']}'),
      pembelianId: map['pembelian_id']?.toString() ?? '',
      tipeItem: map['tipe_item']?.toString() ?? 'produk_jual',
      kodeItem: map['kode_item']?.toString() ?? '',
      namaItem: map['nama_item']?.toString() ?? '',
      satuan: map['satuan']?.toString() ?? 'pcs',
      qty: int.tryParse('${map['qty']}') ?? 0,
      hargaBeliSatuan: int.tryParse('${map['harga_beli_satuan']}') ?? 0,
    );
  }
}

class PembelianModel {
  final String id; // Contoh: PO-20261216-001
  final DateTime tanggal;
  final String supplierId;
  final String namaSupplier;
  final String metodeBayar; // 'Tunai', 'Transfer', 'Tempo / Hutang'
  final String catatan;
  final int totalBelanja;
  final String dicatatOleh;
  final List<DetailPembelianModel> items;

  PembelianModel({
    required this.id,
    required this.tanggal,
    this.supplierId = '',
    required this.namaSupplier,
    this.metodeBayar = 'Tunai',
    this.catatan = '',
    required this.totalBelanja,
    required this.dicatatOleh,
    this.items = const [],
  });

  String get ringkasanItemText {
    if (items.isEmpty) return '-';
    return items
        .map((i) => '${i.namaItem} (${i.qty} ${i.satuan})')
        .join(', ');
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'tanggal': tanggal.toIso8601String(),
      'supplier_id': supplierId,
      'nama_supplier': namaSupplier,
      'metode_bayar': metodeBayar,
      'catatan': catatan,
      'total_belanja': totalBelanja,
      'dicatat_oleh': dicatatOleh,
    };
  }

  factory PembelianModel.fromMap(
    Map<String, dynamic> map, {
    List<DetailPembelianModel> items = const [],
  }) {
    return PembelianModel(
      id: map['id']?.toString() ?? '',
      tanggal: DateTime.tryParse(map['tanggal']?.toString() ?? '') ??
          DateTime.now(),
      supplierId: map['supplier_id']?.toString() ?? '',
      namaSupplier: map['nama_supplier']?.toString() ?? 'Belanja Umum / Pasar',
      metodeBayar: map['metode_bayar']?.toString() ?? 'Tunai',
      catatan: map['catatan']?.toString() ?? '',
      totalBelanja: int.tryParse('${map['total_belanja']}') ?? 0,
      dicatatOleh: map['dicatat_oleh']?.toString() ?? 'Admin',
      items: items,
    );
  }
}