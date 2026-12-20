import 'dart:async';
import '../models/jasa_model.dart';
import '../models/kategori_model.dart';
import '../models/laporan_model.dart';
import '../models/stok_model.dart';
import '../models/toko_model.dart';
import '../services/app_storage_service.dart';
import '../services/database_service.dart';
import '../services/sheets_sync_service.dart';
import 'resep_controller.dart';

class CartItemModel {
  final String tipeItem; // 'produk' atau 'jasa'
  final String kodeItem;
  final String namaItem;
  final String satuan;
  final String? gambar;
  final int hargaModal;
  int hargaJual;
  final bool hargaFleksibel;
  final int maxStok; // Berlaku untuk produk
  int qty;

  CartItemModel({
    required this.tipeItem,
    required this.kodeItem,
    required this.namaItem,
    required this.satuan,
    this.gambar,
    required this.hargaModal,
    required this.hargaJual,
    this.hargaFleksibel = false,
    this.maxStok = 999999,
    this.qty = 1,
  });

  int get subtotal => hargaJual * qty;
  int get totalModal => hargaModal * qty;
}

class KasirController {
  final DatabaseService _dbService = DatabaseService.instance;
  final ResepController _resepController = ResepController();

  Future<TokoModel> ambilProfilToko() async {
    return await _dbService.getPengaturanToko();
  }

  /// Mengambil daftar produk. Jika mode Kuliner/Kafe/F&B aktif dan produk memiliki
  /// resep (BOM), stok & HPP otomatis disesuaikan dari sisa saldo bahan baku terkini.
  Future<List<StokModel>> ambilSemuaProduk() async {
    final semuaProduk = await _dbService.getAllStok();
    final isKuliner = await _resepController.isModeKulinerAktif();
    if (!isKuliner) return semuaProduk;

    final mapBom = await _resepController.ambilSemuaRingkasanBom();
    if (mapBom.isEmpty) return semuaProduk;

    return semuaProduk.map((p) {
      final bom = mapBom[p.kode];
      if (bom == null || !bom.punyaResep) return p;

      return StokModel(
        id: p.id,
        kode: p.kode,
        nama: p.nama,
        kategori: p.kategori,
        satuan: p.satuan,
        rak: p.rak,
        modal: bom.hppOtomatis > 0 ? bom.hppOtomatis : p.modal,
        jual: p.jual,
        stok: bom.porsiSiapJual,
        minStok: p.minStok,
        gambar: p.gambar,
      );
    }).toList();
  }

  Future<List<JasaModel>> ambilSemuaJasa() async {
    return await _dbService.getAllJasa();
  }

  Future<List<KategoriModel>> ambilSemuaKategori() async {
    return await _dbService.getAllKategori();
  }

  Future<List<LaporanModel>> ambilRiwayatTransaksiKasir() async {
    return await _dbService.getAllLaporan();
  }

  Future<String> generateNomorNota() async {
    final now = DateTime.now();
    final ymd =
        '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}';
    final prefix = 'INV-$ymd-';

    final semuaLaporan = await _dbService.getAllLaporan();
    final notaHariIni =
        semuaLaporan.where((e) => e.noNota.startsWith(prefix)).length;
    final urutan = (notaHariIni + 1).toString().padLeft(3, '0');
    return '$prefix$urutan';
  }

  Future<void> _pastikanWebhookTerisi() async {
    if (SheetsSyncService.instance.isConfigured) return;
    final url = await AppStorageService.instance.bacaWebhookUrl();
    if (url.isNotEmpty) {
      SheetsSyncService.instance.webhookUrl = url;
    }
  }

  Future<void> _kirimTransaksiDiLatar({
    required String noNota,
    required String tanggal,
    required String namaKasir,
    required String metodeBayar,
    required String ringkasanItem,
    required int totalBelanja,
    required int totalLaba,
    required int komponenJasa,
    required int komponenBarang,
    required int diskon,
    required int totalModal,
    required String namaPelanggan,
    required String catatan,
    required List<DetailLaporanModel> items,
  }) async {
    await _pastikanWebhookTerisi();
    await SheetsSyncService.instance.kirimTransaksiBaru(
      noNota: noNota,
      tanggal: tanggal,
      namaKasir: namaKasir,
      metodeBayar: metodeBayar,
      ringkasanItem: ringkasanItem,
      totalBelanja: totalBelanja,
      totalLaba: totalLaba,
      komponenJasa: komponenJasa,
      komponenBarang: komponenBarang,
      diskon: diskon,
      totalModal: totalModal,
      namaPelanggan: namaPelanggan,
      catatan: catatan,
      items: items,
    );
  }

