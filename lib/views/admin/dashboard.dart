import 'package:material_ui/material_ui.dart';
import '../../controllers/laporan_controller.dart';
import '../../controllers/stok_controller.dart';
import '../../models/laporan_model.dart';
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

  List<StokModel> _semuaProduk = [];
  List<StokModel> _produkKritis = [];
  List<LaporanModel> _semuaLaporan = [];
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
    // Tarik data terbaru dari Google Sheets sebelum memuat angka dashboard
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
    if (!mounted) return;
    setState(() {
      _semuaProduk = allProduk;
      _produkKritis = kritis;
      _semuaLaporan = allLaporan;
      _isLoading = false;
    });
  }

  /// Menyaring transaksi berdasarkan periode aktif di filter kapsul
  List<LaporanModel> get _laporanPeriodeAktif {
    return _semuaLaporan.where((trx) {
      final dt = trx.tanggal;
      switch (_filterMode) {
        case DashboardFilterMode.perHari:
          return dt.year == _singleDate.year &&
              dt.month == _singleDate.month &&
              dt.day == _singleDate.day;
        case DashboardFilterMode.rentangHari:
          final tgl = DateTime(dt.year, dt.month, dt.day);
          final start = DateTime(_dateRange.start.year, _dateRange.start.month, _dateRange.start.day);
          final end = DateTime(_dateRange.end.year, _dateRange.end.month, _dateRange.end.day);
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
    }).toList();
  }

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
                selectedColor: const Color(0xFF3C4E4C),
                backgroundColor: const Color(0xFFF1F5F9),
                showCheckmark: false,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                  side: BorderSide(
                    color: active ? const Color(0xFF3C4E4C) : const Color(0xFFCBD5E1),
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
                    style: const TextStyle(fontSize: 13, color: Color(0xFF0F172A)),
                  ),
                ),
              );
            }

            return AlertDialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
              titlePadding: const EdgeInsets.fromLTRB(22, 18, 16, 10),
              title: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Expanded(
                    child: Text(
                      'Filter Periode Laporan',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF0A0A0A)),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(Icons.close, size: 20, color: Color(0xFF64748B)),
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
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF475569)),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          buildModeChip(DashboardFilterMode.perHari, 'Per Hari'),
                          buildModeChip(DashboardFilterMode.rentangHari, 'Rentang Hari'),
                          buildModeChip(DashboardFilterMode.perBulan, 'Per Bulan'),
                          buildModeChip(DashboardFilterMode.rentangBulan, 'Rentang Bulan'),
                          buildModeChip(DashboardFilterMode.perTahun, 'Per Tahun'),
                          buildModeChip(DashboardFilterMode.rentangTahun, 'Rentang Tahun'),
                        ],
                      ),
                      const SizedBox(height: 20),
                      const Divider(height: 1),
                      const SizedBox(height: 18),

                      if (tempMode == DashboardFilterMode.perHari) ...[
                        const Text('Pilih Tanggal:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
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
                            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
                            foregroundColor: const Color(0xFF0F172A),
                            side: const BorderSide(color: Color(0xFFCBD5E1)),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          icon: const Icon(Icons.calendar_today_outlined, size: 18, color: Color(0xFF3C4E4C)),
                          label: Text(_fmtDateShort(tempSingleDate), style: const TextStyle(fontWeight: FontWeight.w600)),
                        ),
                      ],

                      if (tempMode == DashboardFilterMode.rentangHari) ...[
                        const Text('Pilih Rentang Tanggal (Mulai – Selesai):', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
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
                            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
                            foregroundColor: const Color(0xFF0F172A),
                            side: const BorderSide(color: Color(0xFFCBD5E1)),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          icon: const Icon(Icons.date_range_outlined, size: 18, color: Color(0xFF3C4E4C)),
                          label: Text(
                            '${_fmtDateShort(tempDateRange.start)}  s/d  ${_fmtDateShort(tempDateRange.end)}',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],

                      if (tempMode == DashboardFilterMode.perBulan) ...[
                        const Text('Pilih Bulan & Tahun:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              flex: 3,
                              child: buildDropdown<int>(
                                value: tempSingleMonth,
                                items: List.generate(
                                  12,
                                  (i) => DropdownMenuItem(value: i + 1, child: Text(_namaBulanLengkap[i])),
                                ),
                                onChanged: (v) => setStateDialog(() => tempSingleMonth = v!),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              flex: 2,
                              child: buildDropdown<int>(
                                value: tempSingleMonthYear,
                                items: listTahun.map((y) => DropdownMenuItem(value: y, child: Text('$y'))).toList(),
                                onChanged: (v) => setStateDialog(() => tempSingleMonthYear = v!),
                              ),
                            ),
                          ],
                        ),
                      ],

                      if (tempMode == DashboardFilterMode.rentangBulan) ...[
                        const Text('Dari Bulan:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Expanded(
                              flex: 3,
                              child: buildDropdown<int>(
                                value: tempStartMonth,
                                items: List.generate(
                                  12,
                                  (i) => DropdownMenuItem(value: i + 1, child: Text(_namaBulanLengkap[i])),
                                ),
                                onChanged: (v) => setStateDialog(() => tempStartMonth = v!),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              flex: 2,
                              child: buildDropdown<int>(
                                value: tempStartMonthYear,
                                items: listTahun.map((y) => DropdownMenuItem(value: y, child: Text('$y'))).toList(),
                                onChanged: (v) => setStateDialog(() => tempStartMonthYear = v!),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        const Text('Sampai Bulan:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Expanded(
                              flex: 3,
                              child: buildDropdown<int>(
                                value: tempEndMonth,
                                items: List.generate(
                                  12,
                                  (i) => DropdownMenuItem(value: i + 1, child: Text(_namaBulanLengkap[i])),
                                ),
                                onChanged: (v) => setStateDialog(() => tempEndMonth = v!),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              flex: 2,
                              child: buildDropdown<int>(
                                value: tempEndMonthYear,
                                items: listTahun.map((y) => DropdownMenuItem(value: y, child: Text('$y'))).toList(),
                                onChanged: (v) => setStateDialog(() => tempEndMonthYear = v!),
                              ),
                            ),
                          ],
                        ),
                      ],

                      if (tempMode == DashboardFilterMode.perTahun) ...[
                        const Text('Pilih Tahun:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 8),
                        buildDropdown<int>(
                          value: tempSingleYear,
                          items: listTahun.map((y) => DropdownMenuItem(value: y, child: Text('Tahun $y'))).toList(),
                          onChanged: (v) => setStateDialog(() => tempSingleYear = v!),
                        ),
                      ],

                      if (tempMode == DashboardFilterMode.rentangTahun) ...[
                        const Text('Pilih Rentang Tahun:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: buildDropdown<int>(
                                value: tempStartYear,
                                items: listTahun.map((y) => DropdownMenuItem(value: y, child: Text('Dari $y'))).toList(),
                                onChanged: (v) {
                                  setStateDialog(() {
                                    tempStartYear = v!;
                                    if (tempEndYear < tempStartYear) tempEndYear = tempStartYear;
                                  });
                                },
                              ),
                            ),
                            const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 10),
                              child: Text('s/d', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                            ),
                            Expanded(
                              child: buildDropdown<int>(
                                value: tempEndYear,
                                items: listTahun
                                    .where((y) => y >= tempStartYear)
                                    .map((y) => DropdownMenuItem(value: y, child: Text('Sampai $y')))
                                    .toList(),
                                onChanged: (v) => setStateDialog(() => tempEndYear = v!),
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
                  child: const Text('Batal', style: TextStyle(color: Color(0xFF475569))),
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
                    backgroundColor: const Color(0xFF3C4E4C),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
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
    final totalOmzet = laporanAktif.fold<int>(0, (sum, e) => sum + e.totalBayar);
    final totalJasa = laporanAktif.fold<int>(0, (sum, e) => sum + e.komponenJasa);
    final totalPenjualanBarang = laporanAktif.fold<int>(0, (sum, e) => sum + e.komponenBarang);
    final totalLabaBersih = laporanAktif.fold<int>(0, (sum, e) => sum + e.labaBersih);

    final totalUnitTersedia = _semuaProduk.fold<int>(0, (sum, item) => sum + item.stok);

    final labelHariSingkat = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];
    final chartDays = List.generate(7, (idx) {
      final weekday = idx + 1;
      final trxHariIni = laporanAktif.where((e) => e.tanggal.weekday == weekday);
      final barang = trxHariIni.fold<int>(0, (sum, e) => sum + e.komponenBarang);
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
        final isCompact = constraints.maxWidth < 780;

        // KARTU GRAFIK KOMPOSISI
        Widget buildChartCard({required bool fixedHeight}) {
          return Container(
            height: fixedHeight ? 290 : null,
            padding: EdgeInsets.all(isCompact ? 18 : 24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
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
                            'Komposisi Pendapatan Jasa & Barang',
                            style: TextStyle(
                              fontSize: isCompact ? 14.5 : 15.5,
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFF0A0A0A),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Periode aktif: $_teksKapsulFilter',
                            style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildLegendItem(const Color(0xFF4F39F6), 'Barang'),
                        const SizedBox(height: 5),
                        _buildLegendItem(const Color(0xFF29B6F6), 'Jasa'),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, chartConstraints) {
                      final maxBarHeight = (chartConstraints.maxHeight - 36).clamp(40.0, 220.0);
                      final barWidth = isCompact ? 24.0 : 34.0;

                      return Stack(
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: chartDays.map((day) {
                              final barangVal = day['barang'] as int;
                              final jasaVal = day['jasa'] as int;
                              final barangHeight = maxTotalHari > 0
                                  ? (barangVal / maxTotalHari) * maxBarHeight
                                  : 0.0;
                              final jasaHeight = maxTotalHari > 0
                                  ? (jasaVal / maxTotalHari) * maxBarHeight
                                  : 0.0;
                              final kosong = barangVal == 0 && jasaVal == 0;

                              return Expanded(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    if (kosong)
                                      Container(
                                        width: barWidth,
                                        height: 4,
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFE2E8F0),
                                          borderRadius: BorderRadius.circular(2),
                                        ),
                                      )
                                    else
                                      Tooltip(
                                        message:
                                            '${day['label']}\nBarang: ${_formatRupiah(barangVal)}\nJasa: ${_formatRupiah(jasaVal)}',
                                        child: ClipRRect(
                                          borderRadius: const BorderRadius.vertical(
                                            top: Radius.circular(6),
                                          ),
                                          child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              if (jasaHeight > 0)
                                                Container(
                                                  width: barWidth,
                                                  height: jasaHeight.clamp(4.0, maxBarHeight),
                                                  color: const Color(0xFF29B6F6),
                                                ),
                                              if (barangHeight > 0)
                                                Container(
                                                  width: barWidth,
                                                  height: barangHeight.clamp(4.0, maxBarHeight),
                                                  color: const Color(0xFF4F39F6),
                                                ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    const SizedBox(height: 10),
                                    Text(
                                      day['label'] as String,
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF1E293B),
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
                                  'Belum ada data transaksi tercatat pada periode ini',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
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
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Center(
                  child: Text(
                    _semuaProduk.isEmpty
                        ? 'Belum ada data produk di database.'
                        : 'Seluruh stok produk berada di atas batas aman.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
                  ),
                ),
              );
            }

            return ListView.builder(
              shrinkWrap: shrinkWrapList,
              physics: shrinkWrapList ? const NeverScrollableScrollPhysics() : null,
              itemCount: _produkKritis.length,
              itemBuilder: (context, index) {
                final item = _produkKritis[index];
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEE2E2).withValues(alpha: 0.75),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFFCA5A5)),
                  ),
                  child: Row(
                    children: [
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
                                color: Color(0xFF0A0A0A),
                              ),
                            ),
                            const SizedBox(height: 4),
                            RichText(
                              text: TextSpan(
                                style: const TextStyle(fontSize: 11.5, color: Color(0xFF334155)),
                                children: [
                                  const TextSpan(text: 'Sisa: '),
                                  TextSpan(
                                    text: '${item.stok} ${item.satuan}',
                                    style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF0A0A0A)),
                                  ),
                                  TextSpan(text: ' (Min: ${item.minStok})'),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      OutlinedButton(
                        onPressed: () async {
                          await _stokController.tambahStokCepat(item, 10);
                          await _muatDataDashboard();
                        },
                        style: OutlinedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: const Color(0xFFDC2626),
                          side: const BorderSide(color: Color(0xFFFCA5A5)),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          minimumSize: Size.zero,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                        child: const Text(
                          '+ Restock',
                          style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
          }

          return Container(
            padding: EdgeInsets.all(isCompact ? 18 : 24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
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
                    const Icon(Icons.circle, size: 11, color: Color(0xFFEF4444)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Peringatan Stok Kritis',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: isCompact ? 14.5 : 15.5,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF0A0A0A),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEE2E2),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFFCA5A5)),
                      ),
                      child: Text(
                        '${_produkKritis.length} Kritis',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFFDC2626),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                const Text(
                  'Produk berikut berada di bawah batas aman dan perlu segera ditambah stoknya.',
                  style: TextStyle(fontSize: 12, color: Color(0xFF475569)),
                ),
                const SizedBox(height: 16),
                if (shrinkWrapList)
                  buildListContent()
                else
                  Expanded(child: buildListContent()),
              ],
            ),
          );
        }

        // ============================================================
        // MODE HP / LAYAR SEMPIT (< 780 px)
        // ============================================================
        if (isCompact) {
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header Responsif
                const Text(
                  'Dasbor Ringkasan Bisnis',
                  style: TextStyle(
                    fontSize: 18.5,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF0A0A0A),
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
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.06),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _teksKapsulFilter,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF1E293B),
                              ),
                            ),
                            const SizedBox(width: 8),
                            const Icon(Icons.calendar_month_outlined, size: 17, color: Color(0xFF1E293B)),
                          ],
                        ),
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.calendar_today_outlined, size: 15, color: Color(0xFF334155)),
                        const SizedBox(width: 6),
                        Text(
                          _teksHeaderKanan,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: Color(0xFF334155),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),

                const SizedBox(height: 16),

                // Grid 2x2 Kartu Metrik Utama
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _buildWhiteMetricCard(
                        title: 'Total omzet',
                        value: _formatRupiah(totalOmzet),
                        subtitle: '${laporanAktif.length} transaksi kasir',
                        compact: true,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _buildWhiteMetricCard(
                        title: 'Layanan jasa',
                        value: _formatRupiah(totalJasa),
                        subtitle: '100% margin jasa',
                        compact: true,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _buildWhiteMetricCard(
                        title: 'Penjualan barang',
                        value: _formatRupiah(totalPenjualanBarang),
                        subtitle: 'Sisa: ${_semuaProduk.length} produk ($totalUnitTersedia)',
                        compact: true,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _buildDarkMetricCard(
                        title: 'Estimasi Laba',
                        value: _formatRupiah(totalLabaBersih),
                        subtitle: 'Omzet - modal barang',
                        compact: true,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 16),

                // Grafik Komposisi
                buildChartCard(fixedHeight: true),

                const SizedBox(height: 16),

                // Peringatan Stok Kritis
                buildStokKritisCard(shrinkWrapList: true),
              ],
            ),
          );
        }

        // ============================================================
        // MODE TABLET LANDSCAPE & DESKTOP (>= 780 px)
        // ============================================================
        final targetHeight = constraints.maxHeight > 660 ? constraints.maxHeight : 660.0;

        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(32, 26, 32, 28),
          child: SizedBox(
            height: targetHeight - 54,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 1. BARIS HEADER ATAS
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Dasbor Ringkasan Bisnis',
                      style: TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0A0A0A),
                      ),
                    ),
                    InkWell(
                      onTap: _bukaDialogFilterPeriode,
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.06),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _teksKapsulFilter,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF1E293B),
                              ),
                            ),
                            const SizedBox(width: 12),
                            const Icon(Icons.calendar_month_outlined, size: 18, color: Color(0xFF1E293B)),
                          ],
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        const Icon(Icons.calendar_today_outlined, size: 17, color: Color(0xFF334155)),
                        const SizedBox(width: 8),
                        Text(
                          _teksHeaderKanan,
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

                const SizedBox(height: 22),

                // 2. EMPAT KARTU METRIK UTAMA
                Row(
                  children: [
                    Expanded(
                      child: _buildWhiteMetricCard(
                        title: 'Total omzet',
                        value: _formatRupiah(totalOmzet),
                        subtitle: '${laporanAktif.length} transaksi tercatat di kasir',
                      ),
                    ),
                    const SizedBox(width: 18),
                    Expanded(
                      child: _buildWhiteMetricCard(
                        title: 'Pendapatan layanan jasa',
                        value: _formatRupiah(totalJasa),
                        subtitle: '100% margin murni layanan jasa',
                      ),
                    ),
                    const SizedBox(width: 18),
                    Expanded(
                      child: _buildWhiteMetricCard(
                        title: 'Penjualan produk / barang',
                        value: _formatRupiah(totalPenjualanBarang),
                        subtitle: 'Sisa rak: ${_semuaProduk.length} produk ($totalUnitTersedia unit)',
                      ),
                    ),
                    const SizedBox(width: 18),
                    Expanded(
                      child: _buildDarkMetricCard(
                        title: 'Estimasi Laba Bersih',
                        value: _formatRupiah(totalLabaBersih),
                        subtitle: 'Omzet dikurangi harga modal barang',
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 22),

                // 3. KARTU BAWAH
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        flex: 11,
                        child: buildChartCard(fixedHeight: false),
                      ),
                      const SizedBox(width: 22),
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

  Widget _buildWhiteMetricCard({
    required String title,
    required String value,
    required String subtitle,
    bool compact = false,
  }) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 14 : 22,
        vertical: compact ? 16 : 22,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: compact ? 12 : 13,
              fontWeight: FontWeight.w500,
              color: const Color(0xFF334155),
            ),
          ),
          SizedBox(height: compact ? 8 : 10),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(
                fontSize: compact ? 19 : 24,
                fontWeight: FontWeight.bold,
                color: const Color(0xFF0A0A0A),
              ),
            ),
          ),
          SizedBox(height: compact ? 8 : 10),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: compact ? 11 : 11.5,
              color: const Color(0xFF64748B),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDarkMetricCard({
    required String title,
    required String value,
    required String subtitle,
    bool compact = false,
  }) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 14 : 22,
        vertical: compact ? 16 : 22,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFF3C4E4C),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: compact ? 12 : 13,
              fontWeight: FontWeight.w500,
              color: const Color(0xFFE2E8F0),
            ),
          ),
          SizedBox(height: compact ? 8 : 10),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(
                fontSize: compact ? 19 : 24,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
          ),
          SizedBox(height: compact ? 8 : 10),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: compact ? 11 : 11.5,
              color: const Color(0xFFCBD5E1),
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
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2)),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500, color: Color(0xFF475569)),
        ),
      ],
    );
  }
}