import 'dart:io';
import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/laporan_model.dart';
import '../models/toko_model.dart';

class StrukService {
  StrukService._();
  static final StrukService instance = StrukService._();

  String? _connectedMacAddress;
  String? get connectedMacAddress => _connectedMacAddress;

  bool get isMobilePlatform =>
      !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  String _formatRupiah(int angka) {
    final negatif = angka < 0;
    final str = angka.abs().toString();
    final buffer = StringBuffer();
    for (int i = 0; i < str.length; i++) {
      if (i > 0 && (str.length - i) % 3 == 0) buffer.write('.');
      buffer.write(str[i]);
    }
    return '${negatif ? '-' : ''}Rp $buffer';
  }

  String _formatTanggalJam(DateTime dt) {
    final tgl =
        '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';
    final jam =
        '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    return '$tgl $jam WIB';
  }

  // =========================================================================
  // 1A. PRINTER THERMAL BLUETOOTH LANGSUNG (ANDROID & iOS)
  // =========================================================================

  Future<List<BluetoothInfo>> ambilDaftarPrinterBluetooth() async {
    if (!isMobilePlatform) {
      return [];
    }
    final bool isEnabled = await PrintBluetoothThermal.bluetoothEnabled;
    if (!isEnabled) {
      throw Exception('Bluetooth HP mati. Aktifkan Bluetooth terlebih dahulu.');
    }
    return await PrintBluetoothThermal.pairedBluetooths;
  }

  Future<bool> hubungkanPrinter(String macAddress) async {
    final bool sudahTerhubung = await PrintBluetoothThermal.connectionStatus;
    if (sudahTerhubung && _connectedMacAddress == macAddress) {
      return true;
    }
    if (sudahTerhubung) {
      await PrintBluetoothThermal.disconnect;
    }
    final bool sukses = await PrintBluetoothThermal.connect(
      macPrinterAddress: macAddress,
    );
    if (sukses) {
      _connectedMacAddress = macAddress;
    }
    return sukses;
  }

