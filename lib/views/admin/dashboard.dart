import 'package:material_ui/material_ui.dart';
import '../../controllers/laporan_controller.dart';
import '../../controllers/pembelian_controller.dart';
import '../../controllers/pengeluaran_controller.dart';
import '../../controllers/stok_controller.dart';
import '../../models/laporan_model.dart';
import '../../models/pembelian_model.dart';
import '../../models/pengeluaran_model.dart';
import '../../models/stok_model.dart';
import '../../services/sheets_sync_service.dart';

enum DashboardFilterMode {
  perHari,
  rentangHari,
  perBulan,
  rentangBulan,
  perTahun,
  rentangTahun,
}

class AdminDashboardContent extends StatefulWidget {
  const AdminDashboardContent({super.key});

  @override
  State<AdminDashboardContent> createState() => _AdminDashboardContentState();
}

class _AdminDashboardContentState extends State<AdminDashboardContent> {
  final StokController _stokController = StokController();
  final LaporanController _laporanController = LaporanController();
  final PengeluaranController _pengeluaranController = PengeluaranController();
  final PembelianController _pembelianController = PembelianController();

  List<StokModel> _semuaProduk = [];
  List<StokModel> _produkKritis = [];
  List<LaporanModel> _semuaLaporan = [];
  List<PengeluaranModel> _semuaPengeluaran = [];
  List<PembelianModel> _semuaPembelian = [];
  bool _isLoading = true;

  DashboardFilterMode _filterMode = DashboardFilterMode.perHari;

  DateTime _singleDate = DateTime.now();
  DateTimeRange _dateRange = DateTimeRange(
    start: DateTime.now().subtract(const Duration(days: 6)),
    end: DateTime.now(),
  );

  int _singleMonth = DateTime.now().month;
  int _singleMonthYear = DateTime.now().year;
  int _startMonth = 1;
  int _startMonthYear = DateTime.now().year;
  int _endMonth = DateTime.now().month;
  int _endMonthYear = DateTime.now().year;

  int _singleYear = DateTime.now().year;
  int _startYear = DateTime.now().year - 1;
  int _endYear = DateTime.now().year;

  final List<String> _namaHari = const [
    'Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu'
  ];

  final List<String> _namaBulanSingkat = const [
    'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
    'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'
  ];

  final List<String> _namaBulanLengkap = const [
    'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
    'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'
  ];

  @override
  void initState() {
    super.initState();
    _inisialisasiDashboard();
  }

  Future<void> _inisialisasiDashboard() async {
    await SheetsSyncService.instance.tarikDataDariSheets();
    if (mounted) {
      await _muatDataDashboard();
    }
  }

  Future<void> _muatDataDashboard() async {
    setState(() => _isLoading = true);
    final allProduk = await _stokController.ambilSemuaStok();
    final kritis = allProduk.where((b) => b.isKritis).toList();
    final allLaporan = await _laporanController.ambilSemuaLaporan();
    final allPengeluaran = await _pengeluaranController.ambilSemuaPengeluaran();
    final allPembelian = await _pembelianController.ambilSemuaPembelian();
    if (!mounted) return;
    setState(() {
      _semuaProduk = allProduk;
      _produkKritis = kritis;
      _semuaLaporan = allLaporan;
      _semuaPengeluaran = allPengeluaran;
      _semuaPembelian = allPembelian;
      _isLoading = false;
    });
  }

  bool _cocokPeriode(DateTime dt) {
    switch (_filterMode) {
      case DashboardFilterMode.perHari:
        return dt.year == _singleDate.year &&
            dt.month == _singleDate.month &&
            dt.day == _singleDate.day;
      case DashboardFilterMode.rentangHari:
        final tgl = DateTime(dt.year, dt.month, dt.day);
        final start = DateTime(
            _dateRange.start.year, _dateRange.start.month, _dateRange.start.day);
        final end = DateTime(
            _dateRange.end.year, _dateRange.end.month, _dateRange.end.day);
        return !tgl.isBefore(start) && !tgl.isAfter(end);
      case DashboardFilterMode.perBulan:
        return dt.year == _singleMonthYear && dt.month == _singleMonth;
      case DashboardFilterMode.rentangBulan:
        final ym = dt.year * 100 + dt.month;
        final ymStart = _startMonthYear * 100 + _startMonth;
        final ymEnd = _endMonthYear * 100 + _endMonth;
        return ym >= ymStart && ym <= ymEnd;
      case DashboardFilterMode.perTahun:
        return dt.year == _singleYear;
      case DashboardFilterMode.rentangTahun:
        return dt.year >= _startYear && dt.year <= _endYear;
    }
  }

