import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../../controllers/diskon_controller.dart';
import '../../models/diskon_model.dart';
import '../../services/database_service.dart';

class AdminDiskonView extends StatefulWidget {
  const AdminDiskonView({super.key});

  @override
  State<AdminDiskonView> createState() => _AdminDiskonViewState();
}

class _AdminDiskonViewState extends State<AdminDiskonView> {
  final DiskonController _controller = DiskonController();
  final TextEditingController _cariCtrl = TextEditingController();

  List<DiskonModel> _daftarDiskon = [];
  String _filterStatus = 'Semua';
  String _kataKunci = '';
  bool _isLoading = true;

  static const Color _navyPrimary = Color(0xFF0B4B6C);
  static const Color _navyDark = Color(0xFF07364F);
  static const Color _orangeAccent = Color(0xFFF26E11);
  static const Color _orangeSoft = Color(0xFFFFF7ED);
  static const Color _iceBgLight = Color(0xFFEEF7FC);
  static const Color _iceSoft = Color(0xFFE0F2FE);
  static const Color _iceBorder = Color(0xFFBAE6FD);

  @override
  void initState() {
    super.initState();
    _muatData();
  }

  @override
  void dispose() {
    _cariCtrl.dispose();
    super.dispose();
  }

  Future<void> _muatData() async {
    setState(() => _isLoading = true);
    final db = await DatabaseService.instance.database;
    final list = await _controller.ambilSemuaDiskon(db);
    if (!mounted) return;
    setState(() {
      _daftarDiskon = list;
      _isLoading = false;
    });
  }

  List<DiskonModel> get _diskonTersaring {
    return _daftarDiskon.where((d) {
      final status = d.statusLabel();
      final cocokStatus = _filterStatus == 'Semua' || status == _filterStatus;
      final q = _kataKunci.trim().toLowerCase();
      final cocokCari = q.isEmpty ||
          d.kodeVoucher.toLowerCase().contains(q) ||
          d.namaPromo.toLowerCase().contains(q);
      return cocokStatus && cocokCari;
    }).toList();
  }

  String _formatRupiah(int angka) {
    final str = angka.abs().toString();
    final buffer = StringBuffer();
    for (int i = 0; i < str.length; i++) {
      if (i > 0 && (str.length - i) % 3 == 0) buffer.write('.');
      buffer.write(str[i]);
    }
    return 'Rp $buffer';
  }

