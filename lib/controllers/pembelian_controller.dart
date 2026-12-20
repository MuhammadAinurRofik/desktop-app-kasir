import 'package:sqflite/sqflite.dart';
import '../models/pembelian_model.dart';
import '../models/stok_model.dart';
import '../services/database_service.dart';
import '../services/sheets_sync_service.dart';
import 'resep_controller.dart';

class PembelianController {
  final DatabaseService _dbService = DatabaseService.instance;
  final ResepController _resepController = ResepController();

  Future<void> pastikanTabelAda(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS supplier (
        id TEXT PRIMARY KEY,
        nama TEXT NOT NULL,
        telepon TEXT,
        alamat TEXT,
        kategori_pemasok TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS pembelian_stok (
        id TEXT PRIMARY KEY,
        tanggal TEXT NOT NULL,
        supplier_id TEXT,
        nama_supplier TEXT NOT NULL,
        metode_bayar TEXT NOT NULL,
        catatan TEXT,
        total_belanja INTEGER NOT NULL,
        dicatat_oleh TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS detail_pembelian_stok (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        pembelian_id TEXT NOT NULL,
        tipe_item TEXT NOT NULL,
        kode_item TEXT NOT NULL,
        nama_item TEXT NOT NULL,
        satuan TEXT NOT NULL,
        qty INTEGER NOT NULL,
        harga_beli_satuan INTEGER NOT NULL
      )
    ''');
  }

  // =========================================================================
  // A. MANAJEMEN SUPPLIER
  // =========================================================================
  Future<List<SupplierModel>> ambilSemuaSupplier() async {
    final db = await _dbService.database;
    await pastikanTabelAda(db);
    final rows = await db.query('supplier', orderBy: 'nama ASC');
    return rows.map((e) => SupplierModel.fromMap(e)).toList();
  }

  Future<void> simpanSupplier(
    SupplierModel supplier, {
    bool syncKeCloud = true,
  }) async {
    final db = await _dbService.database;
    await pastikanTabelAda(db);
    await db.insert(
      'supplier',
      supplier.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    if (syncKeCloud) {
      SheetsSyncService.instance.jadwalkanSyncSupplier();
    }
  }

  Future<void> hapusSupplier(String id) async {
    final db = await _dbService.database;
    await pastikanTabelAda(db);
    await db.delete('supplier', where: 'id = ?', whereArgs: [id]);
    SheetsSyncService.instance.jadwalkanSyncSupplier(allowEmpty: true);
  }

  // =========================================================================
  // B. MANAJEMEN PEMBELIAN / KULAKAN STOK & BAHAN BAKU
  // =========================================================================
  Future<List<PembelianModel>> ambilSemuaPembelian() async {
    final db = await _dbService.database;
    await pastikanTabelAda(db);

    final headerRows = await db.query(
      'pembelian_stok',
      orderBy: 'tanggal DESC',
    );
    final detailRows = await db.query('detail_pembelian_stok');

    final Map<String, List<DetailPembelianModel>> mapDetail = {};
    for (final d in detailRows) {
      final item = DetailPembelianModel.fromMap(d);
      mapDetail.putIfAbsent(item.pembelianId, () => []).add(item);
    }

    return headerRows.map((h) {
      final id = h['id']?.toString() ?? '';
      return PembelianModel.fromMap(
        h,
        items: mapDetail[id] ?? const [],
      );
    }).toList();
  }

  Future<List<StokModel>> ambilDaftarProdukJual() async {
    return await _dbService.getAllStok();
  }

  /// Menyimpan nota pembelian baru.
  /// - Item 'produk_jual' menambah stok katalog & memperbarui harga modal jika [updateHargaModal] == true.
  /// - Item 'bahan_baku' otomatis mengisi saldo Gudang Bahan Baku (BOM) jika Jenis Usaha adalah Kuliner/Kafe/F&B.
  Future<String?> simpanPembelianBaru({
    required PembelianModel pembelian,
    bool updateHargaModal = true,
    bool syncKeCloud = true,
  }) async {
    if (pembelian.items.isEmpty) {
      return 'Daftar barang/bahan yang dibeli masih kosong.';
    }

    final db = await _dbService.database;
    await pastikanTabelAda(db);

    final semuaStok = await _dbService.getAllStok();
    final mapStokByKode = {for (var s in semuaStok) s.kode: s};
    final isKuliner = await _resepController.isModeKulinerAktif();
    bool adaPerubahanStokJual = false;

    // 1. Update sisa stok produk jual & saldo gudang bahan baku
    for (final item in pembelian.items) {
      if (item.isProdukJual && item.kodeItem.isNotEmpty) {
        final produk = mapStokByKode[item.kodeItem];
        if (produk != null && produk.id != null) {
          final stokBaru = produk.stok + item.qty;
          final modalBaru =
              (updateHargaModal && item.hargaBeliSatuan > 0)
                  ? item.hargaBeliSatuan
                  : produk.modal;

          await _dbService.updateProdukLengkap(
            StokModel(
              id: produk.id,
              kode: produk.kode,
              nama: produk.nama,
              kategori: produk.kategori,
              satuan: produk.satuan,
              rak: produk.rak,
              modal: modalBaru,
              jual: produk.jual,
              stok: stokBaru,
              minStok: produk.minStok,
              gambar: produk.gambar,
            ),
          );
          adaPerubahanStokJual = true;
        }
      } else if (!item.isProdukJual && isKuliner) {
        await _resepController.tambahStokDariPembelian(
          namaBahan: item.namaItem,
          satuanBeli: item.satuan,
          qtyBeli: item.qty,
          hargaBeliSatuan: item.hargaBeliSatuan,
        );
      }
    }

    // 2. Simpan header & rincian pembelian
    await db.insert(
      'pembelian_stok',
      pembelian.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );

    await db.delete(
      'detail_pembelian_stok',
      where: 'pembelian_id = ?',
      whereArgs: [pembelian.id],
    );

    for (final item in pembelian.items) {
      await db.insert(
        'detail_pembelian_stok',
        DetailPembelianModel(
          pembelianId: pembelian.id,
          tipeItem: item.tipeItem,
          kodeItem: item.kodeItem,
          namaItem: item.namaItem,
          satuan: item.satuan,
          qty: item.qty,
          hargaBeliSatuan: item.hargaBeliSatuan,
        ).toMap(),
      );
    }

    if (syncKeCloud) {
      if (adaPerubahanStokJual) {
        SheetsSyncService.instance.jadwalkanSyncStok();
      }
      SheetsSyncService.instance.jadwalkanSyncPembelian();
    }

    return null;
  }

  /// Menghapus nota pembelian (otomatis menarik kembali stok produk jual & saldo bahan baku)
  Future<void> hapusPembelian(PembelianModel pembelian) async {
    final db = await _dbService.database;
    await pastikanTabelAda(db);

    final semuaStok = await _dbService.getAllStok();
    final mapStokByKode = {for (var s in semuaStok) s.kode: s};
    final isKuliner = await _resepController.isModeKulinerAktif();
    bool adaPerubahanStokJual = false;
    bool adaPerubahanBahanBaku = false;

    for (final item in pembelian.items) {
      if (item.isProdukJual && item.kodeItem.isNotEmpty) {
        final produk = mapStokByKode[item.kodeItem];
        if (produk != null && produk.id != null) {
          final stokTerkoreksi = (produk.stok - item.qty).clamp(0, 999999);
          await _dbService.updateProdukLengkap(
            StokModel(
              id: produk.id,
              kode: produk.kode,
              nama: produk.nama,
              kategori: produk.kategori,
              satuan: produk.satuan,
              rak: produk.rak,
              modal: produk.modal,
              jual: produk.jual,
              stok: stokTerkoreksi,
              minStok: produk.minStok,
              gambar: produk.gambar,
            ),
          );
          adaPerubahanStokJual = true;
        }
      } else if (!item.isProdukJual && isKuliner) {
        await _resepController.pastikanTabelAda(db);
        final konv = _resepController.konversiSatuanBeli(item.satuan);
        final pengurangan = item.qty * konv.faktorKali;
        final existing = await db.query(
          'bahan_baku',
          where: 'LOWER(nama) = ?',
          whereArgs: [item.namaItem.trim().toLowerCase()],
          limit: 1,
        );
        if (existing.isNotEmpty) {
          final stokLama =
              (existing.first['stok_tersedia'] as num?)?.toDouble() ?? 0.0;
          final stokBaru =
              (stokLama - pengurangan).clamp(0.0, double.infinity);
          await db.update(
            'bahan_baku',
            {'stok_tersedia': stokBaru},
            where: 'id = ?',
            whereArgs: [existing.first['id']],
          );
          adaPerubahanBahanBaku = true;
        }
      }
    }

    await db.delete(
      'detail_pembelian_stok',
      where: 'pembelian_id = ?',
      whereArgs: [pembelian.id],
    );
    await db.delete(
      'pembelian_stok',
      where: 'id = ?',
      whereArgs: [pembelian.id],
    );

    if (adaPerubahanStokJual) {
      SheetsSyncService.instance.jadwalkanSyncStok();
    }
    if (adaPerubahanBahanBaku) {
      SheetsSyncService.instance.jadwalkanSyncBahanBaku();
    }
    SheetsSyncService.instance.jadwalkanSyncPembelian(allowEmpty: true);
  }
}