  Future<LaporanModel> simpanTransaksiKasir({
    required List<CartItemModel> keranjang,
    required String namaKasir,
    required String namaPelanggan,
    required String metodeBayar,
    required int potonganHarga,
    required int uangDiterima,
    required String catatan,
  }) async {
    final noNota = await generateNomorNota();
    final waktuTransaksi = DateTime.now();
    final komponenJasa = keranjang
        .where((item) => item.tipeItem == 'jasa')
        .fold<int>(0, (sum, item) => sum + item.subtotal);
    final komponenBarang = keranjang
        .where((item) => item.tipeItem != 'jasa')
        .fold<int>(0, (sum, item) => sum + item.subtotal);
    final subtotal = komponenJasa + komponenBarang;
    final totalModal =
        keranjang.fold<int>(0, (sum, item) => sum + item.totalModal);
    final totalBayar = (subtotal - potonganHarga).clamp(0, 999999999);
    final totalLaba = totalBayar - totalModal;
    final kembalian = metodeBayar == 'Tunai'
        ? (uangDiterima - totalBayar).clamp(0, 999999999)
        : 0;
    final pelangganFinal = namaPelanggan.trim().isEmpty
        ? 'Pelanggan Umum'
        : namaPelanggan.trim();

    final detailItems = keranjang
        .map(
          (c) => DetailLaporanModel(
            tipeItem: c.tipeItem,
            kodeItem: c.kodeItem,
            namaItem: c.namaItem,
            qty: c.qty,
            satuan: c.satuan,
            hargaModal: c.hargaModal,
            hargaJual: c.hargaJual,
            hargaFleksibel: c.hargaFleksibel,
          ),
        )
        .toList();

    final laporanBaru = LaporanModel(
      noNota: noNota,
      tanggal: waktuTransaksi,
      namaKasir: namaKasir,
      namaPelanggan: pelangganFinal,
      metodeBayar: metodeBayar,
      totalModal: totalModal,
      totalBayar: totalBayar,
      uangDiterima: metodeBayar == 'Tunai' ? uangDiterima : totalBayar,
      kembalian: kembalian,
      catatan: catatan.trim(),
      items: detailItems,
    );

    // 1. Simpan ke SQLite lokal terlebih dahulu (Offline-First)
    await _dbService.insertLaporan(laporanBaru);

    // 2. Potong otomatis stok bahan baku untuk menu yang memiliki resep (BOM)
    final isKuliner = await _resepController.isModeKulinerAktif();
    if (isKuliner) {
      for (final item in keranjang) {
        if (item.tipeItem == 'produk' && item.qty > 0) {
          await _resepController.potongBahanBakuDariPenjualan(
            kodeProduk: item.kodeItem,
            qtyTerjual: item.qty,
          );
        }
      }
    }

    // 3. Kirim ke Google Sheets di latar belakang tanpa memblokir struk kasir
    final ringkasanItem = keranjang
        .map((c) => '${c.namaItem} (${c.qty} ${c.satuan})')
        .join(', ');

    unawaited(
      _kirimTransaksiDiLatar(
        noNota: noNota,
        tanggal: waktuTransaksi.toIso8601String(),
        namaKasir: namaKasir,
        metodeBayar: metodeBayar,
        ringkasanItem: ringkasanItem,
        totalBelanja: totalBayar,
        totalLaba: totalLaba,
        komponenJasa: komponenJasa,
        komponenBarang: komponenBarang,
        diskon: potonganHarga,
        totalModal: totalModal,
        namaPelanggan: pelangganFinal,
        catatan: catatan.trim(),
        items: detailItems,
      ),
    );

    return laporanBaru;
  }
}