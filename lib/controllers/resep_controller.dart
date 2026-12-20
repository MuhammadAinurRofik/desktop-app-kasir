import 'dart:async';
import 'package:sqflite/sqflite.dart';
import '../models/resep_model.dart';
import '../services/database_service.dart';
import '../services/sheets_sync_service.dart';

class ResepController {
  final DatabaseService _dbService = DatabaseService.instance;

  /// Mengecek apakah Jenis Usaha di Pengaturan Toko adalah Kuliner / Kafe / F&B
  Future<bool> isModeKulinerAktif() async {
    final toko = await _dbService.getPengaturanToko();
    final jenis = toko.jenisUsaha.toLowerCase();
    return jenis.contains('kuliner') ||
        jenis.contains('kafe') ||
        jenis.contains('cafe') ||
        jenis.contains('resto') ||
        jenis.contains('warung makan') ||
        jenis.contains('warung kopi') ||
        jenis.contains('makanan') ||
        jenis.contains('minuman') ||
        jenis.contains('f&b') ||
        jenis.contains('bakery') ||
        jenis.contains('katering');
  }

  Future<void> pastikanTabelAda(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS bahan_baku (
        id TEXT PRIMARY KEY,
        nama TEXT NOT NULL,
        satuan_terkecil TEXT NOT NULL,
        stok_tersedia REAL NOT NULL DEFAULT 0,
        min_stok REAL NOT NULL DEFAULT 0,
        harga_per_satuan REAL NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS resep_produk (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        kode_produk TEXT NOT NULL,
        bahan_baku_id TEXT NOT NULL,
        takaran_per_porsi REAL NOT NULL
      )
    ''');
  }

  // =========================================================================
  // 1. KONVERSI SATUAN BELI SUPPLIER -> SATUAN TAKAR GUDANG (gram / ml / pcs)
  // =========================================================================
  ({String satuanTerkecil, double faktorKali}) konversiSatuanBeli(
    String satuanBeli,
  ) {
    final s = satuanBeli.trim().toLowerCase();
    if (s == 'kg' || s == 'kilogram') {
      return (satuanTerkecil: 'gram', faktorKali: 1000.0);
    }
    if (s == 'ons') {
      return (satuanTerkecil: 'gram', faktorKali: 100.0);
    }
    if (s == 'liter' || s == 'ltr' || s == 'l') {
      return (satuanTerkecil: 'ml', faktorKali: 1000.0);
    }
    if (s == 'lusin') {
      return (satuanTerkecil: 'pcs', faktorKali: 12.0);
    }
    if (s == 'kodi') {
      return (satuanTerkecil: 'pcs', faktorKali: 20.0);
    }
    return (
      satuanTerkecil: satuanBeli.trim().isEmpty ? 'pcs' : satuanBeli.trim(),
      faktorKali: 1.0,
    );
  }

  // =========================================================================
  // 2. MANAJEMEN GUDANG BAHAN BAKU
  // =========================================================================
  Future<List<BahanBakuModel>> ambilSemuaBahanBaku() async {
    final db = await _dbService.database;
    await pastikanTabelAda(db);
    final rows = await db.query('bahan_baku', orderBy: 'nama ASC');
    return rows.map((e) => BahanBakuModel.fromMap(e)).toList();
  }

  Future<void> simpanBahanBaku(
    BahanBakuModel bahan, {
    bool syncKeCloud = true,
  }) async {
    final db = await _dbService.database;
    await pastikanTabelAda(db);
    await db.insert(
      'bahan_baku',
      bahan.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    if (syncKeCloud) {
      SheetsSyncService.instance.jadwalkanSyncBahanBaku();
    }
  }

  Future<void> hapusBahanBaku(String id, {bool syncKeCloud = true}) async {
    final db = await _dbService.database;
    await pastikanTabelAda(db);
    await db.delete('resep_produk', where: 'bahan_baku_id = ?', whereArgs: [id]);
    await db.delete('bahan_baku', where: 'id = ?', whereArgs: [id]);
    if (syncKeCloud) {
      SheetsSyncService.instance.jadwalkanSyncBahanBaku(allowEmpty: true);
      SheetsSyncService.instance.jadwalkanSyncResepBom(allowEmpty: true);
    }
  }

  /// Otomatis menambah saldo gudang bahan baku saat mencatat nota pembelian supplier.
  /// Jika bahan sudah ada (berdasarkan nama), hanya stok gramnya yang bertambah.
  Future<void> tambahStokDariPembelian({
    required String namaBahan,
    required String satuanBeli,
    required int qtyBeli,
    required int hargaBeliSatuan,
    bool syncKeCloud = true,
  }) async {
    if (namaBahan.trim().isEmpty || qtyBeli <= 0) return;
    final db = await _dbService.database;
    await pastikanTabelAda(db);

    final konv = konversiSatuanBeli(satuanBeli);
    final tambahanStok = qtyBeli * konv.faktorKali;
    final hargaPerUnitTerkecil =
        konv.faktorKali > 0 ? (hargaBeliSatuan / konv.faktorKali) : 0.0;

    final existing = await db.query(
      'bahan_baku',
      where: 'LOWER(nama) = ?',
      whereArgs: [namaBahan.trim().toLowerCase()],
      limit: 1,
    );

    if (existing.isNotEmpty) {
      final lama = BahanBakuModel.fromMap(existing.first);
      final stokBaru = lama.stokTersedia + tambahanStok;
      final hargaBaru = hargaPerUnitTerkecil > 0
          ? hargaPerUnitTerkecil
          : lama.hargaPerSatuan;

      await db.update(
        'bahan_baku',
        {
          'stok_tersedia': stokBaru,
          'harga_per_satuan': hargaBaru,
        },
        where: 'id = ?',
        whereArgs: [lama.id],
      );
    } else {
      final idBaru = 'BHN-${DateTime.now().microsecondsSinceEpoch}';
      await db.insert('bahan_baku', {
        'id': idBaru,
        'nama': namaBahan.trim(),
        'satuan_terkecil': konv.satuanTerkecil,
        'stok_tersedia': tambahanStok,
        'min_stok': konv.faktorKali >= 1000 ? 500.0 : 5.0,
        'harga_per_satuan': hargaPerUnitTerkecil,
      });
    }

    if (syncKeCloud) {
      SheetsSyncService.instance.jadwalkanSyncBahanBaku();
    }
  }

  // =========================================================================
  // 3. MANAJEMEN RESEP / BOM PER MENU PRODUK
  // =========================================================================
  Future<void> simpanResepProduk({
    required String kodeProduk,
    required List<KomposisiResepModel> daftarBahan,
    bool syncKeCloud = true,
  }) async {
    final db = await _dbService.database;
    await pastikanTabelAda(db);

    await db.delete(
      'resep_produk',
      where: 'kode_produk = ?',
      whereArgs: [kodeProduk],
    );

    for (final item in daftarBahan) {
      if (item.takaranPerPorsi <= 0) continue;
      await db.insert('resep_produk', {
        'kode_produk': kodeProduk,
        'bahan_baku_id': item.bahanBakuId,
        'takaran_per_porsi': item.takaranPerPorsi,
      });
    }

    if (syncKeCloud) {
      SheetsSyncService.instance.jadwalkanSyncResepBom(allowEmpty: true);
    }
  }

  Future<RingkasanBomProduk> hitungRingkasanBomProduk(
    String kodeProduk,
  ) async {
    final db = await _dbService.database;
    await pastikanTabelAda(db);

    final resepRows = await db.query(
      'resep_produk',
      where: 'kode_produk = ?',
      whereArgs: [kodeProduk],
    );

    if (resepRows.isEmpty) {
      return RingkasanBomProduk(
        kodeProduk: kodeProduk,
        punyaResep: false,
        hppOtomatis: 0,
        porsiSiapJual: 0,
        komposisi: const [],
      );
    }

    final bahanRows = await db.query('bahan_baku');
    final mapBahan = {
      for (final b in bahanRows)
        (b['id']?.toString() ?? ''): BahanBakuModel.fromMap(b)
    };

    final List<KomposisiResepModel> komposisi = [];
    double totalHpp = 0.0;
    int? minPorsi;
    String? bahanPembatas;

    for (final r in resepRows) {
      final bahanId = r['bahan_baku_id']?.toString() ?? '';
      final takaran = (r['takaran_per_porsi'] as num?)?.toDouble() ?? 0.0;
      final bahan = mapBahan[bahanId];
      if (bahan == null || takaran <= 0) continue;

      final komp = KomposisiResepModel(
        id: r['id'] as int?,
        kodeProduk: kodeProduk,
        bahanBakuId: bahan.id,
        namaBahan: bahan.nama,
        satuanTerkecil: bahan.satuanTerkecil,
        takaranPerPorsi: takaran,
        hargaPerSatuan: bahan.hargaPerSatuan,
        stokTersedia: bahan.stokTersedia,
      );

      komposisi.add(komp);
      totalHpp += komp.biayaBahanPerPorsi;

      final sanggup = komp.maksimalPorsiDariBahanIni;
      if (minPorsi == null || sanggup < minPorsi) {
        minPorsi = sanggup;
        bahanPembatas = bahan.nama;
      }
    }

    return RingkasanBomProduk(
      kodeProduk: kodeProduk,
      punyaResep: komposisi.isNotEmpty,
      hppOtomatis: totalHpp.round(),
      porsiSiapJual: komposisi.isEmpty ? 0 : (minPorsi ?? 0),
      bahanPembatas: bahanPembatas,
      komposisi: komposisi,
    );
  }

  Future ambilSemuaRingkasanBom() async {
    final db = await _dbService.database;
    await pastikanTabelAda(db);

    final resepRows = await db.query('resep_produk');
    final Set<String> semuaKode = resepRows
        .map((e) => e['kode_produk']?.toString() ?? '')
        .where((e) => e.isNotEmpty)
        .toSet();

    final Map<String, RingkasanBomProduk> hasil = {};
    for (final kode in semuaKode) {
      hasil[kode] = await hitungRingkasanBomProduk(kode);
    }
    return hasil;
  }

  /// Otomatis memotong stok bahan baku di gudang saat kasir menjual menu ber-resep.
  Future<void> potongBahanBakuDariPenjualan({
    required String kodeProduk,
    required int qtyTerjual,
    bool syncKeCloud = true,
  }) async {
    if (qtyTerjual <= 0) return;
    final db = await _dbService.database;
    await pastikanTabelAda(db);

    final resepRows = await db.query(
      'resep_produk',
      where: 'kode_produk = ?',
      whereArgs: [kodeProduk],
    );
    if (resepRows.isEmpty) return;

    for (final r in resepRows) {
      final bahanId = r['bahan_baku_id']?.toString() ?? '';
      final takaran = (r['takaran_per_porsi'] as num?)?.toDouble() ?? 0.0;
      if (bahanId.isEmpty || takaran <= 0) continue;

      final pemakaian = takaran * qtyTerjual;
      final bahanRow = await db.query(
        'bahan_baku',
        where: 'id = ?',
        whereArgs: [bahanId],
        limit: 1,
      );
      if (bahanRow.isEmpty) continue;

      final stokLama =
          (bahanRow.first['stok_tersedia'] as num?)?.toDouble() ?? 0.0;
      final stokBaru = (stokLama - pemakaian).clamp(0.0, double.infinity);

      await db.update(
        'bahan_baku',
        {'stok_tersedia': stokBaru},
        where: 'id = ?',
        whereArgs: [bahanId],
      );
    }

    if (syncKeCloud) {
      SheetsSyncService.instance.jadwalkanSyncBahanBaku();
    }
  }

  /// Menarik data bahan baku dari riwayat nota pembelian lama (detail_pembelian_stok)
  /// jika tabel bahan_baku masih kosong (migrasi otomatis untuk data sebelum fitur BOM).
  Future<int> sinkronDariRiwayatPembelianLama() async {
    final db = await _dbService.database;
    await pastikanTabelAda(db);

    final sudahAda = await db.query('bahan_baku', limit: 1);
    if (sudahAda.isNotEmpty) return 0;

    final tabelDetail = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type='table' AND name='detail_pembelian_stok'",
    );
    if (tabelDetail.isEmpty) return 0;

    final rowsLama = await db.query(
      'detail_pembelian_stok',
      where: 'tipe_item != ?',
      whereArgs: ['produk_jual'],
    );
    if (rowsLama.isEmpty) return 0;

    int jumlahItemDipulihkan = 0;
    for (final row in rowsLama) {
      final nama = row['nama_item']?.toString().trim() ?? '';
      final satuan = row['satuan']?.toString().trim() ?? 'pcs';
      final qty = (row['qty'] as num?)?.toInt() ?? 0;
      final harga = (row['harga_beli_satuan'] as num?)?.toInt() ?? 0;
      if (nama.isEmpty || qty <= 0) continue;

      await tambahStokDariPembelian(
        namaBahan: nama,
        satuanBeli: satuan,
        qtyBeli: qty,
        hargaBeliSatuan: harga,
        syncKeCloud: false,
      );
      jumlahItemDipulihkan++;
    }

    if (jumlahItemDipulihkan > 0) {
      SheetsSyncService.instance.jadwalkanSyncBahanBaku();
    }
    return jumlahItemDipulihkan;
  }
}