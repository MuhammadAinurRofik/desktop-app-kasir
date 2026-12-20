import 'package:sqflite/sqflite.dart';
import '../models/diskon_model.dart';
import '../services/sheets_sync_service.dart';

class DiskonController {
  Future<void> pastikanTabelAda(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS diskon_voucher (
        id TEXT PRIMARY KEY,
        kode_voucher TEXT,
        nama_promo TEXT,
        tipe_potongan TEXT,
        nilai_potongan INTEGER,
        min_belanja INTEGER,
        maks_potongan INTEGER,
        tanggal_mulai TEXT,
        tanggal_selesai TEXT,
        aktif INTEGER
      )
    ''');
  }

  Future<List<DiskonModel>> ambilSemuaDiskon(Database db) async {
    await pastikanTabelAda(db);
    final rows = await db.query(
      'diskon_voucher',
      orderBy: 'tanggal_selesai DESC',
    );
    return rows.map((e) => DiskonModel.fromMap(e)).toList();
  }

  Future<List<DiskonModel>> ambilDiskonAktifUntukKasir(Database db) async {
    final semua = await ambilSemuaDiskon(db);
    final sekarang = DateTime.now();
    return semua.where((d) => d.isSedangBerlaku(sekarang)).toList();
  }

  Future<void> simpanDiskon(
    Database db,
    DiskonModel diskon, {
    bool syncKeCloud = true,
  }) async {
    await pastikanTabelAda(db);
    await db.insert(
      'diskon_voucher',
      diskon.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    if (syncKeCloud) {
      SheetsSyncService.instance.jadwalkanSyncDiskon();
    }
  }

  Future<void> ubahStatusAktif(Database db, String id, bool aktif) async {
    await pastikanTabelAda(db);
    await db.update(
      'diskon_voucher',
      {'aktif': aktif ? 1 : 0},
      where: 'id = ?',
      whereArgs: [id],
    );
    SheetsSyncService.instance.jadwalkanSyncDiskon();
  }

  Future<void> hapusDiskon(Database db, String id) async {
    await pastikanTabelAda(db);
    await db.delete(
      'diskon_voucher',
      where: 'id = ?',
      whereArgs: [id],
    );
    SheetsSyncService.instance.jadwalkanSyncDiskon(allowEmpty: true);
  }
}