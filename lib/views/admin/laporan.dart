import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../../controllers/laporan_controller.dart';
import '../../controllers/pengeluaran_controller.dart';
import '../../controllers/refund_controller.dart';
import '../../models/laporan_model.dart';
import '../../models/pengeluaran_model.dart';
import '../../models/refund_model.dart';
import '../../models/toko_model.dart';
import '../../services/sheets_sync_service.dart';
import 'widgets/refund_dialog.dart';

class AdminLaporanView extends StatefulWidget {
  final bool bolehProsesRefund;

  const AdminLaporanView({
    super.key,
    this.bolehProsesRefund = true,
  });

  @override
  State<AdminLaporanView> createState() => _AdminLaporanViewState();
}

class _AdminLaporanViewState extends State<AdminLaporanView> {
  final LaporanController _controller = LaporanController();
  final PengeluaranController _pengeluaranController = PengeluaranController();
  final RefundController _refundController = RefundController();

  List<LaporanModel> _semuaLaporan = [];
  List<PengeluaranModel> _semuaPengeluaran = [];
  List<RefundModel> _semuaRefund = [];
  TokoModel? _profilToko;
  bool _isLoading = true;
  bool _sedangEkspor = false;
  bool _hanyaCustomAtauPotongan = false;

  String? _notifPesan;
  bool _notifIsError = false;
  Timer? _notifTimer;

  final List<String> _namaBulanLengkap = const [
    'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
    'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'
  ];

  final List<String> _namaBulanSingkat = const [
    'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
    'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'
  ];

  @override
  void initState() {
    super.initState();
    _inisialisasiLaporan();
  }

  Future<void> _inisialisasiLaporan() async {
    await SheetsSyncService.instance.tarikDataDariSheets();
    if (mounted) {
      await _muatData();
    }
  }

  @override
  void dispose() {
    _notifTimer?.cancel();
    super.dispose();
  }

  Future<void> _muatData() async {
    setState(() => _isLoading = true);
    final list = await _controller.ambilSemuaLaporan();
    final listPengeluaran = await _pengeluaranController.ambilSemuaPengeluaran();
    final listRefund = await _refundController.ambilSemuaRefund();
    final profil = await _controller.ambilProfilToko();
    if (!mounted) return;
    setState(() {
      _semuaLaporan = list;
      _semuaPengeluaran = listPengeluaran;
      _semuaRefund = listRefund;
      _profilToko = profil;
      _isLoading = false;
    });
  }

  String get _tanggalHariIni {
    final now = DateTime.now();
    final bulan = _namaBulanLengkap[now.month - 1];
    return '${now.day} $bulan ${now.year}';
  }

  String _formatJamWib(DateTime dt) {
    final jam = dt.hour.toString().padLeft(2, '0');
    final mnt = dt.minute.toString().padLeft(2, '0');
    return '$jam:$mnt WIB';
  }

  String _formatTanggalJam(DateTime dt) {
    final bln = _namaBulanSingkat[dt.month - 1];
    final jam = dt.hour.toString().padLeft(2, '0');
    final mnt = dt.minute.toString().padLeft(2, '0');
    return '${dt.day} $bln ${dt.year} • $jam:$mnt WIB';
  }

  String _formatRupiah(int angka) {
    final prefix = angka < 0 ? '-Rp ' : 'Rp ';
    final str = angka.abs().toString();
    final buffer = StringBuffer();
    for (int i = 0; i < str.length; i++) {
      if (i > 0 && (str.length - i) % 3 == 0) buffer.write('.');
      buffer.write(str[i]);
    }
    return '$prefix$buffer';
  }

  int _hitungDiskonNota(LaporanModel nota) {
    final subtotalKotor = nota.komponenJasa + nota.komponenBarang;
    final selisih = subtotalKotor - nota.totalBayar;
    return selisih > 0 ? selisih : 0;
  }

  List<RefundModel> _refundUntukNota(String noNota) {
    return _semuaRefund.where((r) => r.idLaporan == noNota).toList();
  }

  int _totalNominalRefundNota(String noNota) {
    return _refundUntukNota(noNota).fold<int>(0, (sum, r) => sum + r.nominalRefund);
  }

  int _hitungLabaBersihNota(LaporanModel nota) {
    final refundNota = _refundUntukNota(nota.noNota);
    final totalUangKembali =
        refundNota.fold<int>(0, (sum, r) => sum + r.nominalRefund);
    final totalHppKembali = refundNota
        .where((r) => r.kembalikanStok)
        .fold<int>(0, (sum, r) => sum + r.hppRefund);
    return (nota.totalBayar - totalUangKembali) - (nota.totalModal - totalHppKembali);
  }

  int get _totalPengeluaranDanStokKeluar =>
      _semuaPengeluaran.fold<int>(0, (sum, e) => sum + e.nominal);

  int get _totalSemuaRefund =>
      _semuaRefund.fold<int>(0, (sum, r) => sum + r.nominalRefund);

  void _tampilkanNotif(String pesan, {bool isError = false}) {
    _notifTimer?.cancel();
    setState(() {
      _notifPesan = pesan;
      _notifIsError = isError;
    });
    _notifTimer = Timer(const Duration(milliseconds: 4200), () {
      if (mounted) setState(() => _notifPesan = null);
    });
  }

