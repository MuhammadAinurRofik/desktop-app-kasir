import 'dart:io';
import 'dart:math';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import '../models/kategori_model.dart';
import '../models/stok_model.dart';
import '../services/database_service.dart';
import '../services/sheets_sync_service.dart';

class StokController {
  final DatabaseService _dbService = DatabaseService.instance;

  Future<List<StokModel>> ambilSemuaStok() async {
    return await _dbService.getAllStok();
  }

  Future<List<StokModel>> ambilStokKritis() async {
    final semua = await _dbService.getAllStok();
    return semua.where((b) => b.isKritis).toList();
  }

  Future<List<KategoriModel>> ambilSemuaKategori() async {
    return await _dbService.getAllKategori();
  }

  Future<String?> tambahKategoriBaru(String nama) async {
    final bersih = nama.trim();
    if (bersih.isEmpty) return 'Nama kategori tidak boleh kosong.';
    await _dbService.insertKategori(bersih);
    return null;
  }

  Future<void> hapusKategori(int id) async {
    await _dbService.deleteKategori(id);
  }

  Future<String?> _prosesSimpanGambar(
      String? sourcePath, String kodeProduk) async {
    if (sourcePath == null || sourcePath.trim().isEmpty) return null;

    // Jika sudah berupa URL (http/https), langsung kembalikan tanpa upload ulang
    if (sourcePath.startsWith('http://') || sourcePath.startsWith('https://')) {
      return sourcePath;
    }

    final fileAsal = File(sourcePath);
    if (!await fileAsal.exists()) return null;

    // 1. Coba upload ke Google Drive agar bisa diakses semua perangkat & saat install ulang
    final urlDrive =
        await SheetsSyncService.instance.uploadGambarKeDrive(fileAsal);
    if (urlDrive != null && urlDrive.isNotEmpty) {
      return urlDrive;
    }

    // 2. Fallback: simpan salinan lokal jika sedang offline / Apps Script belum terhubung
    final dbFolder = await getDatabasesPath();
    final imgDir = Directory(p.join(dbFolder, 'produk_images'));
    if (!await imgDir.exists()) {
      await imgDir.create(recursive: true);
    }

    final ext =
        p.extension(sourcePath).isNotEmpty ? p.extension(sourcePath) : '.jpg';
    final fileName = '${kodeProduk}_${DateTime.now().millisecondsSinceEpoch}$ext';
    final tujuanPath = p.join(imgDir.path, fileName);

    await fileAsal.copy(tujuanPath);
    return tujuanPath;
  }

  Future<String?> tambahStokBarang({
    required String nama,
    required String kategori,
    required String satuan,
    required int modal,
    required int jual,
    required int stok,
    required int minStok,
    String? pathGambarAsal,
  }) async {
    if (nama.trim().isEmpty) {
      return 'Nama produk/barang wajib diisi.';
    }
    if (kategori.trim().isEmpty) {
      return 'Kategori produk wajib dipilih.';
    }
    if (jual < modal) {
      return 'Harga jual tidak boleh lebih kecil dari harga modal (HPP).';
    }
    if (stok < 0 || minStok < 0) {
      return 'Jumlah stok tidak valid.';
    }

    final prefix = _buatPrefixOtomatis(kategori);
    final randomNum = 100 + Random().nextInt(900);
    final kodeOtomatis = '$prefix-$randomNum';

    final pathGambarTersimpan =
        await _prosesSimpanGambar(pathGambarAsal, kodeOtomatis);

    final produkBaru = StokModel(
      kode: kodeOtomatis,
      nama: nama.trim(),
      kategori: kategori,
      satuan: satuan.trim().isEmpty ? 'pcs' : satuan.trim(),
      rak: '-',
      gambar: pathGambarTersimpan,
      modal: modal,
      jual: jual,
      stok: stok,
      minStok: minStok,
    );

    await _dbService.insertStok(produkBaru);
    SheetsSyncService.instance.jadwalkanSyncStok();
    return null;
  }

  Future<String?> editStokBarang({
    required StokModel itemLama,
    required String nama,
    required String kategori,
    required String satuan,
    required int modal,
    required int jual,
    required int stok,
    required int minStok,
    String? gambarBaru,
  }) async {
    if (itemLama.id == null) return 'ID produk tidak ditemukan.';
    if (nama.trim().isEmpty) {
      return 'Nama produk/barang wajib diisi.';
    }
    if (kategori.trim().isEmpty) {
      return 'Kategori produk wajib dipilih.';
    }
    if (jual < modal) {
      return 'Harga jual tidak boleh lebih kecil dari harga modal (HPP).';
    }
    if (stok < 0 || minStok < 0) {
      return 'Jumlah stok tidak valid.';
    }

    String? gambarFinal;
    if (gambarBaru == null || gambarBaru.trim().isEmpty) {
      gambarFinal = null;
    } else if (gambarBaru == itemLama.gambar) {
      gambarFinal = itemLama.gambar;
    } else {
      gambarFinal = await _prosesSimpanGambar(gambarBaru, itemLama.kode);
    }

    final produkUpdate = StokModel(
      id: itemLama.id,
      kode: itemLama.kode,
      nama: nama.trim(),
      kategori: kategori,
      satuan: satuan.trim().isEmpty ? 'pcs' : satuan.trim(),
      rak: itemLama.rak,
      gambar: gambarFinal,
      modal: modal,
      jual: jual,
      stok: stok,
      minStok: minStok,
    );

    await _dbService.updateProdukLengkap(produkUpdate);
    SheetsSyncService.instance.jadwalkanSyncStok();
    return null;
  }

  Future<String?> ubahStok(StokModel item, int selisih) async {
    if (item.id == null) return 'ID produk tidak ditemukan.';
    final stokBaru = item.stok + selisih;
    if (stokBaru < 0) {
      return 'Stok tidak mencukupi untuk dikurangi (sisa ${item.stok} ${item.satuan}).';
    }
    await _dbService.updateStok(item.id!, stokBaru);
    SheetsSyncService.instance.jadwalkanSyncStok();
    return null;
  }

  Future<void> tambahStokCepat(StokModel item, int jumlahTambah) async {
    if (item.id == null) return;
    await _dbService.updateStok(item.id!, item.stok + jumlahTambah);
    SheetsSyncService.instance.jadwalkanSyncStok();
  }

  Future<void> hapusStokBarang(StokModel item) async {
    if (item.id == null) return;
    if (item.gambar != null &&
        item.gambar!.isNotEmpty &&
        !item.gambar!.startsWith('http')) {
      final fileImg = File(item.gambar!);
      if (await fileImg.exists()) {
        await fileImg.delete();
      }
    }
    await _dbService.deleteStok(item.id!);
    SheetsSyncService.instance.jadwalkanSyncStok(allowEmpty: true);
  }

  String _buatPrefixOtomatis(String kategori) {
    final hurufSaja =
        kategori.replaceAll(RegExp(r'[^a-zA-Z]'), '').toUpperCase();
    if (hurufSaja.length >= 3) {
      return hurufSaja.substring(0, 3);
    }
    return 'PRD';
  }
}