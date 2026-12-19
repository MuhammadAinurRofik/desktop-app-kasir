/// Kamus pusat seluruh kode hak akses (Permission Keys) di aplikasi.
/// Dikelompokkan per modul agar mudah ditampilkan sebagai checklist di UI.
class AppPermissions {
  AppPermissions._();

  // 1. Grup Operasional Kasir (POS)
  static const String aksesKasir = 'akses_kasir';
  static const String lihatRiwayatKasir = 'lihat_riwayat_kasir';
  static const String beriDiskon = 'beri_diskon';

  // 2. Grup Stok Barang, Pembelian, Layanan Jasa & Promo Voucher
  static const String lihatStok = 'lihat_stok';
  static const String kelolaStok = 'kelola_stok';
  static const String kelolaPembelian = 'kelola_pembelian';
  static const String lihatHargaModal = 'lihat_harga_modal';
  static const String kelolaDiskon = 'kelola_diskon';

  // 3. Grup Laporan, Pengeluaran & Keuangan
  static const String lihatDashboard = 'lihat_dashboard';
  static const String lihatLaporan = 'lihat_laporan';
  static const String prosesRefund = 'proses_refund';
  static const String kelolaPengeluaran = 'kelola_pengeluaran';
  static const String exportLaporan = 'export_laporan';

  // 4. Grup Sistem, Pengguna & Pengaturan
  static const String kelolaPengguna = 'kelola_pengguna';
  static const String pengaturanToko = 'pengaturan_toko';

  /// Daftar lengkap izin bawaan (untuk role Owner / Super Admin)
  static const List<String> semuaIzin = [
    aksesKasir,
    lihatRiwayatKasir,
    beriDiskon,
    lihatStok,
    kelolaStok,
    kelolaPembelian,
    lihatHargaModal,
    kelolaDiskon,
    lihatDashboard,
    lihatLaporan,
    prosesRefund,
    kelolaPengeluaran,
    exportLaporan,
    kelolaPengguna,
    pengaturanToko,
  ];

  /// Daftar izin standar bawaan untuk role Kasir
  static const List<String> defaultIzinKasir = [
    aksesKasir,
    lihatRiwayatKasir,
    beriDiskon,
  ];

  /// Daftar izin standar bawaan untuk contoh role Admin Gudang
  static const List<String> defaultIzinGudang = [
    lihatDashboard,
    lihatStok,
    kelolaStok,
    kelolaPembelian,
  ];

  /// Struktur grup untuk merender pilihan checklist di halaman Pengaturan Role
  static const List<PermissionGroup> daftarGrupIzin = [
    PermissionGroup(
      judulGrup: 'Operasional Kasir (POS)',
      deskripsiGrup:
          'Akses layar transaksi penjualan, riwayat nota, dan penggunaan voucher di kasir',
      items: [
        PermissionItem(
          kode: aksesKasir,
          nama: 'Buka Layar Kasir (POS)',
          keterangan:
              'Mencatat transaksi penjualan produk maupun layanan jasa',
        ),
        PermissionItem(
          kode: lihatRiwayatKasir,
          nama: 'Lihat & Cetak Ulang Riwayat Nota',
          keterangan:
              'Melihat daftar transaksi kasir dan mencetak ulang struk',
        ),
        PermissionItem(
          kode: beriDiskon,
          nama: 'Gunakan Voucher Diskon di Kasir',
          keterangan:
              'Memilih dan menerapkan voucher promo aktif saat proses pembayaran',
        ),
      ],
    ),
    PermissionGroup(
      judulGrup: 'Inventaris Stok, Pembelian, Jasa & Voucher',
      deskripsiGrup:
          'Akses katalog barang, kulakan/supplier, layanan jasa, harga modal, serta promo voucher',
      items: [
        PermissionItem(
          kode: lihatStok,
          nama: 'Lihat Daftar Stok & Jasa',
          keterangan:
              'Melihat daftar barang, sisa stok, dan tarif layanan jasa',
        ),
        PermissionItem(
          kode: kelolaStok,
          nama: 'Tambah, Edit & Hapus Stok / Jasa',
          keterangan:
              'Mengubah data barang, menambah stok masuk, dan mengatur layanan jasa',
        ),
        PermissionItem(
          kode: kelolaPembelian,
          nama: 'Pembelian Stok (Kulakan) & Data Supplier',
          keterangan:
              'Mencatat belanja barang dagang maupun bahan baku dapur serta mengelola daftar supplier',
        ),
        PermissionItem(
          kode: lihatHargaModal,
          nama: 'Lihat Harga Modal & Margin Laba',
          keterangan:
              'Menampilkan informasi sensitif harga beli/modal per item',
        ),
        PermissionItem(
          kode: kelolaDiskon,
          nama: 'Kelola Master Diskon & Voucher',
          keterangan:
              'Membuka menu Diskon & Voucher untuk membuat, mengedit, atau menghapus promo',
        ),
      ],
    ),
    PermissionGroup(
      judulGrup: 'Dashboard, Laporan & Pengeluaran',
      deskripsiGrup:
          'Akses ringkasan performa usaha, omzet, refund transaksi, pencatatan pengeluaran/stok terbuang, dan ekspor data',
      items: [
        PermissionItem(
          kode: lihatDashboard,
          nama: 'Lihat Ringkasan Dashboard',
          keterangan:
              'Melihat statistik ringkasan penjualan dan peringatan stok menipis',
        ),
        PermissionItem(
          kode: lihatLaporan,
          nama: 'Lihat Laporan Transaksi & Laba',
          keterangan:
              'Membuka riwayat lengkap transaksi dan analisis keuntungan usaha',
        ),
        PermissionItem(
          kode: prosesRefund,
          nama: 'Proses Refund & Retur Transaksi',
          keterangan:
              'Mengizinkan pengembalian barang atau uang pelanggan pada detail nota transaksi',
        ),
        PermissionItem(
          kode: kelolaPengeluaran,
          nama: 'Catat Pengeluaran & Stok Terbuang',
          keterangan:
              'Membuka menu Pengeluaran & Stok Keluar untuk mencatat biaya operasional dan barang rusak/kedaluwarsa',
        ),
        PermissionItem(
          kode: exportLaporan,
          nama: 'Ekspor Laporan (Excel / PDF)',
          keterangan: 'Mengunduh file rekapitulasi laporan keuangan',
        ),
      ],
    ),
    PermissionGroup(
      judulGrup: 'Pengguna & Pengaturan Sistem',
      deskripsiGrup:
          'Kontrol penuh terhadap akun karyawan, role, profil toko, dan sinkronisasi',
      items: [
        PermissionItem(
          kode: kelolaPengguna,
          nama: 'Kelola Pengguna & Hak Akses Role',
          keterangan:
              'Menambah akun karyawan serta membuat atau mengubah aturan role',
        ),
        PermissionItem(
          kode: pengaturanToko,
          nama: 'Pengaturan Profil Toko & Sinkronisasi',
          keterangan:
              'Mengubah nama/logo usaha dan koneksi webhook Google Sheets',
        ),
      ],
    ),
  ];
}

