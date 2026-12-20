import 'dart:io';
import 'package:excel/excel.dart';
import 'package:file_picker/file_picker.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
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
    SheetsSyncService.instance.jadwalkanSyncTransaksi(allowEmpty: true);
  }

  String _formatAngka(int angka) {
    final isNegatif = angka < 0;
    final str = angka.abs().toString();
    final buffer = StringBuffer();
    for (int i = 0; i < str.length; i++) {
      if (i > 0 && (str.length - i) % 3 == 0) buffer.write('.');
      buffer.write(str[i]);
    }
    return '${isNegatif ? '-' : ''}Rp $buffer';
  }

  int _hitungDiskon(LaporanModel item) {
    final subtotalKotor = item.komponenJasa + item.komponenBarang;
    final selisih = subtotalKotor - item.totalBayar;
    return selisih > 0 ? selisih : 0;
  }

  String _kodeTanggalFile() {
    final now = DateTime.now();
    return '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}_${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}';
  }

  /// Ekspor laporan ke format Microsoft Excel (.xlsx)
  Future<String?> eksporLaporanExcel(
    List<LaporanModel> data, {
    TokoModel? profilToko,
  }) async {
    if (data.isEmpty) {
      return 'Tidak ada data transaksi untuk diekspor.';
    }

    final tglFile = _kodeTanggalFile();
    final String? outputPath = await FilePicker.platform.saveFile(
      dialogTitle: 'Simpan Laporan Keuangan (Excel)',
      fileName: 'Laporan_Keuangan_$tglFile.xlsx',
      type: FileType.custom,
      allowedExtensions: ['xlsx'],
    );

    if (outputPath == null) return null;

    final excel = Excel.createExcel();
    const sheetName = 'Laporan Transaksi';
    excel.rename('Sheet1', sheetName);
    final sheet = excel[sheetName];

    final namaUsaha = profilToko?.namaUsaha ?? 'Laporan Keuangan Usaha';
    final alamatUsaha = profilToko?.alamat ?? '';
    final now = DateTime.now();
    final tglCetak =
        '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}/${now.year} ${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

    // Kop Judul Laporan
    final titleCell = sheet.cell(CellIndex.indexByString('A1'));
    titleCell.value = TextCellValue(
        'LAPORAN TRANSAKSI & KEUANGAN - ${namaUsaha.toUpperCase()}');
    titleCell.cellStyle = CellStyle(bold: true, fontSize: 13);

    final subCell = sheet.cell(CellIndex.indexByString('A2'));
    subCell.value = TextCellValue(
      '${alamatUsaha.isNotEmpty ? '$alamatUsaha  |  ' : ''}Dicetak pada: $tglCetak  |  Total: ${data.length} Nota',
    );
    subCell.cellStyle = CellStyle(fontSize: 10);

    // Header Tabel (Baris ke-4 / index 3)
    final headers = [
      'No',
      'No. Nota',
      'Tanggal',
      'Jam',
      'Kasir',
      'Pelanggan',
      'Metode Bayar',
      'Rincian Jasa & Barang',
      'Catatan Kasir',
      'Komponen Jasa (Rp)',
      'Komponen Barang (Rp)',
      'Diskon (Rp)',
      'Total Bayar (Rp)',
      'Total Modal (Rp)',
      'Laba Bersih (Rp)',
    ];

    final headerStyle = CellStyle(
      bold: true,
      backgroundColorHex: ExcelColor.fromHexString('#3C4E4C'),
      fontColorHex: ExcelColor.fromHexString('#FFFFFF'),
      horizontalAlign: HorizontalAlign.Center,
      verticalAlign: VerticalAlign.Center,
    );

    for (int col = 0; col < headers.length; col++) {
      final cell = sheet
          .cell(CellIndex.indexByColumnRow(columnIndex: col, rowIndex: 3));
      cell.value = TextCellValue(headers[col]);
      cell.cellStyle = headerStyle;
    }

    int totalJasa = 0;
    int totalBarang = 0;
    int totalDiskon = 0;
    int grandTotalBayar = 0;
    int grandTotalModal = 0;
    int grandTotalLaba = 0;

    // Isi Data Transaksi
    for (int i = 0; i < data.length; i++) {
      final item = data[i];
      final rowIdx = 4 + i;
      final tgl =
          '${item.tanggal.day.toString().padLeft(2, '0')}/${item.tanggal.month.toString().padLeft(2, '0')}/${item.tanggal.year}';
      final jam =
          '${item.tanggal.hour.toString().padLeft(2, '0')}:${item.tanggal.minute.toString().padLeft(2, '0')}';
      final diskonItem = _hitungDiskon(item);

      totalJasa += item.komponenJasa;
      totalBarang += item.komponenBarang;
      totalDiskon += diskonItem;
      grandTotalBayar += item.totalBayar;
      grandTotalModal += item.totalModal;
      grandTotalLaba += item.labaBersih;

      final rowValues = <CellValue>[
        IntCellValue(i + 1),
        TextCellValue(item.noNota),
        TextCellValue(tgl),
        TextCellValue(jam),
        TextCellValue(item.namaKasir),
        TextCellValue(item.namaPelanggan),
        TextCellValue(item.metodeBayar),
        TextCellValue(item.ringkasanItemText),
        TextCellValue(item.catatan.trim().isEmpty ? '-' : item.catatan.trim()),
        IntCellValue(item.komponenJasa),
        IntCellValue(item.komponenBarang),
        IntCellValue(diskonItem),
        IntCellValue(item.totalBayar),
        IntCellValue(item.totalModal),
        IntCellValue(item.labaBersih),
      ];

      for (int col = 0; col < rowValues.length; col++) {
        final cell = sheet.cell(
            CellIndex.indexByColumnRow(columnIndex: col, rowIndex: rowIdx));
        cell.value = rowValues[col];
        if (col == 0 || col == 2 || col == 3 || col == 6) {
          cell.cellStyle = CellStyle(horizontalAlign: HorizontalAlign.Center);
        } else if (col >= 9) {
          cell.cellStyle = CellStyle(horizontalAlign: HorizontalAlign.Right);
        }
      }
    }

    // Baris Grand Total di Bawah Tabel
    final totalRowIdx = 4 + data.length;
    final totalStyle = CellStyle(
      bold: true,
      backgroundColorHex: ExcelColor.fromHexString('#ECFDF5'),
      fontColorHex: ExcelColor.fromHexString('#065F46'),
    );

    final labelTotalCell = sheet.cell(
        CellIndex.indexByColumnRow(columnIndex: 8, rowIndex: totalRowIdx));
    labelTotalCell.value = TextCellValue('TOTAL KESELURUHAN');
    labelTotalCell.cellStyle = totalStyle;

    final rekapCols = <int, int>{
      9: totalJasa,
      10: totalBarang,
      11: totalDiskon,
      12: grandTotalBayar,
      13: grandTotalModal,
      14: grandTotalLaba,
    };

    for (final entry in rekapCols.entries) {
      final cell = sheet.cell(
        CellIndex.indexByColumnRow(
            columnIndex: entry.key, rowIndex: totalRowIdx),
      );
      cell.value = IntCellValue(entry.value);
      cell.cellStyle = CellStyle(
        bold: true,
        backgroundColorHex: ExcelColor.fromHexString('#ECFDF5'),
        fontColorHex: ExcelColor.fromHexString('#065F46'),
        horizontalAlign: HorizontalAlign.Right,
      );
    }

    // Atur lebar kolom agar rapi saat dibuka
    sheet.setColumnWidth(0, 6);
    sheet.setColumnWidth(1, 20);
    sheet.setColumnWidth(2, 13);
    sheet.setColumnWidth(3, 9);
    sheet.setColumnWidth(4, 16);
    sheet.setColumnWidth(5, 18);
    sheet.setColumnWidth(6, 14);
    sheet.setColumnWidth(7, 38);
    sheet.setColumnWidth(8, 28);
    sheet.setColumnWidth(9, 18);
    sheet.setColumnWidth(10, 18);
    sheet.setColumnWidth(11, 16);
    sheet.setColumnWidth(12, 18);
    sheet.setColumnWidth(13, 18);
    sheet.setColumnWidth(14, 18);

    final bytes = excel.encode();
    if (bytes == null) {
      return 'Gagal membuat file Excel.';
    }

    final finalPath = outputPath.toLowerCase().endsWith('.xlsx')
        ? outputPath
        : '$outputPath.xlsx';
    await File(finalPath).writeAsBytes(bytes, flush: true);
    return 'SUKSES:$finalPath';
  }

  /// Ekspor laporan ke format PDF (.pdf) siap cetak
  Future<String?> eksporLaporanPdf(
    List<LaporanModel> data, {
    TokoModel? profilToko,
  }) async {
    if (data.isEmpty) {
      return 'Tidak ada data transaksi untuk diekspor.';
    }

    final tglFile = _kodeTanggalFile();
    final String? outputPath = await FilePicker.platform.saveFile(
      dialogTitle: 'Simpan Laporan Keuangan (PDF)',
      fileName: 'Laporan_Keuangan_$tglFile.pdf',
      type: FileType.custom,
      allowedExtensions: ['pdf'],
    );

    if (outputPath == null) return null;

    final pdf = pw.Document();
    final namaUsaha = profilToko?.namaUsaha ?? 'Laporan Keuangan Usaha';
    final alamatUsaha = profilToko?.alamat ?? '';
    final telpUsaha = profilToko?.telepon ?? '';
    final now = DateTime.now();
    final tglCetak =
        '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}/${now.year} ${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')} WIB';

    int totalJasa = 0;
    int totalBarang = 0;
    int totalDiskon = 0;
    int grandTotalBayar = 0;
    int grandTotalLaba = 0;

    for (final item in data) {
      totalJasa += item.komponenJasa;
      totalBarang += item.komponenBarang;
      totalDiskon += _hitungDiskon(item);
      grandTotalBayar += item.totalBayar;
      grandTotalLaba += item.labaBersih;
    }

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(24),
        header: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      namaUsaha.toUpperCase(),
                      style: pw.TextStyle(
                        fontSize: 15,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.blueGrey900,
                      ),
                    ),
                    if (alamatUsaha.isNotEmpty || telpUsaha.isNotEmpty)
                      pw.Text(
                        [
                          if (alamatUsaha.isNotEmpty) alamatUsaha,
                          if (telpUsaha.isNotEmpty) 'Telp: $telpUsaha',
                        ].join('  •  '),
                        style: const pw.TextStyle(
                          fontSize: 8.5,
                          color: PdfColors.grey700,
                        ),
                      ),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(
                      'LAPORAN KEUANGAN & RIWAYAT NOTA',
                      style: pw.TextStyle(
                        fontSize: 11,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.teal800,
                      ),
                    ),
                    pw.Text(
                      'Dicetak: $tglCetak  |  Jumlah Transaksi: ${data.length}',
                      style: const pw.TextStyle(
                        fontSize: 8.5,
                        color: PdfColors.grey700,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            pw.SizedBox(height: 8),
            pw.Divider(thickness: 1, color: PdfColors.grey400),
            pw.SizedBox(height: 8),
          ],
        ),
        footer: (context) => pw.Container(
          alignment: pw.Alignment.centerRight,
          margin: const pw.EdgeInsets.only(top: 8),
          child: pw.Text(
            'Halaman ${context.pageNumber} dari ${context.pagesCount}',
            style: const pw.TextStyle(fontSize: 8.5, color: PdfColors.grey600),
          ),
        ),
        build: (context) => [
          // Kartu Ringkasan Angka Utama
          pw.Container(
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              color: PdfColors.grey100,
              borderRadius: pw.BorderRadius.circular(6),
              border: pw.Border.all(color: PdfColors.grey300),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
              children: [
                _pdfSummaryItem(
                    'Total Pendapatan Jasa', _formatAngka(totalJasa)),
                _pdfSummaryItem(
                    'Total Penjualan Barang', _formatAngka(totalBarang)),
                _pdfSummaryItem(
                    'Total Potongan Diskon', _formatAngka(totalDiskon)),
                _pdfSummaryItem(
                    'Total Omzet Masuk', _formatAngka(grandTotalBayar)),
                _pdfSummaryItem(
                    'Estimasi Laba Bersih', _formatAngka(grandTotalLaba)),
              ],
            ),
          ),
          pw.SizedBox(height: 14),

          // Tabel Rincian Transaksi
          pw.TableHelper.fromTextArray(
            headers: const [
              'No',
              'No. Nota & Waktu',
              'Kasir / Pelanggan',
              'Rincian Jasa & Produk',
              'Catatan',
              'Jasa',
              'Barang',
              'Diskon',
              'Total Bayar',
              'Laba',
            ],
            data: List.generate(data.length, (i) {
              final item = data[i];
              final tgl =
                  '${item.tanggal.day.toString().padLeft(2, '0')}/${item.tanggal.month.toString().padLeft(2, '0')}/${item.tanggal.year}';
              final jam =
                  '${item.tanggal.hour.toString().padLeft(2, '0')}:${item.tanggal.minute.toString().padLeft(2, '0')}';
              final diskonItem = _hitungDiskon(item);

              return [
                '${i + 1}',
                '${item.noNota}\n$tgl $jam',
                '${item.namaKasir}\n(${item.namaPelanggan})',
                item.ringkasanItemText,
                item.catatan.trim().isEmpty ? '-' : item.catatan.trim(),
                _formatAngka(item.komponenJasa),
                _formatAngka(item.komponenBarang),
                diskonItem > 0 ? '-${_formatAngka(diskonItem)}' : 'Rp 0',
                _formatAngka(item.totalBayar),
                _formatAngka(item.labaBersih),
              ];
            }),
            headerStyle: pw.TextStyle(
              fontSize: 8,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.white,
            ),
            headerDecoration: const pw.BoxDecoration(
              color: PdfColors.blueGrey800,
            ),
            cellStyle: const pw.TextStyle(fontSize: 7.5),
            cellPadding:
                const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 5),
            border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
            oddRowDecoration: const pw.BoxDecoration(color: PdfColors.grey50),
            columnWidths: {
              0: const pw.FixedColumnWidth(20),
              1: const pw.FixedColumnWidth(78),
              2: const pw.FixedColumnWidth(72),
              3: const pw.FlexColumnWidth(2.2),
              4: const pw.FlexColumnWidth(1.4),
              5: const pw.FixedColumnWidth(58),
              6: const pw.FixedColumnWidth(58),
              7: const pw.FixedColumnWidth(56),
              8: const pw.FixedColumnWidth(64),
              9: const pw.FixedColumnWidth(60),
            },
            cellAlignments: {
              0: pw.Alignment.center,
              1: pw.Alignment.centerLeft,
              2: pw.Alignment.centerLeft,
              3: pw.Alignment.centerLeft,
              4: pw.Alignment.centerLeft,
              5: pw.Alignment.centerRight,
              6: pw.Alignment.centerRight,
              7: pw.Alignment.centerRight,
              8: pw.Alignment.centerRight,
              9: pw.Alignment.centerRight,
            },
          ),
        ],
      ),
    );

    final finalPath = outputPath.toLowerCase().endsWith('.pdf')
        ? outputPath
        : '$outputPath.pdf';
    await File(finalPath).writeAsBytes(await pdf.save(), flush: true);
    return 'SUKSES:$finalPath';
  }

  pw.Widget _pdfSummaryItem(String label, String value) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          label,
          style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
        ),
        pw.SizedBox(height: 2),
        pw.Text(
          value,
          style: pw.TextStyle(
            fontSize: 10.5,
            fontWeight: pw.FontWeight.bold,
            color: PdfColors.blueGrey900,
          ),
        ),
      ],
    );
  }
}