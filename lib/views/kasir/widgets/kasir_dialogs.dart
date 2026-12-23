import 'dart:io';
import 'package:material_ui/material_ui.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';
import '../../../controllers/diskon_controller.dart';
import '../../../controllers/kasir_controller.dart';
import '../../../controllers/refund_controller.dart';
import '../../../models/diskon_model.dart';
import '../../../models/laporan_model.dart';
import '../../../models/refund_model.dart';
import '../../../models/toko_model.dart';
import '../../../services/database_service.dart';
import '../../../services/sheets_sync_service.dart';
import '../../../services/struk_service.dart';
import '../../admin/widgets/refund_dialog.dart';
import 'kasir_theme.dart';

class KasirDialogs {
  static Widget _buildLogoTokoStruk(TokoModel? profilToko) {
    final logoPath = profilToko?.logoPath;
    if (logoPath == null || logoPath.isEmpty) return const SizedBox.shrink();

    final isUrl =
        logoPath.startsWith('http://') || logoPath.startsWith('https://');
    final isFile = !isUrl && File(logoPath).existsSync();
    if (!isUrl && !isFile) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Center(
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          clipBehavior: Clip.antiAlias,
          child: isUrl
              ? Image.network(logoPath, fit: BoxFit.cover)
              : Image.file(File(logoPath), fit: BoxFit.cover),
        ),
      ),
    );
  }

  static Widget _barisStruk(
    String label,
    String val, {
    bool isBold = false,
    double fontSize = 12,
    Color? valueColor,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label,
            style: TextStyle(fontSize: fontSize, color: KasirTheme.textMuted)),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            val,
            textAlign: TextAlign.end,
            style: TextStyle(
              fontSize: fontSize,
              fontWeight: isBold ? FontWeight.bold : FontWeight.w600,
              color: valueColor ?? KasirTheme.textDark,
            ),
          ),
        ),
      ],
    );
  }

  static Future<void> bukaDialogEditTarifCustom({
    required BuildContext context,
    required CartItemModel item,
    required VoidCallback onApplied,
  }) async {
    final tarifCtrl = TextEditingController(text: item.hargaJual.toString());
    final qtyCtrl = TextEditingController(text: item.qty.toString());

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        titlePadding: const EdgeInsets.fromLTRB(18, 16, 12, 8),
        contentPadding: const EdgeInsets.fromLTRB(18, 8, 18, 8),
        actionsPadding: const EdgeInsets.fromLTRB(18, 8, 18, 16),
        title: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Expanded(
              child: Text(
                'Sesuaikan Tarif Jasa Custom',
                style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold),
              ),
            ),
            IconButton(
              onPressed: () => Navigator.pop(ctx),
              icon: const Icon(Icons.close, size: 19),
            ),
          ],
        ),
        content: SizedBox(
          width: 380,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: KasirTheme.iceBgLight,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: KasirTheme.iceBorder),
                  ),
                  child: Text(
                    item.namaItem,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: KasirTheme.navyPrimary,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                const Text('Tarif Jasa Sesuai Kondisi Lapangan (Rp)',
                    style:
                        TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                TextField(
                  controller: tarifCtrl,
                  keyboardType: TextInputType.number,
                  autofocus: true,
                  style: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.bold),
                  decoration: InputDecoration(
                    prefixText: 'Rp ',
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10)),
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                  ),
                ),
                const SizedBox(height: 12),
                const Text('Jumlah Pengerjaan / Titik / Satuan',
                    style:
                        TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                TextField(
                  controller: qtyCtrl,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10)),
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 42,
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(ctx),
                    style: OutlinedButton.styleFrom(
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                    child: const Text('Batal',
                        style: TextStyle(color: KasirTheme.textMuted)),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: SizedBox(
                  height: 42,
                  child: ElevatedButton(
                    onPressed: () {
                      final tarifBaru =
                          int.tryParse(tarifCtrl.text.trim()) ?? item.hargaJual;
                      final qtyBaru =
                          (int.tryParse(qtyCtrl.text.trim()) ?? 1).clamp(1, 999);
                      item.hargaJual = tarifBaru < 0 ? 0 : tarifBaru;
                      item.qty = qtyBaru;
                      onApplied();
                      Navigator.pop(ctx);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: KasirTheme.orangeAccent,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                    child: const Text('Terapkan Tarif',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static Future<void> bukaDialogPrinterThermal({
    required BuildContext context,
    required LaporanModel nota,
    required TokoModel? profilToko,
    required void Function(String pesan, {bool isError}) onNotify,
  }) async {
    final isMobile = StrukService.instance.isMobilePlatform;
    List<BluetoothInfo> daftarPrinter = [];
    String? errorBluetooth;
    bool sedangMemuat = isMobile;
    bool sedangCetak = false;
    bool ukuran80mm = false;
    String? macTerpilih = StrukService.instance.connectedMacAddress;

    await showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setStateDialog) {
            Future<void> muatPrinterMobile() async {
              setStateDialog(() {
                sedangMemuat = true;
                errorBluetooth = null;
              });
              try {
                final list =
                    await StrukService.instance.ambilDaftarPrinterBluetooth();
                if (!ctx.mounted) return;
                setStateDialog(() {
                  daftarPrinter = list;
                  if (macTerpilih == null && list.isNotEmpty) {
                    macTerpilih = list.first.macAdress;
                  }
                  sedangMemuat = false;
                });
              } catch (e) {
                if (!ctx.mounted) return;
                setStateDialog(() {
                  errorBluetooth =
                      e.toString().replaceFirst('Exception: ', '');
                  sedangMemuat = false;
                });
              }
            }

            if (isMobile &&
                sedangMemuat &&
                daftarPrinter.isEmpty &&
                errorBluetooth == null) {
              Future.microtask(muatPrinterMobile);
            }

            return AlertDialog(
              backgroundColor: Colors.white,
              insetPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18)),
              titlePadding: const EdgeInsets.fromLTRB(18, 16, 12, 8),
              contentPadding: const EdgeInsets.fromLTRB(18, 8, 18, 8),
              actionsPadding: const EdgeInsets.fromLTRB(18, 8, 18, 16),
              title: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        const Icon(Icons.print_rounded,
                            color: KasirTheme.navyPrimary, size: 22),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            isMobile
                                ? 'Cetak Printer Thermal Bluetooth'
                                : 'Cetak Printer Thermal / Kasir',
                            style: const TextStyle(
                                fontSize: 15.5, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: sedangCetak ? null : () => Navigator.pop(ctx),
                    icon: const Icon(Icons.close, size: 20),
                  ),
                ],
              ),
              content: SizedBox(
                width: 430,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Lebar Kertas Thermal:',
                      style: TextStyle(
                          fontSize: 12.5, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ChoiceChip(
                          label: Text(
                            '58 mm (Standar)',
                            style: TextStyle(
                              fontSize: 12,
                              color: !ukuran80mm
                                  ? Colors.white
                                  : KasirTheme.textDark,
                            ),
                          ),
                          selected: !ukuran80mm,
                          selectedColor: KasirTheme.navyPrimary,
                          checkmarkColor: Colors.white,
                          onSelected: (_) =>
                              setStateDialog(() => ukuran80mm = false),
                        ),
                        ChoiceChip(
                          label: Text(
                            '80 mm (Lebar)',
                            style: TextStyle(
                              fontSize: 12,
                              color: ukuran80mm
                                  ? Colors.white
                                  : KasirTheme.textDark,
                            ),
                          ),
                          selected: ukuran80mm,
                          selectedColor: KasirTheme.navyPrimary,
                          checkmarkColor: Colors.white,
                          onSelected: (_) =>
                              setStateDialog(() => ukuran80mm = true),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    if (!isMobile) ...[
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: KasirTheme.iceBgLight,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: KasirTheme.iceBorder),
                        ),
                        child: const Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Mode Desktop / Windows',
                              style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  color: KasirTheme.navyPrimary),
                            ),
                            SizedBox(height: 4),
                            Text(
                              'Klik "Pilih Printer & Cetak" untuk mencetak langsung ke printer thermal USB maupun Bluetooth yang terhubung ke Windows.',
                              style: TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFF475569),
                                  height: 1.4),
                            ),
                          ],
                        ),
                      ),
                    ] else ...[
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Perangkat Printer (Paired):',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF475569)),
                            ),
                          ),
                          const SizedBox(width: 8),
                          TextButton.icon(
                            onPressed: sedangMemuat || sedangCetak
                                ? null
                                : muatPrinterMobile,
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 4),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            icon: const Icon(Icons.refresh_rounded, size: 16),
                            label: const Text('Refresh',
                                style: TextStyle(fontSize: 12)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (sedangMemuat)
                        const Padding(
                          padding: EdgeInsets.all(24),
                          child: Center(child: CircularProgressIndicator()),
                        )
                      else if (errorBluetooth != null)
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEF2F2),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFFFCA5A5)),
                          ),
                          child: Text(
                            errorBluetooth!,
                            style: const TextStyle(
                                fontSize: 12, color: Color(0xFFDC2626)),
                          ),
                        )
                      else if (daftarPrinter.isEmpty)
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: KasirTheme.iceBgLight,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: KasirTheme.iceBorder),
                          ),
                          child: const Text(
                            'Belum ada printer Bluetooth yang terhubung.\nSilakan pairing printer thermal Anda di Pengaturan Bluetooth HP terlebih dahulu, lalu tekan Refresh.',
                            style: TextStyle(
                                fontSize: 12,
                                color: KasirTheme.textMuted,
                                height: 1.4),
                          ),
                        )
                      else
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxHeight: 200),
                          child: ListView.separated(
                            shrinkWrap: true,
                            itemCount: daftarPrinter.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 8),
                            itemBuilder: (context, idx) {
                              final bt = daftarPrinter[idx];
                              final aktif = macTerpilih == bt.macAdress;
                              return InkWell(
                                onTap: () => setStateDialog(
                                    () => macTerpilih = bt.macAdress),
                                borderRadius: BorderRadius.circular(12),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 10),
                                  decoration: BoxDecoration(
                                    color: aktif
                                        ? KasirTheme.iceBgLight
                                        : const Color(0xFFF8FAFC),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: aktif
                                          ? KasirTheme.navyPrimary
                                          : const Color(0xFFE2E8F0),
                                      width: aktif ? 1.5 : 1,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.bluetooth_connected_rounded,
                                        size: 20,
                                        color: aktif
                                            ? KasirTheme.navyPrimary
                                            : KasirTheme.textMuted,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              bt.name,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.bold),
                                            ),
                                            Text(
                                              bt.macAdress,
                                              style: const TextStyle(
                                                  fontSize: 11,
                                                  color: KasirTheme.textMuted),
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (aktif)
                                        const Icon(Icons.check_circle_rounded,
                                            color: KasirTheme.orangeAccent,
                                            size: 20),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                    ],
                  ],
                ),
              ),
              actions: [
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 42,
                        child: OutlinedButton(
                          onPressed:
                              sedangCetak ? null : () => Navigator.pop(ctx),
                          style: OutlinedButton.styleFrom(
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10)),
                          ),
                          child: const Text('Batal',
                              style: TextStyle(color: KasirTheme.textMuted)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: SizedBox(
                        height: 42,
                        child: ElevatedButton.icon(
                          onPressed:
                              (sedangCetak || (isMobile && macTerpilih == null))
                                  ? null
                                  : () async {
                                      setStateDialog(() {
                                        sedangCetak = true;
                                        errorBluetooth = null;
                                      });
                                      try {
                                        if (!isMobile) {
                                          final dicetak = await StrukService
                                              .instance
                                              .cetakViaPrinterSistem(
                                            nota: nota,
                                            profilToko: profilToko,
                                            ukuran80mm: ukuran80mm,
                                          );
                                          if (ctx.mounted) Navigator.pop(ctx);
                                          if (dicetak) {
                                            onNotify(
                                                'Struk ${nota.noNota} dikirim ke printer!');
                                          }
                                        } else {
                                          await StrukService.instance
                                              .cetakKePrinterThermal(
                                            nota: nota,
                                            profilToko: profilToko,
                                            macAddress: macTerpilih!,
                                            ukuran80mm: ukuran80mm,
                                          );
                                          if (ctx.mounted) Navigator.pop(ctx);
                                          onNotify(
                                              'Struk ${nota.noNota} berhasil dicetak ke printer thermal!');
                                        }
                                      } catch (e) {
                                        if (ctx.mounted) {
                                          setStateDialog(() {
                                            sedangCetak = false;
                                            errorBluetooth = e
                                                .toString()
                                                .replaceFirst('Exception: ', '');
                                          });
                                        }
                                      }
                                    },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: KasirTheme.navyPrimary,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10)),
                          ),
                          icon: const Icon(Icons.print_rounded, size: 17),
                          label: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              sedangCetak
                                  ? 'Menyiapkan...'
                                  : (isMobile
                                      ? 'Cetak Sekarang'
                                      : 'Pilih Printer & Cetak'),
                              style:
                                  const TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        );
      },
    );
  }

  static Future<void> bukaDialogKirimWhatsApp({
    required BuildContext context,
    required LaporanModel nota,
    required TokoModel? profilToko,
    required void Function(String pesan, {bool isError}) onNotify,
  }) async {
    final noWaCtrl = TextEditingController();

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        titlePadding: const EdgeInsets.fromLTRB(18, 16, 12, 8),
        contentPadding: const EdgeInsets.fromLTRB(18, 8, 18, 8),
        actionsPadding: const EdgeInsets.fromLTRB(18, 8, 18, 16),
        title: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Expanded(
              child: Text(
                'Kirim Struk Digital via WhatsApp',
                style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold),
              ),
            ),
            IconButton(
              onPressed: () => Navigator.pop(ctx),
              icon: const Icon(Icons.close, size: 20),
            ),
          ],
        ),
        content: SizedBox(
          width: 400,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Nomor WhatsApp Pelanggan (Opsional)',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: noWaCtrl,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                  hintText:
                      'Contoh: 081234567890 (kosongkan untuk pilih kontak)',
                  hintStyle:
                      const TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
                  prefixIcon: const Icon(Icons.phone_android_rounded, size: 18),
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10)),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFF0FDF4),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFBBF7D0)),
                ),
                child: const Text(
                  'Teks nota lengkap berisi rincian item, total bayar, dan kembalian akan otomatis disiapkan di kolom chat WhatsApp.',
                  style: TextStyle(
                      fontSize: 11.5, color: Color(0xFF166534), height: 1.35),
                ),
              ),
            ],
          ),
        ),
        actions: [
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 42,
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(ctx),
                    style: OutlinedButton.styleFrom(
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                    child: const Text('Batal',
                        style: TextStyle(color: KasirTheme.textMuted)),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: SizedBox(
                  height: 42,
                  child: ElevatedButton.icon(
                    onPressed: () async {
                      final noWa = noWaCtrl.text.trim();
                      Navigator.pop(ctx);
                      try {
                        await StrukService.instance.kirimStrukKeWhatsApp(
                          nota: nota,
                          profilToko: profilToko,
                          nomorWaPelanggan: noWa,
                        );
                      } catch (e) {
                        onNotify(
                          e.toString().replaceFirst('Exception: ', ''),
                          isError: true,
                        );
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: KasirTheme.checkoutGreen,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                    icon: const Icon(Icons.send_rounded, size: 17),
                    label: const Text('Buka WhatsApp',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static Widget buildBarisAksiCetakStruk({
    required BuildContext context,
    required LaporanModel nota,
    required TokoModel? profilToko,
    required void Function(String pesan, {bool isError}) onNotify,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'CETAK & BAGIKAN STRUK TRANSAKSI',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.4,
            color: KasirTheme.textMuted,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => bukaDialogPrinterThermal(
                  context: context,
                  nota: nota,
                  profilToko: profilToko,
                  onNotify: onNotify,
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: KasirTheme.navyPrimary,
                  side: const BorderSide(color: KasirTheme.iceBorder),
                  backgroundColor: KasirTheme.iceBgLight,
                  padding:
                      const EdgeInsets.symmetric(vertical: 11, horizontal: 6),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
                icon: const Icon(Icons.print_rounded,
                    size: 17, color: KasirTheme.navyPrimary),
                label: const FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text('Thermal BT',
                      style:
                          TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () async {
                  try {
                    await StrukService.instance.buatDanBagikanStrukPdf(
                      nota: nota,
                      profilToko: profilToko,
                    );
                  } catch (e) {
                    onNotify('Gagal membuat struk PDF: $e', isError: true);
                  }
                },
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFFBE123C),
                  side: const BorderSide(color: Color(0xFFFECDD3)),
                  backgroundColor: const Color(0xFFFFF1F2),
                  padding:
                      const EdgeInsets.symmetric(vertical: 11, horizontal: 6),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
                icon: const Icon(Icons.picture_as_pdf_rounded,
                    size: 17, color: Color(0xFFBE123C)),
                label: const FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text('Struk PDF',
                      style:
                          TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => bukaDialogKirimWhatsApp(
                  context: context,
                  nota: nota,
                  profilToko: profilToko,
                  onNotify: onNotify,
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF15803D),
                  side: const BorderSide(color: Color(0xFFBBF7D0)),
                  backgroundColor: const Color(0xFFF0FDF4),
                  padding:
                      const EdgeInsets.symmetric(vertical: 11, horizontal: 6),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
                icon: const Icon(Icons.chat_rounded,
                    size: 17, color: KasirTheme.checkoutGreen),
                label: const FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text('WhatsApp',
                      style:
                          TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  static Future<void> bukaModalCheckout({
    required BuildContext context,
    required List<CartItemModel> keranjang,
    required int subtotalKeranjang,
    required int totalQtyKeranjang,
    required bool bolehBeriDiskon,
    required String namaKasir,
    required KasirController controller,
    required TokoModel? profilToko,
    required Future<void> Function() onTransaksiSelesai,
    required void Function(String pesan, {bool isError}) onNotify,
  }) async {
    if (keranjang.isEmpty) return;

    List<DiskonModel> daftarVoucherAktif = [];
    if (bolehBeriDiskon) {
      final db = await DatabaseService.instance.database;
      daftarVoucherAktif =
          await DiskonController().ambilDiskonAktifUntukKasir(db);
    }

    if (!context.mounted) return;

    final pelangganCtrl = TextEditingController();
    final uangCtrl = TextEditingController(text: subtotalKeranjang.toString());
    final catatanCtrl = TextEditingController();

    DiskonModel? voucherTerpilih;
    String metodeBayar = 'Tunai';
    String? errorBayar;
    bool sedangProses = false;

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setStateDialog) {
            final subtotal = subtotalKeranjang;
            final potongan = (bolehBeriDiskon && voucherTerpilih != null)
                ? voucherTerpilih!.hitungPotongan(subtotal)
                : 0;
            final totalTagihan = subtotal - potongan;
            final uangDiterima = int.tryParse(uangCtrl.text.trim()) ?? 0;
            final kembalian =
                metodeBayar == 'Tunai' ? (uangDiterima - totalTagihan) : 0;

            return AlertDialog(
              backgroundColor: Colors.white,
              insetPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20)),
              titlePadding: const EdgeInsets.fromLTRB(18, 16, 12, 8),
              contentPadding: const EdgeInsets.fromLTRB(18, 8, 18, 8),
              actionsPadding: const EdgeInsets.fromLTRB(18, 8, 18, 16),
              title: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Expanded(
                    child: Text(
                      'Pembayaran & Cetak Nota',
                      style: TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.bold,
                          color: KasirTheme.textDark),
                    ),
                  ),
                  IconButton(
                    onPressed: sedangProses ? null : () => Navigator.pop(ctx),
                    icon: const Icon(Icons.close,
                        size: 20, color: KasirTheme.textMuted),
                  ),
                ],
              ),
              content: SizedBox(
                width: 490,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (errorBayar != null) ...[
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEE2E2),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(errorBayar!,
                              style: const TextStyle(
                                  fontSize: 12, color: Color(0xFFDC2626))),
                        ),
                        const SizedBox(height: 12),
                      ],
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: KasirTheme.iceBgLight,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: KasirTheme.iceBorder),
                        ),
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'TOTAL TAGIHAN',
                                        style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                            color: KasirTheme.navyPrimary),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '$totalQtyKeranjang item dalam keranjang',
                                        style: const TextStyle(
                                            fontSize: 12,
                                            color: KasirTheme.textMuted),
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  KasirTheme.formatRupiah(totalTagihan),
                                  style: const TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.bold,
                                      color: KasirTheme.orangeAccent),
                                ),
                              ],
                            ),
                            if (potongan > 0) ...[
                              const Divider(
                                  height: 14, color: KasirTheme.iceBorder),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    'Subtotal: ${KasirTheme.formatRupiah(subtotal)}',
                                    style: const TextStyle(
                                        fontSize: 11.5,
                                        color: KasirTheme.textMuted),
                                  ),
                                  Text(
                                    'Hemat -${KasirTheme.formatRupiah(potongan)}',
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.bold,
                                      color: KasirTheme.checkoutGreen,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      const Text('Nama Pelanggan',
                          style: TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 6),
                      TextField(
                        controller: pelangganCtrl,
                        decoration: InputDecoration(
                          hintText: 'Pelanggan Umum',
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10)),
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 11),
                        ),
                      ),
                      if (bolehBeriDiskon && daftarVoucherAktif.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Pilih Voucher / Promo Tersedia',
                              style: TextStyle(
                                  fontSize: 12, fontWeight: FontWeight.w600),
                            ),
                            if (voucherTerpilih != null)
                              InkWell(
                                onTap: () {
                                  setStateDialog(() {
                                    voucherTerpilih = null;
                                    if (metodeBayar != 'Tunai') {
                                      uangCtrl.text = subtotal.toString();
                                    }
                                  });
                                },
                                child: const Text(
                                  'Lepas Voucher',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFFDC2626),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        SizedBox(
                          height: 94,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: daftarVoucherAktif.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(width: 8),
                            itemBuilder: (context, idx) {
                              final v = daftarVoucherAktif[idx];
                              final memenuhiSyarat = subtotal >= v.minBelanja;
                              final dipilih = voucherTerpilih?.id == v.id;
                              final estimasiPot = v.hitungPotongan(subtotal);

                              return InkWell(
                                onTap: !memenuhiSyarat
                                    ? null
                                    : () {
                                        setStateDialog(() {
                                          voucherTerpilih =
                                              dipilih ? null : v;
                                          final potBaru = voucherTerpilih
                                                  ?.hitungPotongan(subtotal) ??
                                              0;
                                          if (metodeBayar != 'Tunai') {
                                            uangCtrl.text =
                                                (subtotal - potBaru).toString();
                                          }
                                        });
                                      },
                                borderRadius: BorderRadius.circular(12),
                                child: Container(
                                  width: 195,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 9),
                                  decoration: BoxDecoration(
                                    color: !memenuhiSyarat
                                        ? const Color(0xFFF1F5F9)
                                        : (dipilih
                                            ? KasirTheme.orangeSoft
                                            : KasirTheme.iceBgLight),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: dipilih
                                          ? KasirTheme.orangeAccent
                                          : KasirTheme.iceBorder,
                                      width: dipilih ? 1.6 : 1,
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Expanded(
                                            child: Text(
                                              v.kodeVoucher,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontFamily: 'monospace',
                                                fontWeight: FontWeight.bold,
                                                color: memenuhiSyarat
                                                    ? KasirTheme.navyPrimary
                                                    : const Color(0xFF94A3B8),
                                              ),
                                            ),
                                          ),
                                          if (dipilih)
                                            const Icon(
                                                Icons.check_circle_rounded,
                                                size: 16,
                                                color: KasirTheme.orangeAccent),
                                        ],
                                      ),
                                      Text(
                                        v.namaPromo,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                          color: memenuhiSyarat
                                              ? KasirTheme.textDark
                                              : const Color(0xFF94A3B8),
                                        ),
                                      ),
                                      Text(
                                        memenuhiSyarat
                                            ? 'Potongan ${KasirTheme.formatRupiah(estimasiPot)}'
                                            : 'Min. ${KasirTheme.formatRupiah(v.minBelanja)}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          color: memenuhiSyarat
                                              ? KasirTheme.orangeAccent
                                              : const Color(0xFF94A3B8),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),
                      const Text('Metode Pembayaran',
                          style: TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 6),
                      Row(
                        children: ['Tunai', 'QRIS', 'Transfer'].map((m) {
                          final aktif = metodeBayar == m;
                          return Expanded(
                            child: Padding(
                              padding:
                                  EdgeInsets.only(right: m == 'Transfer' ? 0 : 8),
                              child: InkWell(
                                onTap: () {
                                  setStateDialog(() {
                                    metodeBayar = m;
                                    if (m != 'Tunai') {
                                      uangCtrl.text = totalTagihan.toString();
                                    }
                                  });
                                },
                                borderRadius: BorderRadius.circular(10),
                                child: Container(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 11),
                                  decoration: BoxDecoration(
                                    color: aktif
                                        ? KasirTheme.navyPrimary
                                        : KasirTheme.iceBgLight,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: aktif
                                          ? KasirTheme.navyPrimary
                                          : KasirTheme.iceBorder,
                                    ),
                                  ),
                                  child: Center(
                                    child: Text(
                                      m,
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.bold,
                                        color: aktif
                                            ? Colors.white
                                            : KasirTheme.navyPrimary,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 14),
                      if (metodeBayar == 'Tunai') ...[
                        const Text('Uang Tunai Diterima (Rp)',
                            style: TextStyle(
                                fontSize: 12, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 6),
                        TextField(
                          controller: uangCtrl,
                          keyboardType: TextInputType.number,
                          onChanged: (_) => setStateDialog(() {}),
                          style: const TextStyle(
                              fontSize: 15, fontWeight: FontWeight.bold),
                          decoration: InputDecoration(
                            prefixText: 'Rp ',
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10)),
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 12),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          children: [
                            ActionChip(
                              label: const Text('Uang Pas',
                                  style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600)),
                              onPressed: () => setStateDialog(
                                  () => uangCtrl.text = totalTagihan.toString()),
                            ),
                            ActionChip(
                              label: const Text('Rp 50.000',
                                  style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600)),
                              onPressed: () => setStateDialog(
                                  () => uangCtrl.text = '50000'),
                            ),
                            ActionChip(
                              label: const Text('Rp 100.000',
                                  style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600)),
                              onPressed: () => setStateDialog(
                                  () => uangCtrl.text = '100000'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                            color: kembalian >= 0
                                ? const Color(0xFFECFDF5)
                                : const Color(0xFFFEF2F2),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                kembalian >= 0
                                    ? 'Kembalian Pelanggan'
                                    : 'Uang Tunai Kurang',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: kembalian >= 0
                                      ? const Color(0xFF065F46)
                                      : const Color(0xFF991B1B),
                                ),
                              ),
                              Text(
                                KasirTheme.formatRupiah(kembalian.abs()),
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.bold,
                                  color: kembalian >= 0
                                      ? const Color(0xFF059669)
                                      : const Color(0xFFDC2626),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],
                      const Text(
                        'Catatan Pengerjaan / Keterangan Transaksi',
                        style: TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: catatanCtrl,
                        maxLines: 2,
                        decoration: InputDecoration(
                          hintText:
                              'Contoh: Detail pengerjaan atau keterangan...',
                          hintStyle: const TextStyle(
                              fontSize: 12, color: Color(0xFF94A3B8)),
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10)),
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 10),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 44,
                        child: OutlinedButton(
                          onPressed:
                              sedangProses ? null : () => Navigator.pop(ctx),
                          style: OutlinedButton.styleFrom(
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10)),
                          ),
                          child: const Text('Batal',
                              style: TextStyle(color: KasirTheme.textMuted)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: SizedBox(
                        height: 44,
                        child: ElevatedButton.icon(
                          onPressed: sedangProses
                              ? null
                              : () async {
                                  if (metodeBayar == 'Tunai' &&
                                      uangDiterima < totalTagihan) {
                                    setStateDialog(() {
                                      errorBayar =
                                          'Nominal uang tunai masih kurang dari total tagihan.';
                                    });
                                    return;
                                  }

                                  setStateDialog(() => sedangProses = true);

                                  await SheetsSyncService.instance
                                      .tarikDataDariSheets(paksa: true);

                                  String catatanFinal = catatanCtrl.text.trim();
                                  if (voucherTerpilih != null && potongan > 0) {
                                    final infoVoucher =
                                        'Voucher ${voucherTerpilih!.kodeVoucher} (${voucherTerpilih!.namaPromo}): -${KasirTheme.formatRupiah(potongan)}';
                                    catatanFinal = catatanFinal.isEmpty
                                        ? infoVoucher
                                        : '$catatanFinal • $infoVoucher';
                                  }

                                  final notaSelesai =
                                      await controller.simpanTransaksiKasir(
                                    keranjang:
                                        List<CartItemModel>.from(keranjang),
                                    namaKasir: namaKasir,
                                    namaPelanggan: pelangganCtrl.text,
                                    metodeBayar: metodeBayar,
                                    potonganHarga: potongan,
                                    uangDiterima: uangDiterima,
                                    catatan: catatanFinal,
                                  );

                                  if (ctx.mounted) Navigator.pop(ctx);
                                  await onTransaksiSelesai();
                                  if (context.mounted) {
                                    bukaModalStrukBerhasil(
                                      context: context,
                                      nota: notaSelesai,
                                      profilToko: profilToko,
                                      onNotify: onNotify,
                                    );
                                  }
                                },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: KasirTheme.orangeAccent,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10)),
                          ),
                          icon: const Icon(Icons.check_circle_outline,
                              size: 18),
                          label: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              sedangProses
                                  ? 'Menyimpan...'
                                  : 'Selesaikan Pembayaran',
                              style:
                                  const TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        );
      },
    );
  }

  static Future<void> bukaModalStrukBerhasil({
    required BuildContext context,
    required LaporanModel nota,
    required TokoModel? profilToko,
    required void Function(String pesan, {bool isError}) onNotify,
  }) async {
    final namaUsaha = profilToko?.namaUsaha ?? 'Usaha Maju Bersama';
    final alamatUsaha = profilToko?.alamat ?? '';
    final telpUsaha = profilToko?.telepon ?? '';
    final subtotalAsli = nota.items.fold<int>(0, (sum, i) => sum + i.subtotal);
    final potongan = (subtotalAsli - nota.totalBayar).clamp(0, subtotalAsli);

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        contentPadding: const EdgeInsets.fromLTRB(18, 20, 18, 10),
        actionsPadding: const EdgeInsets.fromLTRB(18, 6, 18, 16),
        content: SizedBox(
          width: 410,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: const BoxDecoration(
                    color: Color(0xFFDCFCE7),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.check_rounded,
                      size: 32, color: KasirTheme.checkoutGreen),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Transaksi Berhasil Dicatat!',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: KasirTheme.textDark),
                ),
                const SizedBox(height: 4),
                Text(
                  nota.noNota,
                  style: const TextStyle(
                      fontSize: 12.5,
                      fontFamily: 'monospace',
                      color: KasirTheme.textMuted),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: KasirTheme.iceBgLight,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: KasirTheme.iceBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildLogoTokoStruk(profilToko),
                      Text(
                        namaUsaha.toUpperCase(),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            fontSize: 13.5, fontWeight: FontWeight.bold),
                      ),
                      if (alamatUsaha.isNotEmpty)
                        Text(
                          alamatUsaha,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              fontSize: 11, color: KasirTheme.textMuted),
                        ),
                      if (telpUsaha.isNotEmpty)
                        Text(
                          'WA/Telp: $telpUsaha',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              fontSize: 11, color: KasirTheme.textMuted),
                        ),
                      const Divider(height: 20),
                      ...nota.items.map(
                        (i) => Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  '${i.qty}x ${i.namaItem}',
                                  style: const TextStyle(
                                      fontSize: 12, color: Color(0xFF334155)),
                                ),
                              ),
                              Text(
                                KasirTheme.formatRupiah(i.subtotal),
                                style: const TextStyle(
                                    fontSize: 12, fontWeight: FontWeight.w600),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (nota.catatan.trim().isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: KasirTheme.orangeSoft,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: KasirTheme.orangeBorder),
                          ),
                          child: Text(
                            'Catatan: ${nota.catatan}',
                            style: const TextStyle(
                                fontSize: 11.5, color: Color(0xFF9A3412)),
                          ),
                        ),
                      ],
                      const Divider(height: 20),
                      if (potongan > 0) ...[
                        _barisStruk(
                            'Subtotal', KasirTheme.formatRupiah(subtotalAsli)),
                        const SizedBox(height: 4),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Diskon / Potongan',
                              style: TextStyle(
                                  fontSize: 12, color: Color(0xFFDC2626)),
                            ),
                            Text(
                              '- ${KasirTheme.formatRupiah(potongan)}',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFFDC2626),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                      ],
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Total Bayar',
                              style: TextStyle(
                                  fontSize: 13, fontWeight: FontWeight.bold)),
                          Text(KasirTheme.formatRupiah(nota.totalBayar),
                              style: const TextStyle(
                                  fontSize: 14, fontWeight: FontWeight.bold)),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Dibayar (${nota.metodeBayar})',
                              style: const TextStyle(
                                  fontSize: 12, color: KasirTheme.textMuted)),
                          Text(KasirTheme.formatRupiah(nota.uangDiterima),
                              style: const TextStyle(fontSize: 12)),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Kembalian',
                              style: TextStyle(
                                  fontSize: 12, color: KasirTheme.textMuted)),
                          Text(
                            KasirTheme.formatRupiah(nota.kembalian),
                            style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.bold,
                                color: KasirTheme.checkoutGreen),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                buildBarisAksiCetakStruk(
                  context: context,
                  nota: nota,
                  profilToko: profilToko,
                  onNotify: onNotify,
                ),
              ],
            ),
          ),
        ),
        actions: [
          SizedBox(
            width: double.infinity,
            height: 42,
            child: ElevatedButton(
              onPressed: () => Navigator.pop(ctx),
              style: ElevatedButton.styleFrom(
                backgroundColor: KasirTheme.navyPrimary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
              ),
              child: const Text('Transaksi Baru',
                  style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
    );
  }

  static Future<void> bukaModalRiwayatKasir({
    required BuildContext context,
    required KasirController controller,
    required TokoModel? profilToko,
    required void Function(String pesan, {bool isError}) onNotify,
    bool bolehProsesRefund = false,
    String namaKasir = '',
    Future<void> Function()? onRefundSelesai,
  }) async {
    await SheetsSyncService.instance.tarikDataDariSheets();
    final refundCtrl = RefundController();
    final semuaRiwayat = await controller.ambilRiwayatTransaksiKasir();
    List<RefundModel> semuaRefund = await refundCtrl.ambilSemuaRefund();
    if (!context.mounted) return;

    bool hanyaHariIni = true;
    String cariNota = '';

    int totalRefundUntukNota(String noNota) {
      return semuaRefund
          .where((r) => r.idLaporan == noNota)
          .fold<int>(0, (sum, r) => sum + r.nominalRefund);
    }

    await showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setStateDialog) {
            final now = DateTime.now();
            final listTampil = semuaRiwayat.where((trx) {
              if (hanyaHariIni) {
                final samaHari = trx.tanggal.year == now.year &&
                    trx.tanggal.month == now.month &&
                    trx.tanggal.day == now.day;
                if (!samaHari) return false;
              }
              if (cariNota.trim().isNotEmpty) {
                final q = cariNota.toLowerCase();
                final cocokNota = trx.noNota.toLowerCase().contains(q);
                final cocokPelanggan =
                    trx.namaPelanggan.toLowerCase().contains(q);
                final cocokItem =
                    trx.items.any((i) => i.namaItem.toLowerCase().contains(q));
                if (!cocokNota && !cocokPelanggan && !cocokItem) return false;
              }
              return true;
            }).toList();

            return AlertDialog(
              backgroundColor: Colors.white,
              insetPadding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 20),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20)),
              titlePadding: const EdgeInsets.fromLTRB(18, 16, 12, 8),
              contentPadding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              actionsPadding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
              title: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: KasirTheme.iceSoft,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(Icons.history_rounded,
                              color: KasirTheme.navyPrimary, size: 20),
                        ),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Riwayat Transaksi',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.bold,
                                    color: KasirTheme.textDark),
                              ),
                              Text(
                                'Klik nota untuk pratinjau & cetak',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    fontSize: 11, color: KasirTheme.textMuted),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(Icons.close,
                        size: 20, color: KasirTheme.textMuted),
                  ),
                ],
              ),
              content: SizedBox(
                width: 680,
                height: 460,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      onChanged: (val) => setStateDialog(() => cariNota = val),
                      style: const TextStyle(fontSize: 13),
                      decoration: InputDecoration(
                        hintText: 'Cari no. nota, pelanggan, atau item...',
                        hintStyle: const TextStyle(
                            fontSize: 12.5, color: Color(0xFF94A3B8)),
                        prefixIcon: const Icon(Icons.search,
                            size: 18, color: Color(0xFF94A3B8)),
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 10),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide:
                              const BorderSide(color: Color(0xFFCBD5E1)),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        ChoiceChip(
                          label: Text(
                            'Hari Ini',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: hanyaHariIni
                                  ? Colors.white
                                  : KasirTheme.textDark,
                            ),
                          ),
                          selected: hanyaHariIni,
                          selectedColor: KasirTheme.navyPrimary,
                          showCheckmark: false,
                          onSelected: (_) =>
                              setStateDialog(() => hanyaHariIni = true),
                        ),
                        ChoiceChip(
                          label: Text(
                            'Semua Riwayat',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: !hanyaHariIni
                                  ? Colors.white
                                  : KasirTheme.textDark,
                            ),
                          ),
                          selected: !hanyaHariIni,
                          selectedColor: KasirTheme.navyPrimary,
                          showCheckmark: false,
                          onSelected: (_) =>
                              setStateDialog(() => hanyaHariIni = false),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: listTampil.isEmpty
                          ? Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.receipt_long_outlined,
                                      size: 40, color: Color(0xFF94A3B8)),
                                  const SizedBox(height: 10),
                                  Text(
                                    hanyaHariIni
                                        ? 'Belum ada transaksi hari ini'
                                        : 'Riwayat transaksi tidak ditemukan',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF334155)),
                                  ),
                                ],
                              ),
                            )
                          : ListView.separated(
                              itemCount: listTampil.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 10),
                              itemBuilder: (context, index) {
                                final nota = listTampil[index];
                                final refundNota =
                                    totalRefundUntukNota(nota.noNota);
                                final refundListNota = semuaRefund
                                    .where((r) => r.idLaporan == nota.noNota)
                                    .toList();

                                return InkWell(
                                  onTap: () => bukaDetailStrukReadOnly(
                                    context: context,
                                    nota: nota,
                                    profilToko: profilToko,
                                    onNotify: onNotify,
                                    bolehProsesRefund: bolehProsesRefund,
                                    namaKasirAktif: namaKasir,
                                    listRefundNota: refundListNota,
                                    onRefundSelesai: () async {
                                      final updatedRefund =
                                          await refundCtrl.ambilSemuaRefund();
                                      if (ctx.mounted) {
                                        setStateDialog(() {
                                          semuaRefund = updatedRefund;
                                        });
                                      }
                                      if (onRefundSelesai != null) {
                                        await onRefundSelesai();
                                      }
                                    },
                                  ),
                                  borderRadius: BorderRadius.circular(14),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 12, vertical: 11),
                                    decoration: BoxDecoration(
                                      color: KasirTheme.iceBgLight
                                          .withValues(alpha: 0.7),
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                          color: KasirTheme.iceSoft),
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                nota.noNota,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  fontFamily: 'monospace',
                                                  fontWeight: FontWeight.bold,
                                                  color: KasirTheme.navyPrimary,
                                                ),
                                              ),
                                              if (refundNota > 0) ...[
                                                const SizedBox(height: 3),
                                                Container(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                      horizontal: 6,
                                                      vertical: 2),
                                                  decoration: BoxDecoration(
                                                    color:
                                                        const Color(0xFFFEE2E2),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            5),
                                                  ),
                                                  child: Text(
                                                    'REFUND -${KasirTheme.formatRupiah(refundNota)}',
                                                    style: const TextStyle(
                                                      fontSize: 9.5,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      color: Color(0xFFDC2626),
                                                    ),
                                                  ),
                                                ),
                                              ],
                                              const SizedBox(height: 3),
                                              Text(
                                                nota.ringkasanItemText,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600,
                                                  color: Color(0xFF334155),
                                                ),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                KasirTheme.formatTanggalJam(
                                                    nota.tanggal),
                                                style: const TextStyle(
                                                    fontSize: 11,
                                                    color:
                                                        KasirTheme.textMuted),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.end,
                                          children: [
                                            Text(
                                              KasirTheme.formatRupiah(
                                                  (nota.totalBayar - refundNota)
                                                      .clamp(
                                                          0, nota.totalBayar)),
                                              style: const TextStyle(
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.bold,
                                                  color:
                                                      KasirTheme.orangeAccent),
                                            ),
                                            const SizedBox(height: 4),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 7,
                                                      vertical: 2),
                                              decoration: BoxDecoration(
                                                color: Colors.white,
                                                borderRadius:
                                                    BorderRadius.circular(6),
                                                border: Border.all(
                                                    color:
                                                        KasirTheme.iceBorder),
                                              ),
                                              child: Text(
                                                nota.metodeBayar,
                                                style: const TextStyle(
                                                    fontSize: 10.5,
                                                    fontWeight: FontWeight.bold,
                                                    color: KasirTheme
                                                        .navyPrimary),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(width: 2),
                                        const Icon(Icons.chevron_right_rounded,
                                            size: 19,
                                            color: KasirTheme.textMuted),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
              actions: [
                SizedBox(
                  width: double.infinity,
                  height: 42,
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(ctx),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: KasirTheme.navyPrimary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                    child: const Text('Tutup',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  static Future<void> bukaDetailStrukReadOnly({
    required BuildContext context,
    required LaporanModel nota,
    required TokoModel? profilToko,
    required void Function(String pesan, {bool isError}) onNotify,
    bool bolehProsesRefund = false,
    String namaKasirAktif = '',
    List<RefundModel> listRefundNota = const [],
    Future<void> Function()? onRefundSelesai,
  }) async {
    final namaUsaha = profilToko?.namaUsaha ?? 'Usaha Maju Bersama';
    final alamatUsaha = profilToko?.alamat ?? '';
    final telpUsaha = profilToko?.telepon ?? '';
    final subtotalAsli = nota.items.fold<int>(0, (sum, i) => sum + i.subtotal);
    final potongan = (subtotalAsli - nota.totalBayar).clamp(0, subtotalAsli);
    final totalRefundNota =
        listRefundNota.fold<int>(0, (sum, r) => sum + r.nominalRefund);
    final totalAkhir =
        (nota.totalBayar - totalRefundNota).clamp(0, nota.totalBayar);

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        titlePadding: const EdgeInsets.fromLTRB(18, 16, 12, 8),
        contentPadding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        actionsPadding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
        title: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Expanded(
              child: Text(
                'Detail & Cetak Ulang Struk',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.bold,
                    color: KasirTheme.textDark),
              ),
            ),
            IconButton(
              onPressed: () => Navigator.pop(ctx),
              icon: const Icon(Icons.close,
                  size: 20, color: KasirTheme.textMuted),
            ),
          ],
        ),
        content: SizedBox(
          width: 430,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: KasirTheme.iceBgLight,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: KasirTheme.iceBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildLogoTokoStruk(profilToko),
                      Text(
                        namaUsaha.toUpperCase(),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            fontSize: 14, fontWeight: FontWeight.bold),
                      ),
                      if (alamatUsaha.isNotEmpty)
                        Text(
                          alamatUsaha,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              fontSize: 11, color: KasirTheme.textMuted),
                        ),
                      if (telpUsaha.isNotEmpty)
                        Text(
                          'WA/Telp: $telpUsaha',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              fontSize: 11, color: KasirTheme.textMuted),
                        ),
                      const Divider(height: 20),
                      _barisStruk('No. Nota', nota.noNota, isBold: true),
                      const SizedBox(height: 4),
                      _barisStruk(
                          'Waktu', KasirTheme.formatTanggalJam(nota.tanggal)),
                      const SizedBox(height: 4),
                      _barisStruk('Kasir', nota.namaKasir),
                      const SizedBox(height: 4),
                      _barisStruk('Pelanggan', nota.namaPelanggan),
                      const Divider(height: 20),
                      ...nota.items.map(
                        (i) {
                          final qtyRefund = listRefundNota
                              .where((r) =>
                                  r.kodeProduk == i.kodeItem &&
                                  r.namaProduk == i.namaItem)
                              .fold<int>(0, (sum, r) => sum + r.qtyRefund);
                          final qtySisa = (i.qty - qtyRefund).clamp(0, i.qty);
                          final subtotalSisa = qtySisa * i.hargaJual;

                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Expanded(
                                  child: Text(
                                    '${qtySisa}x ${i.namaItem}'
                                    '${qtyRefund > 0 && qtySisa > 0 ? ' (awal ${i.qty}x)' : ''}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      decoration: qtySisa == 0
                                          ? TextDecoration.lineThrough
                                          : null,
                                      color: qtySisa == 0
                                          ? const Color(0xFF94A3B8)
                                          : const Color(0xFF334155),
                                    ),
                                  ),
                                ),
                                Text(
                                  KasirTheme.formatRupiah(subtotalSisa),
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    decoration: qtySisa == 0
                                        ? TextDecoration.lineThrough
                                        : null,
                                    color: qtySisa == 0
                                        ? const Color(0xFF94A3B8)
                                        : KasirTheme.textDark,
                                  ),
                                ),
                                if (bolehProsesRefund) ...[
                                  const SizedBox(width: 8),
                                  if (qtySisa > 0)
                                    InkWell(
                                      onTap: () async {
                                        Navigator.pop(ctx);
                                        final hasil =
                                            await showDialog<RefundModel>(
                                          context: context,
                                          builder: (_) => RefundDialog(
                                            idLaporan: nota.noNota,
                                            kodeProdukAwal: i.kodeItem,
                                            namaProdukAwal: i.namaItem,
                                            qtyMaksimal: qtySisa,
                                            hargaSatuanAwal: i.hargaJual,
                                            hppSatuanAwal: i.hargaModal,
                                            namaPetugas:
                                                namaKasirAktif.isNotEmpty
                                                    ? namaKasirAktif
                                                    : nota.namaKasir,
                                            defaultKembalikanStok:
                                                i.tipeItem != 'jasa',
                                          ),
                                        );
                                        if (hasil != null) {
                                          if (onRefundSelesai != null) {
                                            await onRefundSelesai();
                                          }
                                          onNotify(
                                            'Refund "${hasil.namaProduk}" (${hasil.qtyRefund} ${i.satuan}) berhasil diproses.',
                                          );
                                        }
                                      },
                                      borderRadius: BorderRadius.circular(7),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFFEF2F2),
                                          borderRadius:
                                              BorderRadius.circular(7),
                                          border: Border.all(
                                            color: const Color(0xFFFCA5A5),
                                          ),
                                        ),
                                        child: const Text(
                                          'Refund',
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.bold,
                                            color: Color(0xFFDC2626),
                                          ),
                                        ),
                                      ),
                                    )
                                  else
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFFEE2E2),
                                        borderRadius: BorderRadius.circular(7),
                                      ),
                                      child: const Text(
                                        'Habis',
                                        style: TextStyle(
                                          fontSize: 9.5,
                                          fontWeight: FontWeight.bold,
                                          color: Color(0xFFB91C1C),
                                        ),
                                      ),
                                    ),
                                ],
                              ],
                            ),
                          );
                        },
                      ),
                      if (listRefundNota.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEF2F2),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFFFCA5A5)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'RIWAYAT REFUND NOTA',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFFB91C1C),
                                ),
                              ),
                              const SizedBox(height: 4),
                              ...listRefundNota.map(
                                (r) => Padding(
                                  padding: const EdgeInsets.only(bottom: 3),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          '${r.namaProduk} (${r.qtyRefund}x) • ${r.alasan}',
                                          style: const TextStyle(
                                              fontSize: 10.5,
                                              color: Color(0xFF7F1D1D)),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        '-${KasirTheme.formatRupiah(r.nominalRefund)}',
                                        style: const TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.bold,
                                          color: Color(0xFFDC2626),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      if (nota.catatan.trim().isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: KasirTheme.orangeSoft,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: KasirTheme.orangeBorder),
                          ),
                          child: Text(
                            'Catatan: ${nota.catatan}',
                            style: const TextStyle(
                                fontSize: 11.5, color: Color(0xFF9A3412)),
                          ),
                        ),
                      ],
                      const Divider(height: 20),
                      if (potongan > 0) ...[
                        _barisStruk(
                            'Subtotal', KasirTheme.formatRupiah(subtotalAsli)),
                        const SizedBox(height: 4),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Diskon / Potongan',
                              style: TextStyle(
                                  fontSize: 12, color: Color(0xFFDC2626)),
                            ),
                            Text(
                              '- ${KasirTheme.formatRupiah(potongan)}',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFFDC2626),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                      ],
                      if (totalRefundNota > 0) ...[
                        _barisStruk(
                          'Total Refund',
                          '-${KasirTheme.formatRupiah(totalRefundNota)}',
                          valueColor: const Color(0xFFDC2626),
                        ),
                        const SizedBox(height: 4),
                      ],
                      _barisStruk(
                        'Total Bayar',
                        KasirTheme.formatRupiah(nota.totalBayar),
                        isBold: true,
                        fontSize: 13.5,
                      ),
                      if (totalRefundNota > 0) ...[
                        const SizedBox(height: 4),
                        _barisStruk(
                          'Total Akhir (Setelah Refund)',
                          KasirTheme.formatRupiah(totalAkhir),
                          isBold: true,
                          fontSize: 13,
                        ),
                      ],
                      const SizedBox(height: 4),
                      _barisStruk('Dibayar (${nota.metodeBayar})',
                          KasirTheme.formatRupiah(nota.uangDiterima)),
                      const SizedBox(height: 4),
                      _barisStruk('Kembalian',
                          KasirTheme.formatRupiah(nota.kembalian)),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                buildBarisAksiCetakStruk(
                  context: context,
                  nota: nota,
                  profilToko: profilToko,
                  onNotify: onNotify,
                ),
              ],
            ),
          ),
        ),
        actions: [
          SizedBox(
            width: double.infinity,
            height: 42,
            child: ElevatedButton(
              onPressed: () => Navigator.pop(ctx),
              style: ElevatedButton.styleFrom(
                backgroundColor: KasirTheme.navyPrimary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
              ),
              child: const Text('Tutup',
                  style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
    );
  }
}