  Future<void> cetakKePrinterThermal({
    required LaporanModel nota,
    required TokoModel? profilToko,
    required String macAddress,
    bool ukuran80mm = false,
  }) async {
    final terhubung = await hubungkanPrinter(macAddress);
    if (!terhubung) {
      throw Exception(
        'Gagal terhubung ke printer. Pastikan printer menyala & dalam jangkauan.',
      );
    }

    final profile = await CapabilityProfile.load();
    final generator = Generator(
      ukuran80mm ? PaperSize.mm80 : PaperSize.mm58,
      profile,
    );

    final List<int> bytes = [];
    final namaUsaha = (profilToko?.namaUsaha ?? 'USAHA MAJU BERSAMA').toUpperCase();
    final alamatUsaha = profilToko?.alamat ?? '';
    final telpUsaha = profilToko?.telepon ?? '';

    bytes.addAll(generator.reset());

    bytes.addAll(
      generator.text(
        namaUsaha,
        styles: const PosStyles(
          align: PosAlign.center,
          bold: true,
          height: PosTextSize.size2,
          width: PosTextSize.size1,
        ),
      ),
    );
    if (alamatUsaha.isNotEmpty) {
      bytes.addAll(
        generator.text(
          alamatUsaha,
          styles: const PosStyles(align: PosAlign.center),
        ),
      );
    }
    if (telpUsaha.isNotEmpty) {
      bytes.addAll(
        generator.text(
          'Telp/WA: $telpUsaha',
          styles: const PosStyles(align: PosAlign.center),
        ),
      );
    }

    bytes.addAll(generator.hr(ch: '='));
    bytes.addAll(generator.text('Nota  : ${nota.noNota}'));
    bytes.addAll(generator.text('Waktu : ${_formatTanggalJam(nota.tanggal)}'));
    bytes.addAll(generator.text('Kasir : ${nota.namaKasir}'));
    bytes.addAll(generator.text('Plg   : ${nota.namaPelanggan}'));
    bytes.addAll(generator.hr(ch: '-'));

    for (final item in nota.items) {
      bytes.addAll(
        generator.text(
          item.namaItem,
          styles: const PosStyles(bold: true),
        ),
      );
      bytes.addAll(
        generator.row([
          PosColumn(
            text: '${item.qty} ${item.satuan} x ${_formatRupiah(item.hargaJual)}',
            width: 7,
          ),
          PosColumn(
            text: _formatRupiah(item.subtotal),
            width: 5,
            styles: const PosStyles(align: PosAlign.right),
          ),
        ]),
      );
    }

    if (nota.catatan.trim().isNotEmpty) {
      bytes.addAll(generator.hr(ch: '-'));
      bytes.addAll(generator.text('Catatan: ${nota.catatan.trim()}'));
    }

    bytes.addAll(generator.hr(ch: '='));

    bytes.addAll(
      generator.row([
        PosColumn(
          text: 'TOTAL BAYAR',
          width: 6,
          styles: const PosStyles(bold: true),
        ),
        PosColumn(
          text: _formatRupiah(nota.totalBayar),
          width: 6,
          styles: const PosStyles(align: PosAlign.right, bold: true),
        ),
      ]),
    );

    bytes.addAll(
      generator.row([
        PosColumn(text: 'Bayar (${nota.metodeBayar})', width: 6),
        PosColumn(
          text: _formatRupiah(nota.uangDiterima),
          width: 6,
          styles: const PosStyles(align: PosAlign.right),
        ),
      ]),
    );

    bytes.addAll(
      generator.row([
        PosColumn(text: 'Kembalian', width: 6),
        PosColumn(
          text: _formatRupiah(nota.kembalian),
          width: 6,
          styles: const PosStyles(align: PosAlign.right, bold: true),
        ),
      ]),
    );

    bytes.addAll(generator.hr(ch: '-'));
    bytes.addAll(
      generator.text(
        'Terima kasih atas kepercayaan Anda!',
        styles: const PosStyles(align: PosAlign.center),
      ),
    );
    bytes.addAll(generator.feed(3));

    final bool hasilCetak = await PrintBluetoothThermal.writeBytes(bytes);
    if (!hasilCetak) {
      throw Exception(
        'Printer gagal menerima data cetak. Cek kertas atau baterai printer.',
      );
    }
  }

  // =========================================================================
  // 1B. CETAK LANGSUNG KE PRINTER WINDOWS / DESKTOP (USB & BLUETOOTH WINDOWS)
  // =========================================================================

