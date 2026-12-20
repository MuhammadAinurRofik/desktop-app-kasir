import 'dart:async';
import 'package:sqflite/sqflite.dart';
import '../models/refund_model.dart';
import '../models/stok_model.dart';
import '../services/database_service.dart';
import '../services/sheets_sync_service.dart';
import 'resep_controller.dart';

class RefundController {
  final DatabaseService _dbService = DatabaseService.instance;
  final ResepController _resepController = ResepController();

  Future<void> pastikanTabelAda(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS refund_transaksi (
        id TEXT PRIMARY KEY,
        id_laporan TEXT NOT NULL,
        tanggal TEXT NOT NULL,
        kode_produk TEXT NOT NULL,
        nama_produk TEXT NOT NULL,
        qty_refund INTEGER NOT NULL,
        nominal_refund INTEGER NOT NULL,
        hpp_refund INTEGER NOT NULL,
        kembalikan_stok INTEGER NOT NULL DEFAULT 0,
        alasan TEXT NOT NULL,
        diproses_oleh TEXT NOT NULL
      )
    ''');
  }

  Future<List<RefundModel>> ambilSemuaRefund() async {
    final db = await _dbService.database;
    await pastikanTabelAda(db);
    final rows = await db.query('refund_transaksi', orderBy: 'tanggal DESC');
    return rows.map((e) => RefundModel.fromMap(e)).toList();
  }

  Future<List<RefundModel>> ambilRefundByLaporan(String idLaporan) async {
    final db = await _dbService.database;
    await pastikanTabelAda(db);
    final rows = await db.query(
      'refund_transaksi',
      where: 'id_laporan = ?',
      whereArgs: [idLaporan],
      orderBy: 'tanggal DESC',
    );
    return rows.map((e) => RefundModel.fromMap(e)).toList();
  }

  /// Proses simpan refund sekaligus mengembalikan stok produk / bahan baku BOM jika dipilih.
  Future<String?> prosesRefund(RefundModel refund) async {
    if (refund.qtyRefund <= 0) {
      return 'Jumlah barang yang direfund minimal 1.';
    }
    if (refund.alasan.trim().isEmpty) {
      return 'Alasan refund wajib diisi.';
    }

    final db = await _dbService.database;
    await pastikanTabelAda(db);

    await db.insert(
      'refund_transaksi',
      refund.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );

    bool adaBahanBakuBerubah = false;

    // Jika opsi "Kembalikan ke Stok" dicentang
    if (refund.kembalikanStok && refund.kodeProduk.trim().isNotEmpty) {
      await _resepController.pastikanTabelAda(db);

      // Cek apakah produk ini memiliki resep BOM
      final resepRows = await db.query(
        'resep_produk',
        where: 'kode_produk = ?',
        whereArgs: [refund.kodeProduk],
      );

      if (resepRows.isNotEmpty) {
        // Mode Kuliner ber-resep: kembalikan bahan baku di gudang
        for (final r in resepRows) {
          final bahanId = r['bahan_baku_id']?.toString() ?? '';
          final takaran = (r['takaran_per_porsi'] as num?)?.toDouble() ?? 0.0;
          if (bahanId.isEmpty || takaran <= 0) continue;

          final tambahan = takaran * refund.qtyRefund;
          final bahanRow = await db.query(
            'bahan_baku',
            where: 'id = ?',
            whereArgs: [bahanId],
            limit: 1,
          );
          if (bahanRow.isEmpty) continue;

          final stokLama =
              (bahanRow.first['stok_tersedia'] as num?)?.toDouble() ?? 0.0;
          await db.update(
            'bahan_baku',
            {'stok_tersedia': stokLama + tambahan},
            where: 'id = ?',
            whereArgs: [bahanId],
          );
          adaBahanBakuBerubah = true;
        }
      } else {
        // Mode Ritel / Produk biasa: kembalikan stok produk langsung via DatabaseService
        final daftarStok = await _dbService.getAllStok();
        final idx = daftarStok.indexWhere(
          (s) =>
              s.kode.trim().toUpperCase() ==
              refund.kodeProduk.trim().toUpperCase(),
        );
        if (idx != -1) {
          final produk = daftarStok[idx];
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
              stok: produk.stok + refund.qtyRefund,
              minStok: produk.minStok,
              gambar: produk.gambar,
            ),
          );
        }
      }
    }

    // Otomatis sinkronkan Refund, Transaksi, Stok, dan Bahan Baku ke Google Sheets
    SheetsSyncService.instance.jadwalkanSyncRefund();
    SheetsSyncService.instance.jadwalkanSyncTransaksi();
    if (refund.kembalikanStok) {
      SheetsSyncService.instance.jadwalkanSyncStok();
      if (adaBahanBakuBerubah) {
        SheetsSyncService.instance.jadwalkanSyncBahanBaku();
      }
    }

    return null;
  }

  /// Total nominal uang refund pada daftar nota tertentu (untuk pengurang omzet)
  int hitungTotalNominalRefund(List<RefundModel> daftarRefund) {
    return daftarRefund.fold<int>(0, (sum, r) => sum + r.nominalRefund);
  }
}