  List<LaporanModel> get _laporanPeriodeAktif =>
      _semuaLaporan.where((trx) => _cocokPeriode(trx.tanggal)).toList();

  List<PengeluaranModel> get _pengeluaranPeriodeAktif =>
      _semuaPengeluaran.where((p) => _cocokPeriode(p.tanggal)).toList();

  List<PembelianModel> get _pembelianPeriodeAktif =>
      _semuaPembelian.where((po) => _cocokPeriode(po.tanggal)).toList();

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

  String _formatSingkat(int angka) {
    if (angka >= 1000000) {
      final jt = angka / 1000000;
      return '${jt.toStringAsFixed(jt.truncateToDouble() == jt ? 0 : 1)}jt';
    }
    if (angka >= 1000) {
      final rb = angka / 1000;
      return '${rb.toStringAsFixed(rb.truncateToDouble() == rb ? 0 : 0)}rb';
    }
    return '$angka';
  }

  String _fmtDateShort(DateTime dt) {
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    return '$d/$m/${dt.year}';
  }

  String get _teksKapsulFilter {
    switch (_filterMode) {
      case DashboardFilterMode.perHari:
        return _fmtDateShort(_singleDate);
      case DashboardFilterMode.rentangHari:
        return '${_fmtDateShort(_dateRange.start)} - ${_fmtDateShort(_dateRange.end)}';
      case DashboardFilterMode.perBulan:
        return '${_namaBulanSingkat[_singleMonth - 1]} $_singleMonthYear';
      case DashboardFilterMode.rentangBulan:
        return '${_namaBulanSingkat[_startMonth - 1]} $_startMonthYear - ${_namaBulanSingkat[_endMonth - 1]} $_endMonthYear';
      case DashboardFilterMode.perTahun:
        return 'Tahun $_singleYear';
      case DashboardFilterMode.rentangTahun:
        return '$_startYear - $_endYear';
    }
  }

  String get _teksHeaderKanan {
    switch (_filterMode) {
      case DashboardFilterMode.perHari:
        final hari = _namaHari[_singleDate.weekday - 1];
        final bulan = _namaBulanSingkat[_singleDate.month - 1];
        return '$hari, ${_singleDate.day} $bulan ${_singleDate.year}';
      case DashboardFilterMode.rentangHari:
        final selisih = _dateRange.end.difference(_dateRange.start).inDays + 1;
        return 'Rentang $selisih Hari';
      case DashboardFilterMode.perBulan:
        return 'Bulan ${_namaBulanLengkap[_singleMonth - 1]} $_singleMonthYear';
      case DashboardFilterMode.rentangBulan:
        return 'Periode ${_namaBulanSingkat[_startMonth - 1]} $_startMonthYear – ${_namaBulanSingkat[_endMonth - 1]} $_endMonthYear';
      case DashboardFilterMode.perTahun:
        return 'Laporan Tahunan $_singleYear';
      case DashboardFilterMode.rentangTahun:
        return 'Periode Tahun $_startYear – $_endYear';
    }
  }

