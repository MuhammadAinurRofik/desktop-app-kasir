class DiskonModel {
  final String id;
  final String kodeVoucher;
  final String namaPromo;
  final String tipePotongan; // 'nominal' atau 'persen'
  final int nilaiPotongan; // misal 10000 (Rp) atau 15 (%)
  final int minBelanja; // minimal transaksi agar promo bisa dipakai
  final int maksPotongan; // batas maksimal Rp jika tipe == 'persen' (0 = tanpa batas)
  final DateTime tanggalMulai;
  final DateTime tanggalSelesai;
  final bool aktif;

  DiskonModel({
    required this.id,
    required this.kodeVoucher,
    required this.namaPromo,
    required this.tipePotongan,
    required this.nilaiPotongan,
    this.minBelanja = 0,
    this.maksPotongan = 0,
    required this.tanggalMulai,
    required this.tanggalSelesai,
    this.aktif = true,
  });

  /// Mengecek apakah promo sedang berlaku pada waktu tertentu (default: sekarang)
  bool isSedangBerlaku([DateTime? waktu]) {
    if (!aktif) return false;
    final cek = waktu ?? DateTime.now();
    return !cek.isBefore(tanggalMulai) && !cek.isAfter(tanggalSelesai);
  }

  /// Status teks untuk tampilan Admin
  String statusLabel([DateTime? waktu]) {
    final cek = waktu ?? DateTime.now();
    if (!aktif) return 'Nonaktif';
    if (cek.isBefore(tanggalMulai)) return 'Terjadwal';
    if (cek.isAfter(tanggalSelesai)) return 'Kedaluwarsa';
    return 'Aktif Berjalan';
  }

  /// Menghitung nominal potongan rupiah berdasarkan subtotal belanja
  int hitungPotongan(int subtotal) {
    if (subtotal < minBelanja) return 0;
    if (tipePotongan == 'persen') {
      int pot = ((subtotal * nilaiPotongan) / 100).round();
      if (maksPotongan > 0 && pot > maksPotongan) {
        pot = maksPotongan;
      }
      return pot.clamp(0, subtotal);
    }
    return nilaiPotongan.clamp(0, subtotal);
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'kode_voucher': kodeVoucher,
      'nama_promo': namaPromo,
      'tipe_potongan': tipePotongan,
      'nilai_potongan': nilaiPotongan,
      'min_belanja': minBelanja,
      'maks_potongan': maksPotongan,
      'tanggal_mulai': tanggalMulai.toIso8601String(),
      'tanggal_selesai': tanggalSelesai.toIso8601String(),
      'aktif': aktif ? 1 : 0,
    };
  }

  factory DiskonModel.fromMap(Map<String, dynamic> map) {
    return DiskonModel(
      id: map['id']?.toString() ?? '',
      kodeVoucher: map['kode_voucher']?.toString() ?? '',
      namaPromo: map['nama_promo']?.toString() ?? '',
      tipePotongan: map['tipe_potongan']?.toString() ?? 'nominal',
      nilaiPotongan: int.tryParse(map['nilai_potongan']?.toString() ?? '0') ?? 0,
      minBelanja: int.tryParse(map['min_belanja']?.toString() ?? '0') ?? 0,
      maksPotongan: int.tryParse(map['maks_potongan']?.toString() ?? '0') ?? 0,
      tanggalMulai: DateTime.tryParse(map['tanggal_mulai']?.toString() ?? '') ??
          DateTime.now(),
      tanggalSelesai:
          DateTime.tryParse(map['tanggal_selesai']?.toString() ?? '') ??
              DateTime.now().add(const Duration(days: 7)),
      aktif: (map['aktif'] == 1 || map['aktif'] == true),
    );
  }
}