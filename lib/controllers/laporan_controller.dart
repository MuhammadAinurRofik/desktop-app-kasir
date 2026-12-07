import 'dart:io';
import 'package:file_picker/file_picker.dart';
import '../models/laporan_model.dart';
import '../models/toko_model.dart';
import '../services/database_service.dart';
import '../services/sheets_sync_service.dart';

class LaporanController {
  final DatabaseService _dbService = DatabaseService.instance;

  Future<List<LaporanModel>> ambilSemuaLaporan() async {
    return await _dbService.getAllLaporan();
  }

  Future<TokoModel> ambilProfilToko() async {
    return await _dbService.getPengaturanToko();
  }

  Future<void> hapusNota(int id) async {
    await _dbService.deleteLaporan(id);
    SheetsSyncService.instance.jadwalkanSyncTransaksi();
  }

  Future<String?> eksporLaporanCsv(List<LaporanModel> data) async {
    if (data.isEmpty) {
      return 'Tidak ada data transaksi untuk diekspor.';
    }

    final now = DateTime.now();
    final tglFile =
        '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}';

    final String? outputPath = await FilePicker.platform.saveFile(
      dialogTitle: 'Simpan Laporan Keuangan (CSV)',
      fileName: 'Laporan_Nota_$tglFile.csv',
      type: FileType.custom,
      allowedExtensions: ['csv'],
    );

    if (outputPath == null) {
      return null; // User membatalkan dialog simpan
    }

    final buffer = StringBuffer();
    buffer.writeln(
      'No Nota,Tanggal,Jam,Kasir,Pelanggan,Metode Bayar,Rincian Jasa & Barang,Catatan Pengerjaan / Potongan,Komponen Jasa (Rp),Komponen Barang (Rp),Total Bayar (Rp),Laba Bersih (Rp)',
    );

    for (final item in data) {
      final tgl =
          '${item.tanggal.year}-${item.tanggal.month.toString().padLeft(2, '0')}-${item.tanggal.day.toString().padLeft(2, '0')}';
      final jam =
          '${item.tanggal.hour.toString().padLeft(2, '0')}:${item.tanggal.minute.toString().padLeft(2, '0')}';
      final rincianAman = item.ringkasanItemText.replaceAll('"', '""');
      final catatanAman = item.catatan.replaceAll('"', '""');

      buffer.writeln(
        '"${item.noNota}","$tgl","$jam","${item.namaKasir}","${item.namaPelanggan}","${item.metodeBayar}","$rincianAman","$catatanAman",${item.komponenJasa},${item.komponenBarang},${item.totalBayar},${item.labaBersih}',
      );
    }

    final file = File(outputPath);
    await file.writeAsString(buffer.toString());
    return 'SUKSES:$outputPath';
  }
}