  List<LaporanModel> get _laporanTersaring {
    if (!_hanyaCustomAtauPotongan) return _semuaLaporan;
    return _semuaLaporan
        .where((e) => e.memilikiJasaCustomAtauCatatan || _hitungDiskonNota(e) > 0)
        .toList();
  }

  Future<void> _prosesEksporExcel() async {
    if (_sedangEkspor) return;
    setState(() => _sedangEkspor = true);
    try {
      final hasil = await _controller.eksporLaporanExcel(
        _laporanTersaring,
        profilToko: _profilToko,
      );
      if (!mounted || hasil == null) return;
      if (hasil.startsWith('SUKSES:')) {
        final path = hasil.replaceFirst('SUKSES:', '');
        _tampilkanNotif('Laporan Excel (.xlsx) berhasil disimpan ke: $path');
      } else {
        _tampilkanNotif(hasil, isError: true);
      }
    } finally {
      if (mounted) setState(() => _sedangEkspor = false);
    }
  }

  Future<void> _prosesEksporPdf() async {
    if (_sedangEkspor) return;
    setState(() => _sedangEkspor = true);
    try {
      final hasil = await _controller.eksporLaporanPdf(
        _laporanTersaring,
        profilToko: _profilToko,
      );
      if (!mounted || hasil == null) return;
      if (hasil.startsWith('SUKSES:')) {
        final path = hasil.replaceFirst('SUKSES:', '');
        _tampilkanNotif('Laporan PDF berhasil disimpan ke: $path');
      } else {
        _tampilkanNotif(hasil, isError: true);
      }
    } finally {
      if (mounted) setState(() => _sedangEkspor = false);
    }
  }

  Future<void> _bukaDialogRefundItem({
    required LaporanModel nota,
    required DetailLaporanModel item,
  }) async {
    final sudahDirefundQty = _refundUntukNota(nota.noNota)
        .where((r) =>
            r.kodeProduk == item.kodeItem && r.namaProduk == item.namaItem)
        .fold<int>(0, (sum, r) => sum + r.qtyRefund);
    final sisaQty = item.qty - sudahDirefundQty;

    if (sisaQty <= 0) {
      _tampilkanNotif(
        'Item "${item.namaItem}" pada nota ini sudah direfund seluruhnya.',
        isError: true,
      );
      return;
    }

    final hasil = await showDialog<RefundModel>(
      context: context,
      builder: (_) => RefundDialog(
        idLaporan: nota.noNota,
        kodeProdukAwal: item.kodeItem,
        namaProdukAwal: item.namaItem,
        qtyMaksimal: sisaQty,
        hargaSatuanAwal: item.hargaJual,
        hppSatuanAwal: item.hargaModal,
        namaPetugas: nota.namaKasir,
        defaultKembalikanStok: item.tipeItem != 'jasa',
      ),
    );

    if (hasil != null && mounted) {
      await _muatData();
      _tampilkanNotif(
        'Refund "${hasil.namaProduk}" (${hasil.qtyRefund} ${item.satuan}) berhasil diproses.',
      );
    }
  }