  String _formatTanggalJam(DateTime dt) {
    const bln = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des'
    ];
    final jam = dt.hour.toString().padLeft(2, '0');
    final mnt = dt.minute.toString().padLeft(2, '0');
    return '${dt.day} ${bln[dt.month - 1]} ${dt.year} • $jam:$mnt';
  }

  Future<DateTime?> _pilihTanggalDanJam(DateTime awal) async {
    final tgl = await showDatePicker(
      context: context,
      initialDate: awal,
      firstDate: DateTime(2024),
      lastDate: DateTime(2035),
    );
    if (tgl == null || !mounted) return null;

    final jam = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(awal),
    );
    if (jam == null) {
      return DateTime(tgl.year, tgl.month, tgl.day, awal.hour, awal.minute);
    }
    return DateTime(tgl.year, tgl.month, tgl.day, jam.hour, jam.minute);
  }

  Future<void> _konfirmasiHapus(DiskonModel d) async {
    final setuju = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Hapus Voucher Diskon?',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        content: Text(
          'Voucher "${d.namaPromo}" (${d.kodeVoucher}) akan dihapus permanen dari daftar promo.',
          style: const TextStyle(fontSize: 13, color: Color(0xFF475569)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child:
                const Text('Batal', style: TextStyle(color: Color(0xFF64748B))),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text('Hapus',
                style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (setuju == true) {
      final db = await DatabaseService.instance.database;
      await _controller.hapusDiskon(db, d.id);
      await _muatData();
    }
  }

  Future<void> _bukaFormDiskon([DiskonModel? editData]) async {
    final kodeCtrl = TextEditingController(
      text: editData?.kodeVoucher ??
          'PROMO${DateTime.now().millisecondsSinceEpoch.toString().substring(8)}',
    );
    final namaCtrl = TextEditingController(text: editData?.namaPromo ?? '');
    final nilaiCtrl = TextEditingController(
      text: editData != null ? editData.nilaiPotongan.toString() : '',
    );
    final minBelanjaCtrl = TextEditingController(
      text: editData != null ? editData.minBelanja.toString() : '0',
    );
    final maksPotCtrl = TextEditingController(
      text: editData != null ? editData.maksPotongan.toString() : '0',
    );

    String tipePotongan = editData?.tipePotongan ?? 'nominal';
    DateTime tglMulai = editData?.tanggalMulai ?? DateTime.now();
    DateTime tglSelesai =
        editData?.tanggalSelesai ?? DateTime.now().add(const Duration(days: 3));
    final bool aktif = editData?.aktif ?? true;
    String? errorForm;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateDialog) {
          final isNarrow = MediaQuery.of(ctx).size.width < 520;

          final fieldKode = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Kode Voucher',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              TextField(
                controller: kodeCtrl,
                textCapitalization: TextCapitalization.characters,
                decoration: InputDecoration(
                  hintText: 'LEBARAN26',
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10)),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                ),
              ),
            ],
          );

          final fieldNama = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Nama Promo / Perayaan',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              TextField(
                controller: namaCtrl,
                decoration: InputDecoration(
                  hintText: 'Promo Hari Raya / Akhir Tahun',
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10)),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                ),
              ),
            ],
          );

          final fieldNilai = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                tipePotongan == 'nominal'
                    ? 'Nominal Potongan (Rp)'
                    : 'Persentase Diskon (%)',
                style:
                    const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: nilaiCtrl,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  prefixText: tipePotongan == 'nominal' ? 'Rp ' : null,
                  suffixText: tipePotongan == 'persen' ? '%' : null,
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10)),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                ),
              ),
            ],
          );

          final fieldMinBelanja = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Minimal Belanja (Rp)',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              TextField(
                controller: minBelanjaCtrl,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  prefixText: 'Rp ',
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10)),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                ),
              ),
            ],
          );

          Widget buildDateButton({
            required String label,
            required DateTime value,
            required IconData icon,
            required VoidCallback onTap,
          }) {
            return InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFCBD5E1)),
                  color: const Color(0xFFF8FAFC),
                ),
                child: Row(
                  children: [
                    Icon(icon, size: 18, color: _navyPrimary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            label,
                            style: const TextStyle(
                              fontSize: 10.5,
                              color: Color(0xFF64748B),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _formatTanggalJam(value),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          return AlertDialog(
            backgroundColor: Colors.white,
            insetPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            titlePadding: const EdgeInsets.fromLTRB(18, 16, 12, 0),
            contentPadding: const EdgeInsets.fromLTRB(18, 14, 18, 8),
            actionsPadding: const EdgeInsets.fromLTRB(18, 8, 18, 16),
            title: Row(
              children: [
                Expanded(
                  child: Text(
                    editData == null
                        ? 'Tambah Voucher / Promo'
                        : 'Edit Voucher Diskon',
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(ctx),
                  icon: const Icon(Icons.close, size: 20),
                ),
              ],
            ),
            content: SizedBox(
              width: 480,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (errorForm != null) ...[
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEE2E2),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(errorForm!,
                            style: const TextStyle(
                                fontSize: 12, color: Color(0xFFDC2626))),
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (isNarrow) ...[
                      fieldKode,
                      const SizedBox(height: 12),
                      fieldNama,
                    ] else
                      Row(
                        children: [
                          Expanded(flex: 2, child: fieldKode),
                          const SizedBox(width: 10),
                          Expanded(flex: 3, child: fieldNama),
                        ],
                      ),
                    const SizedBox(height: 14),
                    const Text('Jenis Potongan',
                        style: TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: ChoiceChip(
                            label: Center(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  isNarrow
                                      ? 'Rupiah (Rp)'
                                      : 'Potongan Rupiah (Rp)',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12.5,
                                    color: tipePotongan == 'nominal'
                                        ? Colors.white
                                        : const Color(0xFF0F172A),
                                  ),
                                ),
                              ),
                            ),
                            selected: tipePotongan == 'nominal',
                            selectedColor: _navyPrimary,
                            showCheckmark: false,
                            onSelected: (_) =>
                                setStateDialog(() => tipePotongan = 'nominal'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ChoiceChip(
                            label: Center(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  isNarrow ? 'Persen (%)' : 'Persentase (%)',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12.5,
                                    color: tipePotongan == 'persen'
                                        ? Colors.white
                                        : const Color(0xFF0F172A),
                                  ),
                                ),
                              ),
                            ),
                            selected: tipePotongan == 'persen',
                            selectedColor: _navyPrimary,
                            showCheckmark: false,
                            onSelected: (_) =>
                                setStateDialog(() => tipePotongan = 'persen'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    if (isNarrow) ...[
                      fieldNilai,
                      const SizedBox(height: 12),
                      fieldMinBelanja,
                    ] else
                      Row(
                        children: [
                          Expanded(child: fieldNilai),
                          const SizedBox(width: 10),
                          Expanded(child: fieldMinBelanja),
                        ],
                      ),
                    if (tipePotongan == 'persen') ...[
                      const SizedBox(height: 12),
                      const Text(
                          'Maksimal Potongan Rupiah (0 = Tanpa Batas Maksimal)',
                          style: TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 6),
                      TextField(
                        controller: maksPotCtrl,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          prefixText: 'Rp ',
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10)),
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 11),
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    const Text('Periode Waktu Promo Berlaku',
                        style: TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    if (isNarrow) ...[
                      buildDateButton(
                        label: 'Mulai Berlaku',
                        value: tglMulai,
                        icon: Icons.event_available_rounded,
                        onTap: () async {
                          final pilih = await _pilihTanggalDanJam(tglMulai);
                          if (pilih != null) {
                            setStateDialog(() => tglMulai = pilih);
                          }
                        },
                      ),
                      const SizedBox(height: 8),
                      buildDateButton(
                        label: 'Berakhir Pada',
                        value: tglSelesai,
                        icon: Icons.event_busy_rounded,
                        onTap: () async {
                          final pilih = await _pilihTanggalDanJam(tglSelesai);
                          if (pilih != null) {
                            setStateDialog(() => tglSelesai = pilih);
                          }
                        },
                      ),
                    ] else
                      Row(
                        children: [
                          Expanded(
                            child: buildDateButton(
                              label: 'Mulai Berlaku',
                              value: tglMulai,
                              icon: Icons.event_available_rounded,
                              onTap: () async {
                                final pilih =
                                    await _pilihTanggalDanJam(tglMulai);
                                if (pilih != null) {
                                  setStateDialog(() => tglMulai = pilih);
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: buildDateButton(
                              label: 'Berakhir Pada',
                              value: tglSelesai,
                              icon: Icons.event_busy_rounded,
                              onTap: () async {
                                final pilih =
                                    await _pilihTanggalDanJam(tglSelesai);
                                if (pilih != null) {
                                  setStateDialog(() => tglSelesai = pilih);
                                }
                              },
                            ),
                          ),
                        ],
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
                            style: TextStyle(color: Color(0xFF64748B))),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: SizedBox(
                      height: 42,
                      child: ElevatedButton(
                        onPressed: () async {
                          final nama = namaCtrl.text.trim();
                          final kode = kodeCtrl.text.trim().toUpperCase();
                          final nilai = int.tryParse(nilaiCtrl.text.trim()) ?? 0;
                          final minBelanja =
                              int.tryParse(minBelanjaCtrl.text.trim()) ?? 0;
                          final maksPot =
                              int.tryParse(maksPotCtrl.text.trim()) ?? 0;

                          if (nama.isEmpty || kode.isEmpty || nilai <= 0) {
                            setStateDialog(() => errorForm =
                                'Kode voucher, nama promo, dan nilai potongan wajib diisi.');
                            return;
                          }
                          if (tipePotongan == 'persen' && nilai > 100) {
                            setStateDialog(() => errorForm =
                                'Diskon persentase maksimal 100%.');
                            return;
                          }
                          if (tglSelesai.isBefore(tglMulai)) {
                            setStateDialog(() => errorForm =
                                'Waktu selesai tidak boleh lebih awal dari waktu mulai.');
                            return;
                          }

                          final baru = DiskonModel(
                            id: editData?.id ??
                                'DSC-${DateTime.now().millisecondsSinceEpoch}',
                            kodeVoucher: kode,
                            namaPromo: nama,
                            tipePotongan: tipePotongan,
                            nilaiPotongan: nilai,
                            minBelanja: minBelanja < 0 ? 0 : minBelanja,
                            maksPotongan: maksPot < 0 ? 0 : maksPot,
                            tanggalMulai: tglMulai,
                            tanggalSelesai: tglSelesai,
                            aktif: aktif,
                          );

                          final db = await DatabaseService.instance.database;
                          await _controller.simpanDiskon(db, baru);
                          if (ctx.mounted) Navigator.pop(ctx);
                          await _muatData();
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _orangeAccent,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10)),
                        ),
                        child: const Text('Simpan Voucher',
                            style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildStatCard({
    required String label,
    required int jumlah,
    required IconData icon,
    required Color accentColor,
    required Color bgSoft,
    bool isCompact = false,
  }) {
    if (isCompact) {
      return Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _iceBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: bgSoft,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(icon, color: accentColor, size: 16),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFF64748B),
                        fontWeight: FontWeight.w600,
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
                  '$jumlah Voucher',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _iceBorder),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: bgSoft,
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(icon, color: accentColor, size: 22),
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
                      fontSize: 12,
                      color: Color(0xFF64748B),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '$jumlah Voucher',
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDashedDivider() {
    return LayoutBuilder(
      builder: (context, constraints) {
        const dashWidth = 5.0;
        const dashSpace = 4.0;
        final count =
            (constraints.constrainWidth() / (dashWidth + dashSpace)).floor();
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(count, (_) {
            return const SizedBox(
              width: dashWidth,
              height: 1.2,
              child: DecoratedBox(
                decoration: BoxDecoration(color: Color(0xFFCBD5E1)),
              ),
            );
          }),
        );
      },
    );
  }

  Widget _buildVoucherCard(DiskonModel d) {
    final berlaku = d.isSedangBerlaku();
    final status = d.statusLabel();

    Color badgeBg = const Color(0xFFF1F5F9);
    Color badgeText = const Color(0xFF64748B);
    Color dotColor = const Color(0xFF94A3B8);

    if (berlaku) {
      badgeBg = const Color(0xFFDCFCE7);
      badgeText = const Color(0xFF15803D);
      dotColor = const Color(0xFF16A34A);
    } else if (status == 'Terjadwal') {
      badgeBg = const Color(0xFFFEF3C7);
      badgeText = const Color(0xFFB45309);
      dotColor = const Color(0xFFD97706);
    } else if (status == 'Kedaluwarsa') {
      badgeBg = const Color(0xFFFEE2E2);
      badgeText = const Color(0xFFB91C1C);
      dotColor = const Color(0xFFDC2626);
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: berlaku ? _orangeAccent.withValues(alpha: 0.75) : _iceBorder,
          width: berlaku ? 1.5 : 1.1,
        ),
        boxShadow: [
          BoxShadow(
            color: _navyPrimary.withValues(alpha: 0.045),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // BAGIAN ATAS KARTU: Kode Voucher + Status Pill
          Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
            decoration: BoxDecoration(
              color: berlaku ? _orangeSoft : _iceBgLight.withValues(alpha: 0.65),
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(17)),
            ),
            child: Row(
              children: [
                Flexible(
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                    decoration: BoxDecoration(
                      color: _navyPrimary,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.local_offer_rounded,
                            size: 13, color: Colors.white),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            d.kodeVoucher,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontFamily: 'monospace',
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                              letterSpacing: 0.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                InkWell(
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: d.kodeVoucher));
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content:
                            Text('Kode voucher "${d.kodeVoucher}" disalin'),
                        duration: const Duration(milliseconds: 1400),
                      ),
                    );
                  },
                  borderRadius: BorderRadius.circular(6),
                  child: const Padding(
                    padding: EdgeInsets.all(4),
                    child: Icon(Icons.copy_rounded,
                        size: 15, color: Color(0xFF64748B)),
                  ),
                ),
                const SizedBox(width: 4),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: badgeBg,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: dotColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        status,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.bold,
                          color: badgeText,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // BAGIAN TENGAH: Nama Promo, Nilai Diskon, Syarat & Jadwal
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        d.namaPromo,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 7),
                        decoration: BoxDecoration(
                          color: berlaku
                              ? _orangeSoft
                              : const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: berlaku
                                ? _orangeAccent.withValues(alpha: 0.25)
                                : const Color(0xFFE2E8F0),
                          ),
                        ),
                        child: Text(
                          d.tipePotongan == 'persen'
                              ? 'Diskon ${d.nilaiPotongan}% ${d.maksPotongan > 0 ? "(Maks ${_formatRupiah(d.maksPotongan)})" : ""}'
                              : 'Potongan ${_formatRupiah(d.nilaiPotongan)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.bold,
                            color: d.aktif
                                ? _orangeAccent
                                : const Color(0xFF64748B),
                          ),
                        ),
                      ),
                    ],
                  ),
                  Column(
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.shopping_bag_outlined,
                              size: 14, color: Color(0xFF64748B)),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              d.minBelanja > 0
                                  ? 'Min. belanja ${_formatRupiah(d.minBelanja)}'
                                  : 'Tanpa minimal belanja',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                color: Color(0xFF475569),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(Icons.schedule_rounded,
                              size: 14, color: Color(0xFF64748B)),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              '${_formatTanggalJam(d.tanggalMulai)}  —  ${_formatTanggalJam(d.tanggalSelesai)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: Color(0xFF64748B),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          // GARIS PUTUS-PUTUS KUPON
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: _buildDashedDivider(),
          ),

          // FOOTER AKSI: Toggle Aktif + Edit + Hapus
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Transform.scale(
                      scale: 0.85,
                      child: Switch(
                        value: d.aktif,
                        activeThumbColor: _orangeAccent,
                        onChanged: (val) async {
                          final db = await DatabaseService.instance.database;
                          await _controller.ubahStatusAktif(db, d.id, val);
                          await _muatData();
                        },
                      ),
                    ),
                    Text(
                      d.aktif ? 'Aktif' : 'Nonaktif',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: d.aktif
                            ? const Color(0xFF0F172A)
                            : const Color(0xFF94A3B8),
                      ),
                    ),
                  ],
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => _bukaFormDiskon(d),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _navyPrimary,
                        side: const BorderSide(color: _iceBorder),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 6),
                        minimumSize: const Size(0, 32),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8)),
                      ),
                      icon: const Icon(Icons.edit_outlined, size: 14),
                      label: const Text('Edit',
                          style: TextStyle(
                              fontSize: 11.5, fontWeight: FontWeight.w600)),
                    ),
                    const SizedBox(width: 6),
                    IconButton(
                      tooltip: 'Hapus Voucher',
                      onPressed: () => _konfirmasiHapus(d),
                      style: IconButton.styleFrom(
                        backgroundColor: const Color(0xFFFEF2F2),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8)),
                        minimumSize: const Size(32, 32),
                        padding: EdgeInsets.zero,
                      ),
                      icon: const Icon(Icons.delete_outline,
                          size: 16, color: Color(0xFFDC2626)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _iceBorder),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.local_offer_outlined,
              size: 46, color: Color(0xFF94A3B8)),
          const SizedBox(height: 12),
          Text(
            _daftarDiskon.isEmpty
                ? 'Belum Ada Voucher Diskon'
                : 'Voucher Tidak Ditemukan',
            textAlign: TextAlign.center,
            style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Color(0xFF334155)),
          ),
          const SizedBox(height: 4),
          Text(
            _daftarDiskon.isEmpty
                ? 'Klik "Tambah Voucher" untuk membuat promo perayaan toko.'
                : 'Coba ubah filter status atau kata kunci pencarian.',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13, color: Color(0xFF64748B)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final totalVoucher = _daftarDiskon.length;
    final totalAktif = _daftarDiskon.where((d) => d.isSedangBerlaku()).length;
    final totalNonaktif = _daftarDiskon.where((d) => !d.aktif).length;
    final listTampil = _diskonTersaring;

    return Scaffold(
      backgroundColor: _iceBgLight,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isCompact = constraints.maxWidth < 760;

          final filterChips = Wrap(
            spacing: 8,
            runSpacing: 6,
            children: ['Semua', 'Aktif Berjalan', 'Terjadwal', 'Nonaktif']
                .map((tab) {
              final dipilih = _filterStatus == tab;
              return ChoiceChip(
                label: Text(
                  tab,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: dipilih ? Colors.white : const Color(0xFF334155),
                  ),
                ),
                selected: dipilih,
                selectedColor: _navyDark,
                backgroundColor: const Color(0xFFF8FAFC),
                showCheckmark: false,
                onSelected: (_) => setState(() => _filterStatus = tab),
              );
            }).toList(),
          );

          final searchBox = TextField(
            controller: _cariCtrl,
            onChanged: (val) => setState(() => _kataKunci = val),
            style: const TextStyle(fontSize: 13),
            decoration: InputDecoration(
              hintText: 'Cari kode atau nama promo...',
              hintStyle:
                  const TextStyle(fontSize: 12.5, color: Color(0xFF94A3B8)),
              prefixIcon: const Icon(Icons.search_rounded,
                  size: 18, color: Color(0xFF64748B)),
              suffixIcon: _kataKunci.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.close, size: 16),
                      onPressed: () {
                        _cariCtrl.clear();
                        setState(() => _kataKunci = '');
                      },
                    )
                  : null,
              isDense: true,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
              ),
            ),
          );

          // ============================================================
          // MODE MOBILE (< 760 px) — Full Scrollable & Tanpa Terpotong
          // ============================================================
          if (isCompact) {
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Manajemen Diskon & Voucher',
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Atur promo perayaan & jadwal voucher yang otomatis muncul di kasir.',
                    style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 44,
                    child: ElevatedButton.icon(
                      onPressed: () => _bukaFormDiskon(),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _orangeAccent,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      icon: const Icon(Icons.add_rounded, size: 20),
                      label: const Text('Tambah Voucher',
                          style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // 2 Kartu Statistik Kompak
                  Row(
                    children: [
                      _buildStatCard(
                        label: 'Total',
                        jumlah: totalVoucher,
                        icon: Icons.confirmation_number_outlined,
                        accentColor: _navyPrimary,
                        bgSoft: _iceSoft,
                        isCompact: true,
                      ),
                      const SizedBox(width: 10),
                      _buildStatCard(
                        label: 'Aktif Berjalan',
                        jumlah: totalAktif,
                        icon: Icons.verified_outlined,
                        accentColor: const Color(0xFF15803D),
                        bgSoft: const Color(0xFFDCFCE7),
                        isCompact: true,
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Filter & Pencarian
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: _iceBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        filterChips,
                        const SizedBox(height: 12),
                        searchBox,
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Daftar Kartu Voucher
                  if (_isLoading)
                    const Padding(
                      padding: EdgeInsets.all(32),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (listTampil.isEmpty)
                    _buildEmptyState()
                  else
                    ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: listTampil.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 14),
                      itemBuilder: (context, index) => SizedBox(
                        height: 278,
                        child: _buildVoucherCard(listTampil[index]),
                      ),
                    ),
                ],
              ),
            );
          }

          // ============================================================
          // MODE TABLET & DESKTOP (>= 760 px)
          // ============================================================
          return Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 1. HEADER HALAMAN
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Manajemen Diskon & Voucher',
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Atur promo perayaan & jadwal voucher yang otomatis muncul di kasir.',
                            style: TextStyle(
                                fontSize: 13, color: Color(0xFF64748B)),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    ElevatedButton.icon(
                      onPressed: () => _bukaFormDiskon(),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _orangeAccent,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 18, vertical: 14),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      icon: const Icon(Icons.add_rounded, size: 20),
                      label: const Text('Tambah Voucher',
                          style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ],
                ),

                const SizedBox(height: 18),

                // 2. RINGKASAN STATISTIK VOUCHER
                Row(
                  children: [
                    _buildStatCard(
                      label: 'Total Voucher Terdaftar',
                      jumlah: totalVoucher,
                      icon: Icons.confirmation_number_outlined,
                      accentColor: _navyPrimary,
                      bgSoft: _iceSoft,
                    ),
                    const SizedBox(width: 14),
                    _buildStatCard(
                      label: 'Sedang Aktif Berjalan',
                      jumlah: totalAktif,
                      icon: Icons.verified_outlined,
                      accentColor: const Color(0xFF15803D),
                      bgSoft: const Color(0xFFDCFCE7),
                    ),
                    const SizedBox(width: 14),
                    _buildStatCard(
                      label: 'Voucher Nonaktif',
                      jumlah: totalNonaktif,
                      icon: Icons.pause_circle_outline_rounded,
                      accentColor: const Color(0xFF64748B),
                      bgSoft: const Color(0xFFF1F5F9),
                    ),
                  ],
                ),

                const SizedBox(height: 16),

                // 3. FILTER & PENCARIAN
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: _iceBorder),
                  ),
                  child: Row(
                    children: [
                      Expanded(child: filterChips),
                      const SizedBox(width: 12),
                      SizedBox(width: 280, child: searchBox),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // 4. GRID KARTU VOUCHER
                Expanded(
                  child: _isLoading
                      ? const Center(child: CircularProgressIndicator())
                      : listTampil.isEmpty
                          ? Center(child: _buildEmptyState())
                          : GridView.builder(
                              padding: const EdgeInsets.only(bottom: 12),
                              gridDelegate:
                                  const SliverGridDelegateWithMaxCrossAxisExtent(
                                maxCrossAxisExtent: 410,
                                mainAxisExtent: 278,
                                mainAxisSpacing: 16,
                                crossAxisSpacing: 16,
                              ),
                              itemCount: listTampil.length,
                              itemBuilder: (context, index) =>
                                  _buildVoucherCard(listTampil[index]),
                            ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}