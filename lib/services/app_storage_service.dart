import 'dart:io';
import 'package:path_provider/path_provider.dart';

class AppStorageService {
  AppStorageService._();
  static final AppStorageService instance = AppStorageService._();

  Directory? _cachedBaseDir;

  /// Mengambil direktori penyimpanan aset aplikasi (aman di Windows, Android, iOS, macOS)
  Future<Directory> getBaseDirectory() async {
    if (_cachedBaseDir != null) return _cachedBaseDir!;

    final appDocDir = await getApplicationDocumentsDirectory();
    final assetDir = Directory('${appDocDir.path}/umkm_pos_assets');
    if (!await assetDir.exists()) {
      await assetDir.create(recursive: true);
    }

    _cachedBaseDir = assetDir;
    return assetDir;
  }

  /// Menyalin file gambar (logo / foto produk) ke folder permanen aplikasi
  Future<String> simpanGambarPermanen(String sourcePath, {String prefix = 'img'}) async {
    final sourceFile = File(sourcePath);
    final baseDir = await getBaseDirectory();
    final ext = sourcePath.contains('.') ? sourcePath.split('.').last : 'jpg';
    final destPath =
        '${baseDir.path}/${prefix}_${DateTime.now().millisecondsSinceEpoch}.$ext';
    await sourceFile.copy(destPath);
    return destPath;
  }

  /// Menyimpan URL Webhook Google Sheets
  Future<void> simpanWebhookUrl(String url) async {
    final baseDir = await getBaseDirectory();
    final file = File('${baseDir.path}/sheets_webhook.txt');
    await file.writeAsString(url.trim());
  }

  /// Membaca URL Webhook Google Sheets
  Future<String> bacaWebhookUrl() async {
    final baseDir = await getBaseDirectory();
    final file = File('${baseDir.path}/sheets_webhook.txt');
    if (await file.exists()) {
      return (await file.readAsString()).trim();
    }
    return '';
  }
}