  Future<void> _bukaDetailNota(LaporanModel nota) async {
    final namaUsaha = _profilToko?.namaUsaha ?? 'Usaha Maju Bersama';
    final alamatUsaha = _profilToko?.alamat ?? '';
    final telpUsaha = _profilToko?.telepon ?? '';
    final diskonNota = _hitungDiskonNota(nota);
    final listRefundNota = _refundUntukNota(nota.noNota);
    final totalRefundNota = _totalNominalRefundNota(nota.noNota);
    final totalBayarSetelahRefund =
        (nota.totalBayar - totalRefundNota).clamp(0, nota.totalBayar);
    final hppKembaliNota = listRefundNota
        .where((r) => r.kembalikanStok)
        .fold<int>(0, (sum, r) => sum + r.hppRefund);
    final totalModalAkhir =
        (nota.totalModal - hppKembaliNota).clamp(0, nota.totalModal);
    final labaBersih = _hitungLabaBersihNota(nota);

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        titlePadding: const EdgeInsets.fromLTRB(20, 16, 12, 6),
        contentPadding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
        actionsPadding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        title: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Expanded(
              child: Text(
                'Detail Nota & Rincian Transaksi',
                style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold, color: Color(0xFF0A0A0A)),
              ),
            ),
            IconButton(
              onPressed: () => Navigator.pop(ctx),
              icon: const Icon(Icons.close, size: 20, color: Color(0xFF64748B)),
            ),
          ],
        ),
        content: SizedBox(
          width: 480,
          child: SingleChildScrollView(
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    namaUsaha.toUpperCase(),
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                  ),
                  if (alamatUsaha.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      alamatUsaha,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                    ),
                  ],
                  if (telpUsaha.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      'Telp/WA: $telpUsaha',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                    ),
                  ],
                  const SizedBox(height: 12),
                  const Divider(height: 1, color: Color(0xFFCBD5E1)),
                  const SizedBox(height: 10),

                  _barisInfo('No. Nota', nota.noNota, isBold: true),
                  const SizedBox(height: 5),
                  _barisInfo('Waktu Transaksi', _formatTanggalJam(nota.tanggal)),
                  const SizedBox(height: 5),
                  _barisInfo('Kasir', nota.namaKasir),
                  const SizedBox(height: 5),
                  _barisInfo('Pelanggan', nota.namaPelanggan),
                  const SizedBox(height: 5),
                  _barisInfo('Metode Bayar', nota.metodeBayar),

                  const SizedBox(height: 12),
                  const Divider(height: 1, color: Color(0xFFCBD5E1)),
                  const SizedBox(height: 12),

                  const Text(
                    'RINCIAN JASA & PRODUK',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF64748B)),
                  ),
                  const SizedBox(height: 10),
                  ...nota.items.map(
                    (item) {
                      final qtyRefund = listRefundNota
                          .where((r) =>
                              r.kodeProduk == item.kodeItem &&
                              r.namaProduk == item.namaItem)
                          .fold<int>(0, (sum, r) => sum + r.qtyRefund);
                      final qtySisa = (item.qty - qtyRefund).clamp(0, item.qty);
                      final subtotalSisa = qtySisa * item.hargaJual;

                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.only(bottom: 10),
                        decoration: const BoxDecoration(
                          border: Border(
                            bottom: BorderSide(color: Color(0xFFE2E8F0)),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.namaItem,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                height: 1.35,
                                decoration: qtySisa == 0
                                    ? TextDecoration.lineThrough
                                    : null,
                                color: qtySisa == 0
                                    ? const Color(0xFF94A3B8)
                                    : const Color(0xFF0F172A),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    '$qtySisa ${item.satuan} x ${_formatRupiah(item.hargaJual)}'
                                    '${qtyRefund > 0 && qtySisa > 0 ? ' (awal ${item.qty})' : ''}',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      decoration: qtySisa == 0
                                          ? TextDecoration.lineThrough
                                          : null,
                                      color: qtySisa == 0
                                          ? const Color(0xFFDC2626)
                                          : const Color(0xFF64748B),
                                    ),
                                  ),
                                ),
                                Text(
                                  _formatRupiah(subtotalSisa),
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.bold,
                                    decoration: qtySisa == 0
                                        ? TextDecoration.lineThrough
                                        : null,
                                    color: qtySisa == 0
                                        ? const Color(0xFF94A3B8)
                                        : const Color(0xFF0F172A),
                                  ),
                                ),
                                if (widget.bolehProsesRefund) ...[
                                  const SizedBox(width: 8),
                                  if (qtySisa > 0)
                                    InkWell(
                                      onTap: () {
                                        Navigator.pop(ctx);
                                        _bukaDialogRefundItem(
                                          nota: nota,
                                          item: item,
                                        );
                                      },
                                      borderRadius: BorderRadius.circular(8),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 9,
                                          vertical: 5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFFEF2F2),
                                          borderRadius:
                                              BorderRadius.circular(8),
                                          border: Border.all(
                                            color: const Color(0xFFFCA5A5),
                                          ),
                                        ),
                                        child: const Text(
                                          'Refund',
                                          style: TextStyle(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.bold,
                                            color: Color(0xFFDC2626),
                                          ),
                                        ),
                                      ),
                                    )
                                  else
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFFEE2E2),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: const Text(
                                        'Habis Direfund',
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                          color: Color(0xFFB91C1C),
                                        ),
                                      ),
                                    ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  ),

                  if (listRefundNota.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF2F2),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFFCA5A5)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'RIWAYAT REFUND NOTA',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFFB91C1C),
                            ),
                          ),
                          const SizedBox(height: 6),
                          ...listRefundNota.map(
                            (r) => Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Text(
                                      '${r.namaProduk} (${r.qtyRefund}x) • ${r.alasan} [${r.kembalikanStok ? 'Stok kembali' : 'Stok tidak kembali'}]',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: Color(0xFF7F1D1D),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    '-${_formatRupiah(r.nominalRefund)}',
                                    style: const TextStyle(
                                      fontSize: 11.5,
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
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFFBEB),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFFDE68A)),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.edit_note_rounded, size: 17, color: Color(0xFFD97706)),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              nota.catatan,
                              style: const TextStyle(fontSize: 12, color: Color(0xFF92400E)),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 8),
                  _barisInfo('Komponen Jasa', _formatRupiah(nota.komponenJasa)),
                  const SizedBox(height: 4),
                  _barisInfo('Komponen Barang', _formatRupiah(nota.komponenBarang)),
                  if (diskonNota > 0) ...[
                    const SizedBox(height: 4),
                    _barisInfo(
                      'Diskon / Potongan',
                      '-${_formatRupiah(diskonNota)}',
                      valueColor: const Color(0xFFD97706),
                    ),
                  ],
                  if (totalRefundNota > 0) ...[
                    const SizedBox(height: 4),
                    _barisInfo(
                      'Total Refund',
                      '-${_formatRupiah(totalRefundNota)}',
                      valueColor: const Color(0xFFDC2626),
                    ),
                  ],
                  const SizedBox(height: 8),
                  _barisInfo('Total Bayar', _formatRupiah(nota.totalBayar), isBold: true, fontSize: 14),
                  if (totalRefundNota > 0) ...[
                    const SizedBox(height: 4),
                    _barisInfo(
                      'Total Akhir (Setelah Refund)',
                      _formatRupiah(totalBayarSetelahRefund),
                      isBold: true,
                      fontSize: 13.5,
                      valueColor: const Color(0xFF0F172A),
                    ),
                  ],
                  const SizedBox(height: 4),
                  _barisInfo('Uang Diterima', _formatRupiah(nota.uangDiterima)),
                  const SizedBox(height: 4),
                  _barisInfo('Kembalian', _formatRupiah(nota.kembalian)),

                  const SizedBox(height: 10),
                  const Divider(height: 1, color: Color(0xFFCBD5E1)),
                  const SizedBox(height: 10),
                  _barisInfo('Total Modal (HPP)', _formatRupiah(totalModalAkhir)),
                  const SizedBox(height: 4),
                  _barisInfo(
                    'Laba Penjualan Nota',
                    _formatRupiah(labaBersih),
                    isBold: true,
                    fontSize: 13,
                    valueColor: labaBersih >= 0 ? const Color(0xFF059669) : const Color(0xFFDC2626),
                  ),
                ],
              ),
            ),
          ),
        ),
        actions: [
          Row(
            children: [
              if (nota.id != null) ...[
                Expanded(
                  child: SizedBox(
                    height: 40,
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        Navigator.pop(ctx);
                        await SheetsSyncService.instance.tarikDataDariSheets(paksa: true);
                        await _controller.hapusNota(nota.id!);
                        await _muatData();
                        _tampilkanNotif('Nota "${nota.noNota}" berhasil dihapus.', isError: true);
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFFDC2626),
                        side: const BorderSide(color: Color(0xFFFECACA)),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      icon: const Icon(Icons.delete_outline_rounded, size: 16),
                      label: const Text('Hapus Nota', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: SizedBox(
                  height: 40,
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(ctx),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF3C4E4C),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    child: const Text('Tutup', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _barisInfo(
    String label,
    String value, {
    bool isBold = false,
    double fontSize = 12,
    Color? valueColor,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(fontSize: fontSize, color: const Color(0xFF64748B))),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: fontSize,
              fontWeight: isBold ? FontWeight.bold : FontWeight.w600,
              color: valueColor ?? const Color(0xFF0F172A),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSummaryKpiSection(List<LaporanModel> listTampil, {required bool isCompact}) {
    final totalOmzetKotor = listTampil.fold<int>(0, (sum, e) => sum + e.totalBayar);
    final totalOmzet = totalOmzetKotor - _totalSemuaRefund;
    final totalJasa = listTampil.fold<int>(0, (sum, e) => sum + e.komponenJasa);
    final totalBarang = listTampil.fold<int>(0, (sum, e) => sum + e.komponenBarang);
    final labaPenjualan = listTampil.fold<int>(0, (sum, e) => sum + _hitungLabaBersihNota(e));
    final totalBiaya = _totalPengeluaranDanStokKeluar;
    final labaBersihRiil = labaPenjualan - totalBiaya;

    final cards = [
      _buildKpiCard(
        label: 'Total Omzet Bersih',
        nilai: _formatRupiah(totalOmzet),
        icon: Icons.payments_outlined,
        accentColor: const Color(0xFF0F172A),
        bgIcon: const Color(0xFFF1F5F9),
        isCompact: isCompact,
      ),
      _buildKpiCard(
        label: 'Jasa / Barang',
        nilai: '${_formatRupiah(totalJasa)} / ${_formatRupiah(totalBarang)}',
        icon: Icons.handyman_outlined,
        accentColor: const Color(0xFF0284C7),
        bgIcon: const Color(0xFFE0F2FE),
        isCompact: isCompact,
      ),
      _buildKpiCard(
        label: isCompact ? 'Pengeluaran' : 'Pengeluaran & Stok Keluar',
        nilai: '-${_formatRupiah(totalBiaya)}',
        icon: Icons.trending_down_rounded,
        accentColor: const Color(0xFFDC2626),
        bgIcon: const Color(0xFFFEF2F2),
        isCompact: isCompact,
      ),
      _buildKpiCard(
        label: 'Laba Bersih Riil',
        nilai: _formatRupiah(labaBersihRiil),
        icon: Icons.trending_up_rounded,
        accentColor: labaBersihRiil >= 0 ? const Color(0xFF059669) : const Color(0xFFDC2626),
        bgIcon: labaBersihRiil >= 0 ? const Color(0xFFECFDF5) : const Color(0xFFFEF2F2),
        isCompact: isCompact,
      ),
    ];

    if (isCompact) {
      return Column(
        children: [
          Row(
            children: [
              Expanded(child: cards[0]),
              const SizedBox(width: 10),
              Expanded(child: cards[1]),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: cards[2]),
              const SizedBox(width: 10),
              Expanded(child: cards[3]),
            ],
          ),
        ],
      );
    }

    return Row(
      children: [
        Expanded(child: cards[0]),
        const SizedBox(width: 14),
        Expanded(child: cards[1]),
        const SizedBox(width: 14),
        Expanded(child: cards[2]),
        const SizedBox(width: 14),
        Expanded(child: cards[3]),
      ],
    );
  }

  Widget _buildKpiCard({
    required String label,
    required String nilai,
    required IconData icon,
    required Color accentColor,
    required Color bgIcon,
    bool isCompact = false,
  }) {
    if (isCompact) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE2E8F0)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.02),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: bgIcon,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(icon, size: 15, color: accentColor),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFF64748B),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                nilai,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: accentColor,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: bgIcon,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 19, color: accentColor),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF64748B),
                  ),
                ),
                const SizedBox(height: 3),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    nilai,
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.bold,
                      color: accentColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Kartu Riwayat Nota khusus layar HP / sempit (< 960 px)
  Widget _buildMobileNotaCard(LaporanModel nota) {
    final diskonNota = _hitungDiskonNota(nota);
    final refundNota = _totalNominalRefundNota(nota.noNota);
    final labaBersih = _hitungLabaBersihNota(nota);

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: () => _bukaDetailNota(nota),
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE2E8F0)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.03),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          nota.noNota,
                          style: const TextStyle(
                            fontSize: 13,
                            fontFamily: 'monospace',
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        if (refundNota > 0)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEE2E2),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              'REFUND -${_formatRupiah(refundNota)}',
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFFDC2626),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      _formatJamWib(nota.tanggal),
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF64748B),
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 10),

              Text(
                nota.ringkasanItemText,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.bold,
                  height: 1.35,
                  color: Color(0xFF0F172A),
                ),
              ),

              if (nota.catatan.trim().isNotEmpty) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFFBEB),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFFDE68A)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(top: 1),
                        child: Icon(Icons.edit_square, size: 14, color: Color(0xFFD97706)),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          nota.catatan,
                          style: const TextStyle(fontSize: 12, height: 1.3, color: Color(0xFF78350F)),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 12),

              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFF1F5F9)),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Jasa', style: TextStyle(fontSize: 10.5, color: Color(0xFF64748B))),
                              const SizedBox(height: 2),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  _formatRupiah(nota.komponenJasa),
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF0284C7),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Barang', style: TextStyle(fontSize: 10.5, color: Color(0xFF64748B))),
                              const SizedBox(height: 2),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  _formatRupiah(nota.komponenBarang),
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF4F46E5),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              const Text('Diskon', style: TextStyle(fontSize: 10.5, color: Color(0xFF64748B))),
                              const SizedBox(height: 2),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerRight,
                                child: Text(
                                  diskonNota > 0 ? '-${_formatRupiah(diskonNota)}' : 'Rp 0',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.bold,
                                    color: diskonNota > 0 ? const Color(0xFFD97706) : const Color(0xFF94A3B8),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Divider(height: 1, color: Color(0xFFE2E8F0)),
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Total Bayar', style: TextStyle(fontSize: 10.5, color: Color(0xFF64748B))),
                              const SizedBox(height: 2),
                              Text(
                                _formatRupiah(nota.totalBayar - refundNota),
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              const Text('Laba Nota', style: TextStyle(fontSize: 10.5, color: Color(0xFF64748B))),
                              const SizedBox(height: 2),
                              Text(
                                _formatRupiah(labaBersih),
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.bold,
                                  color: labaBersih >= 0 ? const Color(0xFF059669) : const Color(0xFFDC2626),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final listTampil = _laporanTersaring;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompact = constraints.maxWidth < 960;

        final btnEksporExcel = SizedBox(
          height: 42,
          child: ElevatedButton.icon(
            onPressed: _sedangEkspor ? null : _prosesEksporExcel,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0D9468),
              foregroundColor: Colors.white,
              elevation: 0,
              padding: EdgeInsets.symmetric(horizontal: isCompact ? 12 : 16),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            icon: const Icon(Icons.table_chart_outlined, size: 17),
            label: Text(
              isCompact ? 'Ekspor Excel' : 'Ekspor Excel (.xlsx)',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
            ),
          ),
        );

        final btnEksporPdf = SizedBox(
          height: 42,
          child: ElevatedButton.icon(
            onPressed: _sedangEkspor ? null : _prosesEksporPdf,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFBE123C),
              foregroundColor: Colors.white,
              elevation: 0,
              padding: EdgeInsets.symmetric(horizontal: isCompact ? 12 : 16),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            icon: const Icon(Icons.picture_as_pdf_outlined, size: 17),
            label: const Text(
              'Ekspor PDF',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
            ),
          ),
        );

        final notifBanner = AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          child: _notifPesan == null
              ? const SizedBox.shrink()
              : Container(
                  key: ValueKey(_notifPesan),
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  decoration: BoxDecoration(
                    color: _notifIsError ? const Color(0xFFFEF2F2) : const Color(0xFFECFDF5),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _notifIsError ? const Color(0xFFFCA5A5) : const Color(0xFF6EE7B7),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        _notifIsError ? Icons.info_outline_rounded : Icons.check_circle_outline_rounded,
                        size: 18,
                        color: _notifIsError ? const Color(0xFFDC2626) : const Color(0xFF059669),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _notifPesan!,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: _notifIsError ? const Color(0xFF991B1B) : const Color(0xFF065F46),
                          ),
                        ),
                      ),
                      InkWell(
                        onTap: () => setState(() => _notifPesan = null),
                        child: Icon(
                          Icons.close_rounded,
                          size: 16,
                          color: _notifIsError ? const Color(0xFFDC2626) : const Color(0xFF059669),
                        ),
                      ),
                    ],
                  ),
                ),
        );

        final filterCheckboxRow = InkWell(
          onTap: () => setState(() => _hanyaCustomAtauPotongan = !_hanyaCustomAtauPotongan),
          borderRadius: BorderRadius.circular(6),
          child: Row(
            mainAxisSize: isCompact ? MainAxisSize.max : MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(
                width: 20,
                height: 20,
                child: Checkbox(
                  value: _hanyaCustomAtauPotongan,
                  activeColor: const Color(0xFF4F46E5),
                  side: const BorderSide(color: Color(0xFF94A3B8), width: 1.5),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                  onChanged: (val) => setState(() => _hanyaCustomAtauPotongan = val ?? false),
                ),
              ),
              const SizedBox(width: 8),
              if (isCompact)
                const Expanded(
                  child: Text(
                    'Hanya tampilkan transaksi dengan Jasa Custom / Diskon / Catatan',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFF334155),
                    ),
                  ),
                )
              else
                const Text(
                  'Hanya tampilkan transaksi dengan Jasa Custom / Diskon / Catatan',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF334155),
                  ),
                ),
            ],
          ),
        );

        // ============================================================
        // MODE HP / LAYAR SEMPIT (< 960 px): Kartu Riwayat Nota
        // ============================================================
        if (isCompact) {
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Laporan Keuangan & Riwayat Nota',
                  style: TextStyle(
                    fontSize: 18.5,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF0A0A0A),
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(Icons.calendar_today_outlined, size: 15, color: Color(0xFF334155)),
                    const SizedBox(width: 6),
                    Text(
                      _tanggalHariIni,
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: Color(0xFF334155)),
                    ),
                  ],
                ),

                const SizedBox(height: 14),
                _buildSummaryKpiSection(listTampil, isCompact: true),
                const SizedBox(height: 14),

                // Kartu Rekapitulasi & Ekspor Excel / PDF
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.03),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Rekapitulasi Nota & Catatan Transaksi',
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0A0A0A),
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Unduh rekap rincian pembayaran, omzet, dan laba bersih riil dalam format Excel atau PDF.',
                        style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(child: btnEksporExcel),
                          const SizedBox(width: 10),
                          Expanded(child: btnEksporPdf),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),
                notifBanner,

                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Daftar Transaksi Tercatat',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      const SizedBox(height: 10),
                      filterCheckboxRow,
                    ],
                  ),
                ),

                const SizedBox(height: 12),

                if (_isLoading)
                  const Padding(
                    padding: EdgeInsets.all(32),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (listTampil.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(28),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Column(
                      children: [
                        Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            color: const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Icon(Icons.receipt_long_outlined, size: 26, color: Color(0xFF64748B)),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _hanyaCustomAtauPotongan
                              ? 'Tidak Ada Transaksi Khusus'
                              : 'Belum Ada Riwayat Nota Tercatat',
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.bold, color: Color(0xFF0A0A0A)),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Setiap pembayaran di Kasir POS akan otomatis muncul di sini.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                        ),
                      ],
                    ),
                  )
                else
                  ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: listTampil.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, index) => _buildMobileNotaCard(listTampil[index]),
                  ),
              ],
            ),
          );
        }

        // ============================================================
        // MODE TABLET & DESKTOP (>= 960 px): Tabel 8 Kolom Terperinci
        // ============================================================
        final targetHeight = constraints.maxHeight > 720 ? constraints.maxHeight : 720.0;

        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(32, 26, 32, 28),
          child: SizedBox(
            height: targetHeight - 54,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 1. HEADER ATAS
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Laporan Keuangan & Riwayat Nota',
                      style: TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0A0A0A),
                      ),
                    ),
                    Row(
                      children: [
                        const Icon(Icons.calendar_today_outlined, size: 17, color: Color(0xFF334155)),
                        const SizedBox(width: 8),
                        Text(
                          _tanggalHariIni,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: Color(0xFF334155),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),

                const SizedBox(height: 16),

                // 2. KARTU RINGKASAN KPI
                _buildSummaryKpiSection(listTampil, isCompact: false),

                const SizedBox(height: 16),

                // 3. KARTU REKAPITULASI & TOMBOL EKSPOR EXCEL / PDF
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.03),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Rekapitulasi Nota & Catatan Transaksi',
                              style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF0A0A0A),
                              ),
                            ),
                            SizedBox(height: 4),
                            Text(
                              'Unduh rekap rincian pembayaran, omzet, dan laba bersih riil dalam format Excel atau PDF',
                              style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 16),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          btnEksporExcel,
                          const SizedBox(width: 10),
                          btnEksporPdf,
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),
                notifBanner,

                // 4. KARTU TABEL DAFTAR TRANSAKSI TERCATAT (8 KOLOM)
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.03),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Daftar Transaksi Tercatat',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                              filterCheckboxRow,
                            ],
                          ),
                        ),
                        const Divider(height: 1, color: Color(0xFFE2E8F0)),

                        // Header 8 Kolom Tabel
                        Container(
                          color: const Color(0xFFF8FAFC),
                          padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 20),
                          child: const Row(
                            children: [
                              Expanded(
                                flex: 22,
                                child: Text(
                                  'NO. NOTA &\nWAKTU',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 0.3,
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                              ),
                              Expanded(
                                flex: 32,
                                child: Text(
                                  'RINCIAN JASA/PRODUK',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 0.3,
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                              ),
                              Expanded(
                                flex: 30,
                                child: Text(
                                  'CATATAN KASIR',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 0.3,
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                              ),
                              Expanded(
                                flex: 15,
                                child: Align(
                                  alignment: Alignment.centerRight,
                                  child: Text(
                                    'KOMPONEN\nJASA',
                                    textAlign: TextAlign.right,
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.bold,
                                      letterSpacing: 0.3,
                                      color: Color(0xFF64748B),
                                    ),
                                  ),
                                ),
                              ),
                              Expanded(
                                flex: 16,
                                child: Align(
                                  alignment: Alignment.centerRight,
                                  child: Text(
                                    'KOMPONEN\nBARANG',
                                    textAlign: TextAlign.right,
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.bold,
                                      letterSpacing: 0.3,
                                      color: Color(0xFF64748B),
                                    ),
                                  ),
                                ),
                              ),
                              Expanded(
                                flex: 15,
                                child: Align(
                                  alignment: Alignment.centerRight,
                                  child: Text(
                                    'DISKON /\nPOTONGAN',
                                    textAlign: TextAlign.right,
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.bold,
                                      letterSpacing: 0.3,
                                      color: Color(0xFF64748B),
                                    ),
                                  ),
                                ),
                              ),
                              Expanded(
                                flex: 16,
                                child: Align(
                                  alignment: Alignment.centerRight,
                                  child: Text(
                                    'TOTAL\nBAYAR',
                                    textAlign: TextAlign.right,
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.bold,
                                      letterSpacing: 0.3,
                                      color: Color(0xFF64748B),
                                    ),
                                  ),
                                ),
                              ),
                              Expanded(
                                flex: 16,
                                child: Align(
                                  alignment: Alignment.centerRight,
                                  child: Text(
                                    'LABA\nNOTA',
                                    textAlign: TextAlign.right,
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.bold,
                                      letterSpacing: 0.3,
                                      color: Color(0xFF64748B),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Divider(height: 1, color: Color(0xFFE2E8F0)),

                        // Isi Daftar Nota
                        Expanded(
                          child: _isLoading
                              ? const Center(child: CircularProgressIndicator())
                              : listTampil.isEmpty
                                  ? Center(
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Container(
                                            width: 56,
                                            height: 56,
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFF1F5F9),
                                              borderRadius: BorderRadius.circular(14),
                                            ),
                                            child: const Icon(Icons.receipt_long_outlined, size: 28, color: Color(0xFF64748B)),
                                          ),
                                          const SizedBox(height: 14),
                                          Text(
                                            _hanyaCustomAtauPotongan
                                                ? 'Tidak Ada Transaksi dengan Jasa Custom / Diskon / Catatan'
                                                : 'Belum Ada Riwayat Nota Tercatat',
                                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF0A0A0A)),
                                          ),
                                          const SizedBox(height: 4),
                                          const Text(
                                            'Setiap pembayaran yang diselesaikan di layar Kasir POS akan otomatis muncul di sini.',
                                            style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
                                          ),
                                        ],
                                      ),
                                    )
                                  : ListView.separated(
                                      itemCount: listTampil.length,
                                      separatorBuilder: (_, _) => const Divider(height: 1, color: Color(0xFFF1F5F9)),
                                      itemBuilder: (context, index) {
                                        final nota = listTampil[index];
                                        final diskonNota = _hitungDiskonNota(nota);
                                        final refundNota = _totalNominalRefundNota(nota.noNota);
                                        final labaBersih = _hitungLabaBersihNota(nota);

                                        return Material(
                                          color: Colors.white,
                                          child: InkWell(
                                            onTap: () => _bukaDetailNota(nota),
                                            hoverColor: const Color(0xFFF8FAFC),
                                            child: Padding(
                                              padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 20),
                                              child: Row(
                                                crossAxisAlignment: CrossAxisAlignment.center,
                                                children: [
                                                  Expanded(
                                                    flex: 22,
                                                    child: Padding(
                                                      padding: const EdgeInsets.only(right: 8),
                                                      child: Column(
                                                        crossAxisAlignment: CrossAxisAlignment.start,
                                                        children: [
                                                          Text(
                                                            nota.noNota,
                                                            style: const TextStyle(
                                                              fontSize: 12,
                                                              fontWeight: FontWeight.bold,
                                                              color: Color(0xFF0F172A),
                                                            ),
                                                          ),
                                                          const SizedBox(height: 4),
                                                          Text(
                                                            '${_formatJamWib(nota.tanggal)} • ${nota.metodeBayar}',
                                                            style: const TextStyle(
                                                              fontSize: 11,
                                                              color: Color(0xFF94A3B8),
                                                            ),
                                                          ),
                                                          if (refundNota > 0) ...[
                                                            const SizedBox(height: 4),
                                                            Container(
                                                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                              decoration: BoxDecoration(
                                                                color: const Color(0xFFFEE2E2),
                                                                borderRadius: BorderRadius.circular(5),
                                                              ),
                                                              child: Text(
                                                                'REFUND -${_formatRupiah(refundNota)}',
                                                                style: const TextStyle(
                                                                  fontSize: 9.5,
                                                                  fontWeight: FontWeight.bold,
                                                                  color: Color(0xFFDC2626),
                                                                ),
                                                              ),
                                                            ),
                                                          ],
                                                        ],
                                                      ),
                                                    ),
                                                  ),
                                                  Expanded(
                                                    flex: 32,
                                                    child: Padding(
                                                      padding: const EdgeInsets.only(right: 12),
                                                      child: Text(
                                                        nota.ringkasanItemText,
                                                        style: const TextStyle(
                                                          fontSize: 12.5,
                                                          fontWeight: FontWeight.bold,
                                                          height: 1.35,
                                                          color: Color(0xFF0F172A),
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                  Expanded(
                                                    flex: 30,
                                                    child: Padding(
                                                      padding: const EdgeInsets.only(right: 12),
                                                      child: nota.catatan.trim().isNotEmpty
                                                          ? Container(
                                                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                                              decoration: BoxDecoration(
                                                                color: const Color(0xFFFFFBEB),
                                                                borderRadius: BorderRadius.circular(10),
                                                                border: Border.all(color: const Color(0xFFFDE68A)),
                                                              ),
                                                              child: Row(
                                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                                children: [
                                                                  const Padding(
                                                                    padding: EdgeInsets.only(top: 1),
                                                                    child: Icon(
                                                                      Icons.edit_square,
                                                                      size: 13,
                                                                      color: Color(0xFFD97706),
                                                                    ),
                                                                  ),
                                                                  const SizedBox(width: 6),
                                                                  Expanded(
                                                                    child: Text(
                                                                      nota.catatan,
                                                                      style: const TextStyle(
                                                                        fontSize: 11.5,
                                                                        height: 1.35,
                                                                        color: Color(0xFF78350F),
                                                                      ),
                                                                    ),
                                                                  ),
                                                                ],
                                                              ),
                                                            )
                                                          : const Text(
                                                              'Tidak ada catatan khusus',
                                                              style: TextStyle(
                                                                fontSize: 11.5,
                                                                fontStyle: FontStyle.italic,
                                                                color: Color(0xFF94A3B8),
                                                              ),
                                                            ),
                                                    ),
                                                  ),
                                                  Expanded(
                                                    flex: 15,
                                                    child: Align(
                                                      alignment: Alignment.centerRight,
                                                      child: Text(
                                                        _formatRupiah(nota.komponenJasa),
                                                        style: const TextStyle(
                                                          fontSize: 12.5,
                                                          fontWeight: FontWeight.bold,
                                                          color: Color(0xFF0284C7),
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                  Expanded(
                                                    flex: 16,
                                                    child: Align(
                                                      alignment: Alignment.centerRight,
                                                      child: Text(
                                                        _formatRupiah(nota.komponenBarang),
                                                        style: const TextStyle(
                                                          fontSize: 12.5,
                                                          fontWeight: FontWeight.bold,
                                                          color: Color(0xFF4F46E5),
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                  Expanded(
                                                    flex: 15,
                                                    child: Align(
                                                      alignment: Alignment.centerRight,
                                                      child: Text(
                                                        diskonNota > 0 ? '-${_formatRupiah(diskonNota)}' : 'Rp 0',
                                                        style: TextStyle(
                                                          fontSize: 12.5,
                                                          fontWeight: FontWeight.bold,
                                                          color: diskonNota > 0
                                                              ? const Color(0xFFD97706)
                                                              : const Color(0xFF94A3B8),
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                  Expanded(
                                                    flex: 16,
                                                    child: Align(
                                                      alignment: Alignment.centerRight,
                                                      child: Text(
                                                        _formatRupiah(nota.totalBayar - refundNota),
                                                        style: const TextStyle(
                                                          fontSize: 13,
                                                          fontWeight: FontWeight.bold,
                                                          color: Color(0xFF0F172A),
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                  Expanded(
                                                    flex: 16,
                                                    child: Align(
                                                      alignment: Alignment.centerRight,
                                                      child: Text(
                                                        _formatRupiah(labaBersih),
                                                        style: TextStyle(
                                                          fontSize: 13,
                                                          fontWeight: FontWeight.bold,
                                                          color: labaBersih >= 0
                                                              ? const Color(0xFF059669)
                                                              : const Color(0xFFDC2626),
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}