  Future<void> _bukaDialogFilterPeriode() async {
    DashboardFilterMode tempMode = _filterMode;
    DateTime tempSingleDate = _singleDate;
    DateTimeRange tempDateRange = _dateRange;

    int tempSingleMonth = _singleMonth;
    int tempSingleMonthYear = _singleMonthYear;
    int tempStartMonth = _startMonth;
    int tempStartMonthYear = _startMonthYear;
    int tempEndMonth = _endMonth;
    int tempEndMonthYear = _endMonthYear;

    int tempSingleYear = _singleYear;
    int tempStartYear = _startYear;
    int tempEndYear = _endYear;

    final listTahun = List.generate(8, (i) => DateTime.now().year - 5 + i);

    await showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setStateDialog) {
            Widget buildModeChip(DashboardFilterMode mode, String label) {
              final active = tempMode == mode;
              return ChoiceChip(
                label: Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: active ? Colors.white : const Color(0xFF334155),
                  ),
                ),
                selected: active,
                selectedColor: const Color(0xFF0B4B6C),
                backgroundColor: const Color(0xFFF1F5F9),
                showCheckmark: false,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                  side: BorderSide(
                    color: active
                        ? const Color(0xFF0B4B6C)
                        : const Color(0xFFCBD5E1),
                  ),
                ),
                onSelected: (_) => setStateDialog(() => tempMode = mode),
              );
            }

            Widget buildDropdown<T>({
              required T value,
              required List<DropdownMenuItem<T>> items,
              required ValueChanged<T?> onChanged,
            }) {
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFCBD5E1)),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<T>(
                    value: value,
                    items: items,
                    onChanged: onChanged,
                    isExpanded: true,
                    style:
                        const TextStyle(fontSize: 13, color: Color(0xFF0F172A)),
                  ),
                ),
              );
            }

            return AlertDialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18)),
              titlePadding: const EdgeInsets.fromLTRB(22, 18, 16, 10),
              title: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Expanded(
                    child: Text(
                      'Filter Periode Ringkasan',
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0A0A0A)),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(Icons.close,
                        size: 20, color: Color(0xFF64748B)),
                  ),
                ],
              ),
              content: SizedBox(
                width: 440,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Pilih Jenis Periode:',
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF475569)),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          buildModeChip(DashboardFilterMode.perHari, 'Per Hari'),
                          buildModeChip(
                              DashboardFilterMode.rentangHari, 'Rentang Hari'),
                          buildModeChip(
                              DashboardFilterMode.perBulan, 'Per Bulan'),
                          buildModeChip(
                              DashboardFilterMode.rentangBulan, 'Rentang Bulan'),
                          buildModeChip(
                              DashboardFilterMode.perTahun, 'Per Tahun'),
                          buildModeChip(
                              DashboardFilterMode.rentangTahun, 'Rentang Tahun'),
                        ],
                      ),
                      const SizedBox(height: 20),
                      const Divider(height: 1),
                      const SizedBox(height: 18),
                      if (tempMode == DashboardFilterMode.perHari) ...[
                        const Text('Pilih Tanggal:',
                            style: TextStyle(
                                fontSize: 12, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          onPressed: () async {
                            final picked = await showDatePicker(
                              context: ctx,
                              initialDate: tempSingleDate,
                              firstDate: DateTime(2020),
                              lastDate: DateTime(2035),
                            );
                            if (picked != null) {
                              setStateDialog(() => tempSingleDate = picked);
                            }
                          },
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                                vertical: 14, horizontal: 16),
                            foregroundColor: const Color(0xFF0F172A),
                            side: const BorderSide(color: Color(0xFFCBD5E1)),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10)),
                          ),
                          icon: const Icon(Icons.calendar_today_outlined,
                              size: 18, color: Color(0xFF0B4B6C)),
                          label: Text(_fmtDateShort(tempSingleDate),
                              style:
                                  const TextStyle(fontWeight: FontWeight.w600)),
                        ),
                      ],
                      if (tempMode == DashboardFilterMode.rentangHari) ...[
                        const Text('Pilih Rentang Tanggal (Mulai – Selesai):',
                            style: TextStyle(
                                fontSize: 12, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          onPressed: () async {
                            final pickedRange = await showDateRangePicker(
                              context: ctx,
                              initialDateRange: tempDateRange,
                              firstDate: DateTime(2020),
                              lastDate: DateTime(2035),
                            );
                            if (pickedRange != null) {
                              setStateDialog(() => tempDateRange = pickedRange);
                            }
                          },
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                                vertical: 14, horizontal: 16),
                            foregroundColor: const Color(0xFF0F172A),
                            side: const BorderSide(color: Color(0xFFCBD5E1)),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10)),
                          ),
                          icon: const Icon(Icons.date_range_outlined,
                              size: 18, color: Color(0xFF0B4B6C)),
                          label: Text(
                            '${_fmtDateShort(tempDateRange.start)}  s/d  ${_fmtDateShort(tempDateRange.end)}',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                      if (tempMode == DashboardFilterMode.perBulan) ...[
                        const Text('Pilih Bulan & Tahun:',
                            style: TextStyle(
                                fontSize: 12, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              flex: 3,
                              child: buildDropdown<int>(
                                value: tempSingleMonth,
                                items: List.generate(
                                  12,
                                  (i) => DropdownMenuItem(
                                      value: i + 1,
                                      child: Text(_namaBulanLengkap[i])),
                                ),
                                onChanged: (v) =>
                                    setStateDialog(() => tempSingleMonth = v!),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              flex: 2,
                              child: buildDropdown<int>(
                                value: tempSingleMonthYear,
                                items: listTahun
                                    .map((y) => DropdownMenuItem(
                                        value: y, child: Text('$y')))
                                    .toList(),
                                onChanged: (v) => setStateDialog(
                                    () => tempSingleMonthYear = v!),
                              ),
                            ),
                          ],
                        ),
                      ],
                      if (tempMode == DashboardFilterMode.rentangBulan) ...[
                        const Text('Dari Bulan:',
                            style: TextStyle(
                                fontSize: 12, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Expanded(
                              flex: 3,
                              child: buildDropdown<int>(
                                value: tempStartMonth,
                                items: List.generate(
                                  12,
                                  (i) => DropdownMenuItem(
                                      value: i + 1,
                                      child: Text(_namaBulanLengkap[i])),
                                ),
                                onChanged: (v) =>
                                    setStateDialog(() => tempStartMonth = v!),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              flex: 2,
                              child: buildDropdown<int>(
                                value: tempStartMonthYear,
                                items: listTahun
                                    .map((y) => DropdownMenuItem(
                                        value: y, child: Text('$y')))
                                    .toList(),
                                onChanged: (v) => setStateDialog(
                                    () => tempStartMonthYear = v!),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        const Text('Sampai Bulan:',
                            style: TextStyle(
                                fontSize: 12, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Expanded(
                              flex: 3,
                              child: buildDropdown<int>(
                                value: tempEndMonth,
                                items: List.generate(
                                  12,
                                  (i) => DropdownMenuItem(
                                      value: i + 1,
                                      child: Text(_namaBulanLengkap[i])),
                                ),
                                onChanged: (v) =>
                                    setStateDialog(() => tempEndMonth = v!),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              flex: 2,
                              child: buildDropdown<int>(
                                value: tempEndMonthYear,
                                items: listTahun
                                    .map((y) => DropdownMenuItem(
                                        value: y, child: Text('$y')))
                                    .toList(),
                                onChanged: (v) =>
                                    setStateDialog(() => tempEndMonthYear = v!),
                              ),
                            ),
                          ],
                        ),
                      ],
                      if (tempMode == DashboardFilterMode.perTahun) ...[
                        const Text('Pilih Tahun:',
                            style: TextStyle(
                                fontSize: 12, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 8),
                        buildDropdown<int>(
                          value: tempSingleYear,
                          items: listTahun
                              .map((y) => DropdownMenuItem(
                                  value: y, child: Text('Tahun $y')))
                              .toList(),
                          onChanged: (v) =>
                              setStateDialog(() => tempSingleYear = v!),
                        ),
                      ],
                      if (tempMode == DashboardFilterMode.rentangTahun) ...[
                        const Text('Pilih Rentang Tahun:',
                            style: TextStyle(
                                fontSize: 12, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: buildDropdown<int>(
                                value: tempStartYear,
                                items: listTahun
                                    .map((y) => DropdownMenuItem(
                                        value: y, child: Text('Dari $y')))
                                    .toList(),
                                onChanged: (v) {
                                  setStateDialog(() {
                                    tempStartYear = v!;
                                    if (tempEndYear < tempStartYear) {
                                      tempEndYear = tempStartYear;
                                    }
                                  });
                                },
                              ),
                            ),
                            const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 10),
                              child: Text('s/d',
                                  style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600)),
                            ),
                            Expanded(
                              child: buildDropdown<int>(
                                value: tempEndYear,
                                items: listTahun
                                    .where((y) => y >= tempStartYear)
                                    .map((y) => DropdownMenuItem(
                                        value: y, child: Text('Sampai $y')))
                                    .toList(),
                                onChanged: (v) =>
                                    setStateDialog(() => tempEndYear = v!),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Batal',
                      style: TextStyle(color: Color(0xFF475569))),
                ),
                ElevatedButton(
                  onPressed: () {
                    setState(() {
                      _filterMode = tempMode;
                      _singleDate = tempSingleDate;
                      _dateRange = tempDateRange;
                      _singleMonth = tempSingleMonth;
                      _singleMonthYear = tempSingleMonthYear;
                      _startMonth = tempStartMonth;
                      _startMonthYear = tempStartMonthYear;
                      _endMonth = tempEndMonth;
                      _endMonthYear = tempEndMonthYear;
                      _singleYear = tempSingleYear;
                      _startYear = tempStartYear;
                      _endYear = tempEndYear;
                    });
                    Navigator.pop(ctx);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0B4B6C),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                  child: const Text('Terapkan Filter'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final laporanAktif = _laporanPeriodeAktif;
    final pengeluaranAktif = _pengeluaranPeriodeAktif;
    final pembelianAktif = _pembelianPeriodeAktif;

    final totalOmzet =
        laporanAktif.fold<int>(0, (sum, e) => sum + e.totalBayar);
    final totalJasa =
        laporanAktif.fold<int>(0, (sum, e) => sum + e.komponenJasa);
    final totalPenjualanBarang =
        laporanAktif.fold<int>(0, (sum, e) => sum + e.komponenBarang);

    // Keuntungan penjualan (Omzet - HPP barang terjual) sebelum dipotong operasional
    final untungKotorJualan =
        laporanAktif.fold<int>(0, (sum, e) => sum + e.labaBersih);

    // Total pengeluaran operasional + kerugian stok rusak/basi
    final totalPengeluaran =
        pengeluaranAktif.fold<int>(0, (sum, p) => sum + p.nominal);

    // Laba bersih riil = 100% identik dengan rumus di halaman Laporan
    final labaBersihRiil = untungKotorJualan - totalPengeluaran;
    final isUntung = labaBersihRiil >= 0;

    // Total belanja kulakan / PO (informasi arus modal aset)
    final totalBelanjaKulakan =
        pembelianAktif.fold<int>(0, (sum, po) => sum + po.totalBelanja);

    final totalUnitTersedia =
        _semuaProduk.fold<int>(0, (sum, item) => sum + item.stok);

    final labelHariSingkat = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];
    final chartDays = List.generate(7, (idx) {
      final weekday = idx + 1;
      final trxHariIni =
          laporanAktif.where((e) => e.tanggal.weekday == weekday);
      final barang =
          trxHariIni.fold<int>(0, (sum, e) => sum + e.komponenBarang);
      final jasa = trxHariIni.fold<int>(0, (sum, e) => sum + e.komponenJasa);
      return {
        'label': labelHariSingkat[idx],
        'barang': barang,
        'jasa': jasa,
        'total': barang + jasa,
      };
    });

    final maxTotalHari = chartDays.fold<int>(
      0,
      (maks, d) => (d['total'] as int) > maks ? (d['total'] as int) : maks,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompact = constraints.maxWidth < 860;

        // KARTU GRAFIK KOMPOSISI PENDAPATAN
        Widget buildChartCard({required bool fixedHeight}) {
          return Container(
            height: fixedHeight ? 300 : null,
            padding: EdgeInsets.all(isCompact ? 18 : 22),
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
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Grafik Pemasukan Harian',
                            style: TextStyle(
                              fontSize: isCompact ? 14.5 : 15.5,
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFF0F172A),
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'Perbandingan penjualan produk & jasa ($_teksKapsulFilter)',
                            style: const TextStyle(
                                fontSize: 12, color: Color(0xFF64748B)),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _buildLegendItem(const Color(0xFF0B4B6C), 'Barang'),
                          const SizedBox(width: 10),
                          _buildLegendItem(const Color(0xFFF26E11), 'Jasa'),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, chartConstraints) {
                      final maxBarHeight =
                          (chartConstraints.maxHeight - 60).clamp(24.0, 200.0);
                      final barWidth = isCompact ? 24.0 : 34.0;

                      return Stack(
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: chartDays.map((day) {
                              final barangVal = day['barang'] as int;
                              final jasaVal = day['jasa'] as int;
                              final totalHari = day['total'] as int;
                              final barangHeight = maxTotalHari > 0
                                  ? (barangVal / maxTotalHari) * maxBarHeight
                                  : 0.0;
                              final jasaHeight = maxTotalHari > 0
                                  ? (jasaVal / maxTotalHari) * maxBarHeight
                                  : 0.0;
                              final kosong = totalHari == 0;

                              return Expanded(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    if (!kosong) ...[
                                      Text(
                                        _formatSingkat(totalHari),
                                        style: const TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                          color: Color(0xFF0B4B6C),
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                    ],
                                    if (kosong)
                                      Container(
                                        width: barWidth,
                                        height: 4,
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFE2E8F0),
                                          borderRadius:
                                              BorderRadius.circular(2),
                                        ),
                                      )
                                    else
                                      Tooltip(
                                        message:
                                            '${day['label']}\nBarang: ${_formatRupiah(barangVal)}\nJasa: ${_formatRupiah(jasaVal)}',
                                        child: ClipRRect(
                                          borderRadius:
                                              const BorderRadius.vertical(
                                            top: Radius.circular(7),
                                          ),
                                          child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              if (jasaHeight > 0)
                                                Container(
                                                  width: barWidth,
                                                  height: jasaHeight.clamp(
                                                      4.0, maxBarHeight),
                                                  color:
                                                      const Color(0xFFF26E11),
                                                ),
                                              if (barangHeight > 0)
                                                Container(
                                                  width: barWidth,
                                                  height: barangHeight.clamp(
                                                      4.0, maxBarHeight),
                                                  color:
                                                      const Color(0xFF0B4B6C),
                                                ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    const SizedBox(height: 8),
                                    Text(
                                      day['label'] as String,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: kosong
                                            ? FontWeight.w500
                                            : FontWeight.bold,
                                        color: kosong
                                            ? const Color(0xFF64748B)
                                            : const Color(0xFF0F172A),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }).toList(),
                          ),
                          if (maxTotalHari == 0)
                            const Center(
                              child: Padding(
                                padding: EdgeInsets.symmetric(horizontal: 12),
                                child: Text(
                                  'Belum ada transaksi penjualan pada periode ini',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                      fontSize: 12, color: Color(0xFF94A3B8)),
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        }

        // KARTU PERINGATAN STOK KRITIS
        Widget buildStokKritisCard({required bool shrinkWrapList}) {
          Widget buildListContent() {
            if (_isLoading) {
              return const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            if (_produkKritis.isEmpty) {
              return Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: const Color(0xFFF0FDF4),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFBBF7D0)),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: const Color(0xFFDCFCE7),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.verified_outlined,
                          size: 22, color: Color(0xFF15803D)),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      _semuaProduk.isEmpty
                          ? 'Belum Ada Produk di Katalog'
                          : 'Semua Stok Barang Aman',
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF166534),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _semuaProduk.isEmpty
                          ? 'Tambahkan produk jualan di menu Stok Barang agar siap dijual di kasir.'
                          : 'Total ${_semuaProduk.length} produk ($totalUnitTersedia unit) masih di atas batas minimal.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          fontSize: 12, color: Color(0xFF15803D)),
                    ),
                  ],
                ),
              );
            }

            return ListView.builder(
              shrinkWrap: shrinkWrapList,
              physics: shrinkWrapList
                  ? const NeverScrollableScrollPhysics()
                  : null,
              itemCount: _produkKritis.length,
              itemBuilder: (context, index) {
                final item = _produkKritis[index];
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFFCA5A5)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEE2E2),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(Icons.warning_amber_rounded,
                            size: 18, color: Color(0xFFDC2626)),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.nama,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Sisa ${item.stok} ${item.satuan} (batas aman: ${item.minStok})',
                              style: const TextStyle(
                                  fontSize: 11.5, color: Color(0xFF991B1B)),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton(
                        onPressed: () async {
                          await _stokController.tambahStokCepat(item, 10);
                          await _muatDataDashboard();
                        },
                        style: OutlinedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: const Color(0xFFDC2626),
                          side: const BorderSide(color: Color(0xFFFCA5A5)),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 7),
                          minimumSize: Size.zero,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8)),
                        ),
                        child: const Text(
                          '+10 Stok',
                          style: TextStyle(
                              fontSize: 11.5, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
          }

          return Container(
            padding: EdgeInsets.all(isCompact ? 18 : 22),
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
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.circle,
                      size: 10,
                      color: _produkKritis.isEmpty
                          ? const Color(0xFF16A34A)
                          : const Color(0xFFEF4444),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Pantauan Stok Barang',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: isCompact ? 14.5 : 15.5,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF0F172A),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: _produkKritis.isEmpty
                            ? const Color(0xFFDCFCE7)
                            : const Color(0xFFFEE2E2),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        _produkKritis.isEmpty
                            ? 'Stok Aman'
                            : '${_produkKritis.length} Menipis',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: _produkKritis.isEmpty
                              ? const Color(0xFF15803D)
                              : const Color(0xFFDC2626),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                const Text(
                  'Barang yang hampir habis akan muncul otomatis di bawah ini.',
                  style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                ),
                const SizedBox(height: 14),
                if (shrinkWrapList)
                  buildListContent()
                else
                  Expanded(child: buildListContent()),
              ],
            ),
          );
        }

        // STRIP INFORMASI MODAL BELANJA / KULAKAN (PEMISAH YANG JELAS BAGI PEMULA)
        Widget buildInfoModalStrip() {
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF7ED),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: const Icon(Icons.shopping_bag_outlined,
                      size: 18, color: Color(0xFFF26E11)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: RichText(
                    text: TextSpan(
                      style: const TextStyle(
                          fontSize: 12, color: Color(0xFF475569)),
                      children: [
                        const TextSpan(
                          text: 'Belanja Kulakan & Bahan Baku: ',
                          style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF0F172A)),
                        ),
                        TextSpan(
                          text:
                              '${_formatRupiah(totalBelanjaKulakan)} (${pembelianAktif.length} nota belanja) — ',
                          style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Color(0xFFF26E11)),
                        ),
                        const TextSpan(
                          text:
                              'dicatat sebagai stok aset barang, tidak memotong laba harian.',
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        }

        // ============================================================
        // MODE HP / LAYAR SEMPIT (< 860 px)
        // ============================================================
        if (isCompact) {
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Ringkasan Usaha Hari Ini',
                  style: TextStyle(
                    fontSize: 18.5,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  alignment: WrapAlignment.spaceBetween,
                  children: [
                    InkWell(
                      onTap: _bukaDialogFilterPeriode,
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFCBD5E1)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _teksKapsulFilter,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF0B4B6C),
                              ),
                            ),
                            const SizedBox(width: 8),
                            const Icon(Icons.calendar_month_outlined,
                                size: 17, color: Color(0xFF0B4B6C)),
                          ],
                        ),
                      ),
                    ),
                    Text(
                      _teksHeaderKanan,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF475569),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _buildSummaryCard(
                        title: 'Uang Masuk (Omzet)',
                        value: _formatRupiah(totalOmzet),
                        subtitle:
                            '${laporanAktif.length} nota • Brg ${_formatSingkat(totalPenjualanBarang)} | Jasa ${_formatSingkat(totalJasa)}',
                        icon: Icons.payments_outlined,
                        iconColor: const Color(0xFF0B4B6C),
                        iconBg: const Color(0xFFE0F2FE),
                        compact: true,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _buildSummaryCard(
                        title: 'Untung Jualan',
                        value: _formatRupiah(untungKotorJualan),
                        subtitle: 'Omzet dikurangi modal HPP',
                        icon: Icons.trending_up_rounded,
                        iconColor: const Color(0xFF059669),
                        iconBg: const Color(0xFFECFDF5),
                        valueColor: const Color(0xFF059669),
                        compact: true,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _buildSummaryCard(
                        title: 'Biaya & Stok Rusak',
                        value: '-${_formatRupiah(totalPengeluaran)}',
                        subtitle:
                            '${pengeluaranAktif.length} catatan pengeluaran',
                        icon: Icons.receipt_long_outlined,
                        iconColor: const Color(0xFFDC2626),
                        iconBg: const Color(0xFFFEF2F2),
                        valueColor: const Color(0xFFDC2626),
                        compact: true,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _buildHighlightProfitCard(
                        title: isUntung ? 'Laba Bersih Usaha' : 'Selisih Rugi / Minus',
                        value: _formatRupiah(labaBersihRiil),
                        subtitle: isUntung
                            ? 'Untung bersih siap ditabung'
                            : 'Biaya melebihi untung jualan',
                        isUntung: isUntung,
                        compact: true,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                buildInfoModalStrip(),
                const SizedBox(height: 14),
                buildChartCard(fixedHeight: true),
                const SizedBox(height: 14),
                buildStokKritisCard(shrinkWrapList: true),
              ],
            ),
          );
        }

        // ============================================================
        // MODE TABLET & DESKTOP (>= 860 px)
        // ============================================================
        final targetHeight =
            constraints.maxHeight > 680 ? constraints.maxHeight : 680.0;

        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(32, 24, 32, 26),
          child: SizedBox(
            height: targetHeight - 50,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 1. HEADER ATAS
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Ringkasan Usaha & Arus Kas',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 21,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          SizedBox(height: 3),
                          Text(
                            'Pantau uang masuk, biaya harian, dan keuntungan bersih usaha secara langsung.',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: 12.5, color: Color(0xFF64748B)),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        InkWell(
                          onTap: _bukaDialogFilterPeriode,
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 9),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(10),
                              border:
                                  Border.all(color: const Color(0xFFCBD5E1)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.filter_alt_outlined,
                                    size: 16, color: Color(0xFF0B4B6C)),
                                const SizedBox(width: 6),
                                Text(
                                  _teksKapsulFilter,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF0B4B6C),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                const Icon(Icons.keyboard_arrow_down_rounded,
                                    size: 18, color: Color(0xFF64748B)),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 9),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.calendar_today_outlined,
                                  size: 15, color: Color(0xFF475569)),
                              const SizedBox(width: 6),
                              Text(
                                _teksHeaderKanan,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF334155),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),

                const SizedBox(height: 18),

                // 2. EMPAT KARTU RINGKASAN KEUANGAN YANG JELAS & SINKRON
                Row(
                  children: [
                    Expanded(
                      child: _buildSummaryCard(
                        title: 'Uang Masuk (Omzet)',
                        value: _formatRupiah(totalOmzet),
                        subtitle:
                            '${laporanAktif.length} nota • Brg ${_formatRupiah(totalPenjualanBarang)} | Jasa ${_formatRupiah(totalJasa)}',
                        icon: Icons.payments_outlined,
                        iconColor: const Color(0xFF0B4B6C),
                        iconBg: const Color(0xFFE0F2FE),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: _buildSummaryCard(
                        title: 'Untung Kotor Jualan',
                        value: _formatRupiah(untungKotorJualan),
                        subtitle: 'Omzet dikurangi modal HPP produk laku',
                        icon: Icons.trending_up_rounded,
                        iconColor: const Color(0xFF059669),
                        iconBg: const Color(0xFFECFDF5),
                        valueColor: const Color(0xFF059669),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: _buildSummaryCard(
                        title: 'Biaya & Stok Rusak',
                        value: '-${_formatRupiah(totalPengeluaran)}',
                        subtitle:
                            '${pengeluaranAktif.length} catatan listrik, gas, & stok terbuang',
                        icon: Icons.receipt_long_outlined,
                        iconColor: const Color(0xFFDC2626),
                        iconBg: const Color(0xFFFEF2F2),
                        valueColor: const Color(0xFFDC2626),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: _buildHighlightProfitCard(
                        title: isUntung
                            ? 'Laba Bersih Usaha'
                            : 'Laba Bersih (Minus)',
                        value: _formatRupiah(labaBersihRiil),
                        subtitle:
                            'Untung Jualan (${_formatSingkat(untungKotorJualan)}) − Biaya (${_formatSingkat(totalPengeluaran)})',
                        isUntung: isUntung,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                // 3. STRIP INFO BELANJA KULAKAN / MODAL STOK
                buildInfoModalStrip(),

                const SizedBox(height: 14),

                // 4. GRAFIK HARIAN & PANTAUAN STOK KRITIS
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        flex: 11,
                        child: buildChartCard(fixedHeight: false),
                      ),
                      const SizedBox(width: 18),
                      Expanded(
                        flex: 10,
                        child: buildStokKritisCard(shrinkWrapList: false),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildSummaryCard({
    required String title,
    required String value,
    required String subtitle,
    required IconData icon,
    required Color iconColor,
    required Color iconBg,
    Color? valueColor,
    bool compact = false,
  }) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 14 : 18,
        vertical: compact ? 14 : 16,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, size: 16, color: iconColor),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: compact ? 11.5 : 12.5,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF475569),
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: compact ? 8 : 10),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(
                fontSize: compact ? 18 : 21,
                fontWeight: FontWeight.bold,
                color: valueColor ?? const Color(0xFF0F172A),
              ),
            ),
          ),
          SizedBox(height: compact ? 6 : 8),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: compact ? 10.5 : 11.5,
              color: const Color(0xFF64748B),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHighlightProfitCard({
    required String title,
    required String value,
    required String subtitle,
    required bool isUntung,
    bool compact = false,
  }) {
    final gradientColors = isUntung
        ? const [Color(0xFF0F5132), Color(0xFF064E3B)]
        : const [Color(0xFF881337), Color(0xFF7F1D1D)];

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 14 : 18,
        vertical: compact ? 14 : 16,
      ),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: gradientColors,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: gradientColors.first.withValues(alpha: 0.25),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  isUntung
                      ? Icons.account_balance_wallet_rounded
                      : Icons.trending_down_rounded,
                  size: 16,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: compact ? 11.5 : 12.5,
                    fontWeight: FontWeight.w600,
                    color: Colors.white.withValues(alpha: 0.9),
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: compact ? 8 : 10),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(
                fontSize: compact ? 18 : 21,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
          ),
          SizedBox(height: compact ? 6 : 8),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: compact ? 10.5 : 11.5,
              color: Colors.white.withValues(alpha: 0.8),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLegendItem(Color color, String label) {
    return Row(
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(
              color: color, borderRadius: BorderRadius.circular(2)),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: Color(0xFF475569)),
        ),
      ],
    );
  }
}