class PermissionGroup {
  final String judulGrup;
  final String deskripsiGrup;
  final List<PermissionItem> items;

  const PermissionGroup({
    required this.judulGrup,
    required this.deskripsiGrup,
    required this.items,
  });
}

class PermissionItem {
  final String kode;
  final String nama;
  final String keterangan;

  const PermissionItem({
    required this.kode,
    required this.nama,
    required this.keterangan,
  });
}

/// Model utama untuk Role & daftar hak aksesnya
class RoleModel {
  final int? id;
  final String namaRole;
  final String deskripsi;
  final List<String> hakAkses;
  final bool isSystemRole; // true untuk 'Owner' & 'Kasir' agar tidak bisa dihapus

  RoleModel({
    this.id,
    required this.namaRole,
    this.deskripsi = '',
    required this.hakAkses,
    this.isSystemRole = false,
  });

  /// Cek apakah role ini memiliki kode izin tertentu.
  /// Role 'Owner' selalu memiliki seluruh akses secara otomatis.
  bool punyaAkses(String kodeIzin) {
    if (namaRole.trim().toLowerCase() == 'owner') return true;
    return hakAkses.contains(kodeIzin);
  }

  /// Konversi list hak akses menjadi String dipisah koma untuk disimpan di SQLite / Sheets
  String get hakAksesString => hakAkses.join(',');

  factory RoleModel.fromMap(Map<String, dynamic> map) {
    final rawAkses =
        (map['hak_akses'] ?? map['hakAkses'] ?? '').toString().trim();
    final listAkses = rawAkses.isEmpty
        ? <String>[]
        : rawAkses
            .split(',')
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList();

    final sysVal = map['is_system'] ?? map['isSystemRole'] ?? 0;
    final isSystem = sysVal == 1 ||
        sysVal == true ||
        sysVal.toString() == '1' ||
        sysVal.toString().toLowerCase() == 'true';

    return RoleModel(
      id: map['id'] is int ? map['id'] as int : int.tryParse('${map['id']}'),
      namaRole: (map['nama_role'] ?? map['namaRole'] ?? '').toString().trim(),
      deskripsi: (map['deskripsi'] ?? '').toString().trim(),
      hakAkses: listAkses,
      isSystemRole: isSystem,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'nama_role': namaRole.trim(),
      'deskripsi': deskripsi.trim(),
      'hak_akses': hakAksesString,
      'is_system': isSystemRole ? 1 : 0,
    };
  }

  RoleModel copyWith({
    int? id,
    String? namaRole,
    String? deskripsi,
    List<String>? hakAkses,
    bool? isSystemRole,
  }) {
    return RoleModel(
      id: id ?? this.id,
      namaRole: namaRole ?? this.namaRole,
      deskripsi: deskripsi ?? this.deskripsi,
      hakAkses: hakAkses ?? List<String>.from(this.hakAkses),
      isSystemRole: isSystemRole ?? this.isSystemRole,
    );
  }
}