  Future<Uint8List> _bangunBytesPdfStruk({
    required LaporanModel nota,
    required TokoModel? profilToko,
    bool ukuran80mm = false,
  }) async {
    final pdf = pw.Document();
    final namaUsaha = (profilToko?.namaUsaha ?? 'Usaha Maju Bersama').toUpperCase();
    final alamatUsaha = profilToko?.alamat ?? '';
    final telpUsaha = profilToko?.telepon ?? '';

    final lebarMm = ukuran80mm ? 80.0 : 58.0;
    final marginMm = ukuran80mm ? 4.0 : 2.5;
    final fontJudul = ukuran80mm ? 11.5 : 9.5;
    final fontNormal = ukuran80mm ? 8.5 : 7.2;

    final pageFormat = PdfPageFormat(
      lebarMm * PdfPageFormat.mm,
      double.infinity,
      marginAll: marginMm * PdfPageFormat.mm,
    );

    pdf.addPage(
      pw.Page(
        pageFormat: pageFormat,
        build: (context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              pw.Text(
                namaUsaha,
                textAlign: pw.TextAlign.center,
                style: pw.TextStyle(fontSize: fontJudul, fontWeight: pw.FontWeight.bold),
              ),
              if (alamatUsaha.isNotEmpty)
                pw.Text(
                  alamatUsaha,
                  textAlign: pw.TextAlign.center,
                  style: pw.TextStyle(fontSize: fontNormal - 0.5),
                ),
              if (telpUsaha.isNotEmpty)
                pw.Text(
                  'Telp/WA: $telpUsaha',
                  textAlign: pw.TextAlign.center,
                  style: pw.TextStyle(fontSize: fontNormal - 0.5),
                ),
              pw.SizedBox(height: 5),
              pw.Divider(thickness: 0.8),
              _pdfBaris('No. Nota', nota.noNota, bold: true, size: fontNormal),
              _pdfBaris('Waktu', _formatTanggalJam(nota.tanggal), size: fontNormal),
              _pdfBaris('Kasir', nota.namaKasir, size: fontNormal),
              _pdfBaris('Pelanggan', nota.namaPelanggan, size: fontNormal),
              pw.Divider(thickness: 0.8),
              ...nota.items.map(
                (item) => pw.Padding(
                  padding: const pw.EdgeInsets.only(bottom: 3.5),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        item.namaItem,
                        style: pw.TextStyle(fontSize: fontNormal, fontWeight: pw.FontWeight.bold),
                      ),
                      pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                        children: [
                          pw.Text(
                            '${item.qty} ${item.satuan} x ${_formatRupiah(item.hargaJual)}',
                            style: pw.TextStyle(fontSize: fontNormal - 0.4),
                          ),
                          pw.Text(
                            _formatRupiah(item.subtotal),
                            style: pw.TextStyle(fontSize: fontNormal),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              if (nota.catatan.trim().isNotEmpty) ...[
                pw.Divider(thickness: 0.5),
                pw.Text(
                  'Catatan: ${nota.catatan.trim()}',
                  style: pw.TextStyle(fontSize: fontNormal - 0.4, fontStyle: pw.FontStyle.italic),
                ),
              ],
              pw.Divider(thickness: 0.8),
              _pdfBaris(
                'TOTAL BAYAR',
                _formatRupiah(nota.totalBayar),
                bold: true,
                size: fontNormal + 1.0,
              ),
              _pdfBaris(
                'Bayar (${nota.metodeBayar})',
                _formatRupiah(nota.uangDiterima),
                size: fontNormal,
              ),
              _pdfBaris(
                'Kembalian',
                _formatRupiah(nota.kembalian),
                bold: true,
                size: fontNormal,
              ),
              pw.SizedBox(height: 6),
              pw.Divider(thickness: 0.5),
              pw.Text(
                'Terima kasih atas kepercayaan Anda!',
                textAlign: pw.TextAlign.center,
                style: pw.TextStyle(fontSize: fontNormal - 0.4),
              ),
            ],
          );
        },
      ),
    );

    return await pdf.save();
  }

  /// Cetak struk via dialog print sistem (USB / Bluetooth Printer terpasang di Windows/macOS)
  Future<bool> cetakViaPrinterSistem({
    required LaporanModel nota,
    required TokoModel? profilToko,
    bool ukuran80mm = false,
  }) async {
    final pdfBytes = await _bangunBytesPdfStruk(
      nota: nota,
      profilToko: profilToko,
      ukuran80mm: ukuran80mm,
    );

    final lebarMm = ukuran80mm ? 80.0 : 58.0;
    final formatRoll = PdfPageFormat(
      lebarMm * PdfPageFormat.mm,
      double.infinity,
      marginAll: (ukuran80mm ? 4.0 : 2.5) * PdfPageFormat.mm,
    );

    return await Printing.layoutPdf(
      name: 'Struk_${nota.noNota}',
      format: formatRoll,
      onLayout: (_) async => pdfBytes,
    );
  }

  // =========================================================================
  // 2. STRUK PDF (SIMPAN FILE / BAGIKAN)
  // =========================================================================

  Future<File?> buatDanBagikanStrukPdf({
    required LaporanModel nota,
    required TokoModel? profilToko,
  }) async {
    final pdfBytes = await _bangunBytesPdfStruk(
      nota: nota,
      profilToko: profilToko,
      ukuran80mm: true,
    );
    final namaUsaha = (profilToko?.namaUsaha ?? 'Usaha Maju Bersama').toUpperCase();

    if (!isMobilePlatform) {
      final String? outputPath = await FilePicker.platform.saveFile(
        dialogTitle: 'Simpan Struk Transaksi (PDF)',
        fileName: 'Struk_${nota.noNota}.pdf',
        type: FileType.custom,
        allowedExtensions: ['pdf'],
      );

      if (outputPath == null) return null;

      final finalPath =
          outputPath.toLowerCase().endsWith('.pdf') ? outputPath : '$outputPath.pdf';
      final file = File(finalPath);
      await file.writeAsBytes(pdfBytes, flush: true);

      final fileUri = Uri.file(finalPath);
      if (await canLaunchUrl(fileUri)) {
        await launchUrl(fileUri);
      }
      return file;
    }

    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/Struk_${nota.noNota}.pdf');
    await file.writeAsBytes(pdfBytes, flush: true);

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path)],
        text: 'Nota Transaksi ${nota.noNota} - $namaUsaha',
      ),
    );

    return file;
  }

  pw.Widget _pdfBaris(String label, String val, {bool bold = false, double size = 8.5}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 1),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(label, style: pw.TextStyle(fontSize: size)),
          pw.Text(
            val,
            style: pw.TextStyle(
              fontSize: size,
              fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================================
  // 3. KIRIM STRUK DIGITAL VIA WHATSAPP
  // =========================================================================

  String susunTeksStrukWhatsApp({
    required LaporanModel nota,
    required TokoModel? profilToko,
  }) {
    final namaUsaha = (profilToko?.namaUsaha ?? 'Usaha Maju Bersama').toUpperCase();
    final alamatUsaha = profilToko?.alamat ?? '';
    final telpUsaha = profilToko?.telepon ?? '';

    final buffer = StringBuffer();
    buffer.writeln('*NOTA TRANSAKSI - $namaUsaha*');
    if (alamatUsaha.isNotEmpty) buffer.writeln(alamatUsaha);
    if (telpUsaha.isNotEmpty) buffer.writeln('Telp/WA: $telpUsaha');
    buffer.writeln('--------------------------------');
    buffer.writeln('No. Nota  : *${nota.noNota}*');
    buffer.writeln('Waktu     : ${_formatTanggalJam(nota.tanggal)}');
    buffer.writeln('Kasir     : ${nota.namaKasir}');
    buffer.writeln('Pelanggan : ${nota.namaPelanggan}');
    buffer.writeln('--------------------------------');

    for (final item in nota.items) {
      buffer.writeln('*${item.namaItem}*');
      buffer.writeln(
        '${item.qty} ${item.satuan} x ${_formatRupiah(item.hargaJual)} = ${_formatRupiah(item.subtotal)}',
      );
    }

    if (nota.catatan.trim().isNotEmpty) {
      buffer.writeln('--------------------------------');
      buffer.writeln('_Catatan: ${nota.catatan.trim()}_');
    }

    buffer.writeln('--------------------------------');
    buffer.writeln('*TOTAL BAYAR : ${_formatRupiah(nota.totalBayar)}*');
    buffer.writeln('Bayar (${nota.metodeBayar}) : ${_formatRupiah(nota.uangDiterima)}');
    buffer.writeln('Kembalian    : ${_formatRupiah(nota.kembalian)}');
    buffer.writeln('--------------------------------');
    buffer.writeln('Terima kasih telah bertransaksi bersama kami!');

    return buffer.toString();
  }

  Future<void> kirimStrukKeWhatsApp({
    required LaporanModel nota,
    required TokoModel? profilToko,
    String? nomorWaPelanggan,
  }) async {
    final pesan = susunTeksStrukWhatsApp(nota: nota, profilToko: profilToko);
    final encodedPesan = Uri.encodeComponent(pesan);

    String nomorBersih = (nomorWaPelanggan ?? '').replaceAll(RegExp(r'[^0-9]'), '');
    if (nomorBersih.startsWith('0')) {
      nomorBersih = '62${nomorBersih.substring(1)}';
    }

    final Uri waUri = nomorBersih.isNotEmpty
        ? Uri.parse('https://wa.me/$nomorBersih?text=$encodedPesan')
        : Uri.parse('https://wa.me/?text=$encodedPesan');

    final berhasil = await launchUrl(waUri, mode: LaunchMode.externalApplication);
    if (!berhasil) {
      throw Exception('Tidak dapat membuka WhatsApp. Pastikan WhatsApp terpasang di perangkat.');
    }
  }
}