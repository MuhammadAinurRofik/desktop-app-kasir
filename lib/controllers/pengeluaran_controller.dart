import 'package:sqflite/sqflite.dart';
import '../models/pengeluaran_model.dart';
import '../models/stok_model.dart';
import '../services/database_service.dart';
import '../services/sheets_sync_service.dart';

class PengeluaranController {
  final DatabaseService _dbService = DatabaseService.instance;

  Future<void> pastikanTabelAda(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS pengeluaran_operasional (
        id TEXT PRIMARY KEY,
        tanggal TEXT NOT NULL,
        jenis TEXT NOT NULL,
        kategori TEXT NOT NULL,
        keterangan TEXT NOT NULL,
        kode_produk TEXT,
        nama_produk TEXT,
        qty_produk INTEGER DEFAULT 0,
        nominal INTEGER NOT NULL,
        dicatat_oleh TEXT NOT NULL
      )
    ''');
  }

  Future<List<PengeluaranModel>> ambilSemuaPengeluaran() async {
    final db = await _dbService.database;
    await pastikanTabelAda(db);
    final rows = await db.query(
      'pengeluaran_operasional',
      orderBy: 'tanggal DESC',
    );
    return rows.map((e) => PengeluaranModel.fromMap(e)).toList();
  }

  Future<List<StokModel>> ambilDaftarProdukUntukStokTerbuang() async {
    return await _dbService.getAllStok();
  }

  /// Menyimpan pengeluaran operasional biasa atau stok terbuang (otomatis potong stok)
  Future<String?> simpanPengeluaran({
    required PengeluaranModel item,
    StokModel? produkTerkait,
    bool syncKeCloud = true,
  }) async {
    final db = await _dbService.database;
    await pastikanTabelAda(db);

    if (item.isStokTerbuang && produkTerkait != null) {
      if (item.qtyProduk <= 0) {
        return 'Jumlah stok terbuang harus lebih dari 0.';
      }
      if (item.qtyProduk > produkTerkait.stok) {
        return 'Jumlah melebihi sisa stok saat ini (${produkTerkait.stok} ${produkTerkait.satuan}).';
      }

      final sisaStokBaru = (produkTerkait.stok - item.qtyProduk).clamp(0, 999999);
      await _dbService.updateProdukLengkap(
        StokModel(
          id: produkTerkait.id,
          kode: produkTerkait.kode,
          nama: produkTerkait.nama,
          kategori: produkTerkait.kategori,
          satuan: produkTerkait.satuan,
          rak: produkTerkait.rak,
          modal: produkTerkait.modal,
          jual: produkTerkait.jual,
          stok: sisaStokBaru,
          minStok: produkTerkait.minStok,
          gambar: produkTerkait.gambar,
        ),
      );

      if (syncKeCloud) {
        SheetsSyncService.instance.jadwalkanSyncStok();
      }
    }

    await db.insert(
      'pengeluaran_operasional',
      item.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );

    if (syncKeCloud) {
      SheetsSyncService.instance.jadwalkanSyncPengeluaran();
    }
    return null;
  }

  /// Menghapus catatan pengeluaran (jika stok terbuang, stok dikembalikan)
  Future<void> hapusPengeluaran(PengeluaranModel item) async {
    final db = await _dbService.database;
    await pastikanTabelAda(db);

    if (item.isStokTerbuang &&
        item.kodeProduk != null &&
        item.kodeProduk!.isNotEmpty &&
        item.qtyProduk > 0) {
      final semuaStok = await _dbService.getAllStok();
      final idx = semuaStok.indexWhere((s) => s.kode == item.kodeProduk);
      if (idx != -1) {
        final produk = semuaStok[idx];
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
            stok: produk.stok + item.qtyProduk,
            minStok: produk.minStok,
            gambar: produk.gambar,
          ),
        );
        SheetsSyncService.instance.jadwalkanSyncStok();
      }
    }

    await db.delete(
      'pengeluaran_operasional',
      where: 'id = ?',
      whereArgs: [item.id],
    );

    SheetsSyncService.instance.jadwalkanSyncPengeluaran(allowEmpty: true);
  }
}