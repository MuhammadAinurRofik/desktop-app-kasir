import 'package:material_ui/material_ui.dart';
import '../../../controllers/refund_controller.dart';
import '../../../models/refund_model.dart';

class RefundDialog extends StatefulWidget {
  final String idLaporan;
  final String kodeProdukAwal;
  final String namaProdukAwal;
  final int qtyMaksimal;
  final int hargaSatuanAwal;
  final int hppSatuanAwal;
  final String namaPetugas;

  /// Default true untuk ritel (barang kembali), false untuk kuliner (makanan sudah dibuat)
  final bool defaultKembalikanStok;

  const RefundDialog({
    super.key,
    required this.idLaporan,
    required this.kodeProdukAwal,
    required this.namaProdukAwal,
    required this.qtyMaksimal,
    required this.hargaSatuanAwal,
    required this.hppSatuanAwal,
    required this.namaPetugas,
    this.defaultKembalikanStok = true,
  });

  @override
  State<RefundDialog> createState() => _RefundDialogState();
}

class _RefundDialogState extends State<RefundDialog> {
  final RefundController _controller = RefundController();
  late final TextEditingController _namaCtrl;
  late final TextEditingController _qtyCtrl;
  late final TextEditingController _nominalCtrl;
  final TextEditingController _alasanCtrl = TextEditingController();

  late bool _kembalikanStok;
  String? _errorText;
  bool _sedangProses = false;

  @override
  void initState() {
    super.initState();
    _namaCtrl = TextEditingController(text: widget.namaProdukAwal);
    _qtyCtrl = TextEditingController(text: '1');
    _nominalCtrl = TextEditingController(
      text: widget.hargaSatuanAwal.toString(),
    );
    _kembalikanStok = widget.defaultKembalikanStok;
  }

  @override
  void dispose() {
    _namaCtrl.dispose();
    _qtyCtrl.dispose();
    _nominalCtrl.dispose();
    _alasanCtrl.dispose();
    super.dispose();
  }

  void _hitungUlangNominal() {
    final qty = int.tryParse(_qtyCtrl.text.trim()) ?? 0;
    if (qty > 0 && widget.hargaSatuanAwal > 0) {
      _nominalCtrl.text = (qty * widget.hargaSatuanAwal).toString();
    }
    setState(() {});
  }

  Future<void> _simpanRefund() async {
    final qty = int.tryParse(_qtyCtrl.text.trim()) ?? 0;
    final nominal = int.tryParse(
          _nominalCtrl.text.replaceAll('.', '').replaceAll(',', '').trim(),
        ) ??
        0;
    final alasan = _alasanCtrl.text.trim();

    if (qty <= 0) {
      setState(() => _errorText = 'Jumlah refund minimal 1.');
      return;
    }
    if (widget.qtyMaksimal > 0 && qty > widget.qtyMaksimal) {
      setState(() => _errorText =
          'Jumlah refund tidak boleh melebihi jumlah beli (${widget.qtyMaksimal}).');
      return;
    }
    if (nominal <= 0) {
      setState(() => _errorText = 'Nominal uang kembali harus lebih dari Rp 0.');
      return;
    }
    if (alasan.isEmpty) {
      setState(() => _errorText = 'Alasan refund wajib diisi.');
      return;
    }

    setState(() {
      _sedangProses = true;
      _errorText = null;
    });

    final refund = RefundModel(
      id: 'RFD-${DateTime.now().millisecondsSinceEpoch}',
      idLaporan: widget.idLaporan,
      tanggal: DateTime.now(),
      kodeProduk: widget.kodeProdukAwal,
      namaProduk: _namaCtrl.text.trim().isEmpty
          ? widget.namaProdukAwal
          : _namaCtrl.text.trim(),
      qtyRefund: qty,
      nominalRefund: nominal,
      hppRefund: widget.hppSatuanAwal * qty,
      kembalikanStok: _kembalikanStok,
      alasan: alasan,
      diprosesOleh: widget.namaPetugas,
    );

    final err = await _controller.prosesRefund(refund);
    if (!mounted) return;

    if (err != null) {
      setState(() {
        _sedangProses = false;
        _errorText = err;
      });
      return;
    }

    Navigator.pop(context, refund);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.white,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      titlePadding: const EdgeInsets.fromLTRB(18, 16, 12, 8),
      contentPadding: const EdgeInsets.fromLTRB(18, 8, 18, 8),
      actionsPadding: const EdgeInsets.fromLTRB(18, 8, 18, 16),
      title: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: const Color(0xFFFEE2E2),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.assignment_return_rounded,
              color: Color(0xFFDC2626),
              size: 19,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Proses Refund / Retur',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold),
                ),
                Text(
                  'Nota: ${widget.idLaporan}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFF64748B),
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: _sedangProses ? null : () => Navigator.pop(context),
            icon: const Icon(Icons.close, size: 20),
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
              if (_errorText != null) ...[
                Container(
                  padding: const EdgeInsets.all(10),
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFFCA5A5)),
                  ),
                  child: Text(
                    _errorText!,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFFDC2626),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
              const Text(
                'Nama Produk / Menu',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _namaCtrl,
                decoration: InputDecoration(
                  isDense: true,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    flex: 2,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Qty (Maks: ${widget.qtyMaksimal})',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          controller: _qtyCtrl,
                          keyboardType: TextInputType.number,
                          onChanged: (_) => _hitungUlangNominal(),
                          decoration: InputDecoration(
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 11),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 3,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Uang Dikembalikan (Rp)',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          controller: _nominalCtrl,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            prefixText: 'Rp ',
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 11),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              // Switch Perlakuan Stok (Ritel vs Kuliner)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: _kembalikanStok
                      ? const Color(0xFFF0FDF4)
                      : const Color(0xFFFFF7ED),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: _kembalikanStok
                        ? const Color(0xFFBBF7D0)
                        : const Color(0xFFFED7AA),
                  ),
                ),
                child: SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  value: _kembalikanStok,
                  activeThumbColor: const Color(0xFF059669),
                  title: Text(
                    _kembalikanStok
                        ? 'Kembalikan ke Stok / Gudang'
                        : 'Jangan Kembalikan ke Stok',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  subtitle: Text(
                    _kembalikanStok
                        ? 'Cocok untuk barang ritel utuh atau salah input kasir sebelum diproses.'
                        : 'Cocok untuk makanan yang sudah dimasak atau barang retur rusak.',
                    style: const TextStyle(
                      fontSize: 11,
                      height: 1.35,
                      color: Color(0xFF475569),
                    ),
                  ),
                  onChanged: (val) => setState(() => _kembalikanStok = val),
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Alasan Refund / Retur *',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _alasanCtrl,
                maxLines: 2,
                decoration: InputDecoration(
                  hintText:
                      'Contoh: Salah pesan menu / barang cacat / salah input kasir',
                  hintStyle:
                      const TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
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
                  onPressed:
                      _sedangProses ? null : () => Navigator.pop(context),
                  style: OutlinedButton.styleFrom(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: const Text(
                    'Batal',
                    style: TextStyle(color: Color(0xFF64748B)),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: SizedBox(
                height: 42,
                child: ElevatedButton.icon(
                  onPressed: _sedangProses ? null : _simpanRefund,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFDC2626),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  icon: const Icon(Icons.check_rounded, size: 18),
                  label: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      _sedangProses ? 'Memproses...' : 'Konfirmasi Refund',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}