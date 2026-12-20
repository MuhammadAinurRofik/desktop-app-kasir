import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:sqflite/sqflite.dart';
import '../controllers/diskon_controller.dart';
import '../controllers/pembelian_controller.dart';
import '../controllers/pengeluaran_controller.dart';
import '../controllers/refund_controller.dart';
import '../controllers/resep_controller.dart';
import '../models/diskon_model.dart';
import '../models/jasa_model.dart';
import '../models/laporan_model.dart';
import '../models/pembelian_model.dart';
import '../models/pengeluaran_model.dart';
import '../models/refund_model.dart';
import '../models/role_model.dart';
import '../models/stok_model.dart';
import '../models/toko_model.dart';
import 'app_storage_service.dart';
import 'database_service.dart';

class SheetsSyncService {
  SheetsSyncService._();
  static final SheetsSyncService instance = SheetsSyncService._();

  String webhookUrl = '';
  Timer? _timerStok;
  Timer? _timerJasa;
  Timer? _timerTransaksi;
  Timer? _timerAkun;
  Timer? _timerRole;
  Timer? _timerDiskon;
  Timer? _timerPengeluaran;
  Timer? _timerSupplier;
  Timer? _timerPembelian;
  Timer? _timerRefund;
  Timer? _timerBahanBaku;
  Timer? _timerResepBom;

  bool _sedangTarikData = false;
  DateTime? _terakhirTarikSukses;

  static const List<String> _headersTransaksi = [
    'No Nota',
    'Waktu Transaksi',
    'Kasir',
    'Pelanggan',
    'Metode Bayar',
    'Rincian Jasa & Barang',
    'Catatan / Voucher',
    'Komponen Jasa (Rp)',
    'Komponen Barang (Rp)',
    'Diskon (Rp)',
    'Total Bayar (Rp)',
    'Total Modal (Rp)',
    'Laba Bersih (Rp)',
    'Data JSON Item (Sistem)',
  ];

  static const List<String> _headersPengeluaran = [
    'ID',
    'Waktu',
    'Jenis',
    'Kategori',
    'Keterangan',
    'Kode Produk',
    'Nama Produk',
    'Qty Terbuang',
    'Nominal Biaya / Kerugian (Rp)',
    'Dicatat Oleh',
  ];

  static const List<String> _headersSupplier = [
    'ID Supplier',
    'Nama Supplier',
    'Telepon / WA',
    'Alamat',
    'Kategori Pemasok',
  ];

  static const List<String> _headersPembelian = [
    'No PO / Nota',
    'Waktu Belanja',
    'Supplier',
    'Metode Bayar',
    'Rincian Barang / Bahan',
    'Total Belanja Modal (Rp)',
    'Catatan',
    'Dicatat Oleh',
    'Data JSON Item (Sistem)',
  ];

  static const List<String> _headersRefund = [
    'ID Refund',
    'No Nota',
    'Waktu Refund',
    'Kode Produk',
    'Nama Produk',
    'Qty Refund',
    'Nominal Refund (Rp)',
    'HPP Refund (Rp)',
    'Kembalikan Stok',
    'Alasan',
    'Diproses Oleh',
  ];

  static const List<String> _headersBahanBaku = [
    'ID Bahan',
    'Nama Bahan',
    'Satuan Terkecil',
    'Stok Tersedia',
    'Min Stok',
    'Harga per Satuan (Rp)',
  ];

  static const List<String> _headersResepBom = [
    'Kode Produk',
    'Nama Produk',
    'Rincian Bahan',
    'Data JSON (Sistem)',
  ];

  bool get isConfigured =>
      webhookUrl.trim().isNotEmpty &&
      webhookUrl.trim().startsWith('https://script.google.com/');

  Future<bool> _pastikanUrlSiap() async {
    if (!isConfigured) {
      webhookUrl = await AppStorageService.instance.bacaWebhookUrl();
    }
    return isConfigured;
  }

  void jadwalkanSyncStok({bool allowEmpty = false}) {
    if (_sedangTarikData) return;
    _timerStok?.cancel();
    _timerStok = Timer(const Duration(milliseconds: 1200), () {
      sinkronkanStokSaja(allowEmpty: allowEmpty);
    });
  }

  void jadwalkanSyncJasa({bool allowEmpty = false}) {
    if (_sedangTarikData) return;
    _timerJasa?.cancel();
    _timerJasa = Timer(const Duration(milliseconds: 1200), () {
      sinkronkanJasaSaja(allowEmpty: allowEmpty);
    });
  }

  void jadwalkanSyncTransaksi({bool allowEmpty = false}) {
    if (_sedangTarikData) return;
    _timerTransaksi?.cancel();
    _timerTransaksi = Timer(const Duration(milliseconds: 1200), () {
      sinkronkanTransaksiSaja(allowEmpty: allowEmpty);
    });
  }

  void jadwalkanSyncAkun() {
    if (_sedangTarikData) return;
    _timerAkun?.cancel();
    _timerAkun = Timer(const Duration(milliseconds: 1200), () {
      sinkronkanAkunSaja();
    });
  }

  void jadwalkanSyncRole() {
    if (_sedangTarikData) return;
    _timerRole?.cancel();
    _timerRole = Timer(const Duration(milliseconds: 1200), () {
      sinkronkanRoleSaja();
    });
  }

  void jadwalkanSyncDiskon({bool allowEmpty = false}) {
    if (_sedangTarikData) return;
    _timerDiskon?.cancel();
    _timerDiskon = Timer(const Duration(milliseconds: 1200), () {
      sinkronkanDiskonSaja(allowEmpty: allowEmpty);
    });
  }

  void jadwalkanSyncPengeluaran({bool allowEmpty = false}) {
    if (_sedangTarikData) return;
    _timerPengeluaran?.cancel();
    _timerPengeluaran = Timer(const Duration(milliseconds: 1200), () {
      sinkronkanPengeluaranSaja(allowEmpty: allowEmpty);
    });
  }

  void jadwalkanSyncSupplier({bool allowEmpty = false}) {
    if (_sedangTarikData) return;
    _timerSupplier?.cancel();
    _timerSupplier = Timer(const Duration(milliseconds: 1200), () {
      sinkronkanSupplierSaja(allowEmpty: allowEmpty);
    });
  }

  void jadwalkanSyncPembelian({bool allowEmpty = false}) {
    if (_sedangTarikData) return;
    _timerPembelian?.cancel();
    _timerPembelian = Timer(const Duration(milliseconds: 1200), () {
      sinkronkanPembelianSaja(allowEmpty: allowEmpty);
    });
  }

  void jadwalkanSyncRefund({bool allowEmpty = false}) {
    if (_sedangTarikData) return;
    _timerRefund?.cancel();
    _timerRefund = Timer(const Duration(milliseconds: 1200), () {
      sinkronkanRefundSaja(allowEmpty: allowEmpty);
    });
  }

  void jadwalkanSyncBahanBaku({bool allowEmpty = false}) {
    if (_sedangTarikData) return;
    _timerBahanBaku?.cancel();
    _timerBahanBaku = Timer(const Duration(milliseconds: 1200), () {
      sinkronkanBahanBakuSaja(allowEmpty: allowEmpty);
    });
  }

  void jadwalkanSyncResepBom({bool allowEmpty = false}) {
    if (_sedangTarikData) return;
    _timerResepBom?.cancel();
    _timerResepBom = Timer(const Duration(milliseconds: 1200), () {
      sinkronkanResepBomSaja(allowEmpty: allowEmpty);
    });
  }

  // Helper internal agar tabel bahan_baku & resep_produk selalu sesuai dengan ResepController
  Future<void> _pastikanTabelBomAda(Database sqfliteDb) async {
    await sqfliteDb.execute('''
      CREATE TABLE IF NOT EXISTS bahan_baku (
        id TEXT PRIMARY KEY,
        nama TEXT NOT NULL,
        satuan_terkecil TEXT NOT NULL,
        stok_tersedia REAL NOT NULL DEFAULT 0,
        min_stok REAL NOT NULL DEFAULT 0,
        harga_per_satuan REAL NOT NULL DEFAULT 0
      )
    ''');
    await sqfliteDb.execute('''
      CREATE TABLE IF NOT EXISTS resep_produk (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        kode_produk TEXT NOT NULL,
        bahan_baku_id TEXT NOT NULL,
        takaran_per_porsi REAL NOT NULL
      )
    ''');
  }

  // Helper konversi daftar DetailLaporanModel ke JSON string untuk disimpan di Google Sheets
  String _encodeDetailItems(List<DetailLaporanModel> items) {
    final listMap = items.map((e) => e.toMap()).toList();
    return jsonEncode(listMap);
  }

  // Helper parsing JSON string dari Google Sheets kembali menjadi List<DetailLaporanModel>
  List<DetailLaporanModel> _decodeDetailItems(String jsonRaw) {
    final trimmed = jsonRaw.trim();
    if (!trimmed.startsWith('[')) return [];
    try {
      final dynamic decoded = jsonDecode(trimmed);
      if (decoded is! List) return [];
      final List<DetailLaporanModel> hasil = [];
      for (final item in decoded) {
        if (item is Map) {
          hasil.add(
            DetailLaporanModel.fromMap(Map<String, dynamic>.from(item)),
          );
        }
      }
      return hasil;
    } catch (_) {
      return [];
    }
  }

  // =========================================================================
  // 0. UPLOAD GAMBAR (PRODUK / LOGO USAHA) KE GOOGLE DRIVE VIA APPS SCRIPT
  // =========================================================================
  Future<String?> uploadGambarKeDrive(
    File fileGambar, {
    String prefix = 'produk',
  }) async {
    if (!await _pastikanUrlSiap()) return null;
    if (!await fileGambar.exists()) return null;

    try {
      final bytes = await fileGambar.readAsBytes();
      final base64Str = base64Encode(bytes);

      final ext = fileGambar.path.split('.').last.toLowerCase();
      final mimeType = (ext == 'png') ? 'image/png' : 'image/jpeg';
      final fileName = '${prefix}_${DateTime.now().millisecondsSinceEpoch}.$ext';

      var res = await http
          .post(
            Uri.parse(webhookUrl.trim()),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'action': 'upload_gambar',
              'fileName': fileName,
              'mimeType': mimeType,
              'base64': base64Str,
            }),
          )
          .timeout(const Duration(seconds: 30));

      if (res.statusCode == 302 || res.statusCode == 301) {
        final redirectUrl = res.headers['location'];
        if (redirectUrl != null && redirectUrl.isNotEmpty) {
          res = await http
              .get(Uri.parse(redirectUrl))
              .timeout(const Duration(seconds: 20));
        }
      }

      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body);
        if (decoded['status'] == 'ok' && decoded['url'] != null) {
          return decoded['url'].toString();
        }
      }
    } catch (e) {
      debugPrint('[DRIVE UPLOAD ERROR] $e');
    }
    return null;
  }

  // =========================================================================
  // 1. TARIK DATA DARI GOOGLE SHEETS KE PERANGKAT LOKAL (doGet)
  // =========================================================================
  Future<String?> tarikDataDariSheets({bool paksa = false}) async {
    if (_sedangTarikData) return null;
    if (!await _pastikanUrlSiap()) {
      return 'URL Google Apps Script belum diisi.';
    }

    if (!paksa &&
        _terakhirTarikSukses != null &&
        DateTime.now().difference(_terakhirTarikSukses!).inSeconds < 3) {
      return null;
    }

    _sedangTarikData = true;
    try {
      final response = await http
          .get(Uri.parse(webhookUrl.trim()))
          .timeout(const Duration(seconds: 15));

      if (response.statusCode != 200) {
        return 'Gagal menarik data dari Google Sheets (HTTP ${response.statusCode}).';
      }

      final decoded = jsonDecode(response.body);
      if (decoded['status'] != 'ok') {
        return decoded['message']?.toString() ?? 'Respons server tidak valid.';
      }

      final db = DatabaseService.instance;

      // ---------------------------------------------------------------------
      // A. Sinkronkan Data Stok dari Cloud ke Lokal
      // ---------------------------------------------------------------------
      if (decoded.containsKey('stok') && decoded['stok'] is List) {
        final List<dynamic> cloudStok = decoded['stok'];
        final lokalStok = await db.getAllStok();
        final mapLokalByKode = {for (var s in lokalStok) s.kode: s};
        final Set<String> kodeDiCloud = {};

        for (final row in cloudStok) {
          if (row is! List || row.length < 9) continue;
          final kode = row[0].toString().trim();
          if (kode.isEmpty) continue;
          kodeDiCloud.add(kode);

          final nama = row[1].toString();
          final kategori = row[2].toString();
          final satuan = row[3].toString();
          final modal = int.tryParse(row[4].toString()) ?? 0;
          final jual = int.tryParse(row[5].toString()) ?? 0;
          final stok = int.tryParse(row[7].toString()) ?? 0;
          final minStok = int.tryParse(row[8].toString()) ?? 5;
          final urlGambarCloud =
              row.length >= 11 ? row[10].toString().trim() : '';

          final existing = mapLokalByKode[kode];
          if (existing != null && existing.id != null) {
            final gambarBerubah =
                urlGambarCloud.isNotEmpty && existing.gambar != urlGambarCloud;

            if (existing.stok != stok ||
                existing.nama != nama ||
                existing.jual != jual ||
                existing.modal != modal ||
                gambarBerubah) {
              await db.updateProdukLengkap(
                StokModel(
                  id: existing.id,
                  kode: kode,
                  nama: nama,
                  kategori: kategori,
                  satuan: satuan,
                  rak: existing.rak,
                  modal: modal,
                  jual: jual,
                  stok: stok,
                  minStok: minStok,
                  gambar: urlGambarCloud.isNotEmpty
                      ? urlGambarCloud
                      : existing.gambar,
                ),
              );
            }
          } else {
            await db.insertStok(
              StokModel(
                kode: kode,
                nama: nama,
                kategori: kategori,
                satuan: satuan,
                rak: '-',
                modal: modal,
                jual: jual,
                stok: stok,
                minStok: minStok,
                gambar: urlGambarCloud.isNotEmpty ? urlGambarCloud : null,
              ),
            );
          }
        }

        for (final lokal in lokalStok) {
          if (lokal.id != null && !kodeDiCloud.contains(lokal.kode)) {
            await db.deleteStok(lokal.id!);
          }
        }
      }

      // ---------------------------------------------------------------------
      // B. Sinkronkan Data Jasa dari Cloud ke Lokal
      // ---------------------------------------------------------------------
      if (decoded.containsKey('jasa') && decoded['jasa'] is List) {
        final List<dynamic> cloudJasa = decoded['jasa'];
        final lokalJasa = await db.getAllJasa();
        final mapJasaByKode = {for (var j in lokalJasa) j.kode: j};
        final Set<String> kodeJasaCloud = {};

        for (final row in cloudJasa) {
          if (row is! List || row.length < 5) continue;
          final kode = row[0].toString().trim();
          if (kode.isEmpty) continue;
          kodeJasaCloud.add(kode);

          final nama = row[1].toString();
          final harga = int.tryParse(row[3].toString()) ?? 0;
          final tipeHarga = row[4].toString().toLowerCase();
          final fleksibel = tipeHarga.contains('fleksibel');

          final existing = mapJasaByKode[kode];
          if (existing != null && existing.id != null) {
            if (existing.nama != nama ||
                existing.harga != harga ||
                existing.hargaFleksibel != fleksibel) {
              await db.updateJasa(
                JasaModel(
                  id: existing.id,
                  kode: kode,
                  nama: nama,
                  satuan: existing.satuan,
                  ketentuanKasir: existing.ketentuanKasir,
                  harga: harga,
                  hargaFleksibel: fleksibel,
                ),
              );
            }
          } else {
            await db.insertJasa(
              JasaModel(
                kode: kode,
                nama: nama,
                satuan: 'per pengerjaan',
                ketentuanKasir: fleksibel
                    ? 'Bisa disesuaikan di kasir'
                    : 'Harga mati di kasir',
                harga: harga,
                hargaFleksibel: fleksibel,
              ),
            );
          }
        }

        for (final lokal in lokalJasa) {
          if (lokal.id != null && !kodeJasaCloud.contains(lokal.kode)) {
            await db.deleteJasa(lokal.id!);
          }
        }
      }

      // ---------------------------------------------------------------------
      // C. Sinkronkan Data Transaksi dari Cloud ke Lokal
      // ---------------------------------------------------------------------
      if (decoded.containsKey('transaksi') && decoded['transaksi'] is List) {
        final List<dynamic> cloudTransaksi = decoded['transaksi'];
        final lokalLaporan = await db.getAllLaporan();
        final setNotaLokal = lokalLaporan.map((l) => l.noNota.trim()).toSet();
        final Set<String> setNotaCloud = {};

        for (final row in cloudTransaksi) {
          if (row is! List || row.length < 7) continue;
          final noNota = row[0].toString().trim();
          if (noNota.isEmpty) continue;
          setNotaCloud.add(noNota);

          if (setNotaLokal.contains(noNota)) continue;

          final tanggal =
              DateTime.tryParse(row[1].toString()) ?? DateTime.now();
          final namaKasir = row[2].toString();

          final isFormatTerurut =
              row.length >= 13 && int.tryParse(row[5].toString()) == null;

          final String pelangganCloud;
          final String metodeBayar;
          final String rincianStr;
          final String catatanCloud;
          final int komponenJasaCloud;
          final int komponenBarangCloud;
          final int diskonCloud;
          final int totalOmzet;
          final int totalModal;
          final String jsonItemsRaw;

          if (isFormatTerurut) {
            pelangganCloud = row[3].toString().trim();
            metodeBayar = row[4].toString();
            rincianStr = row[5].toString();
            catatanCloud = row[6].toString().trim();
            komponenJasaCloud = int.tryParse(row[7].toString()) ?? 0;
            komponenBarangCloud = int.tryParse(row[8].toString()) ?? 0;
            diskonCloud = int.tryParse(row[9].toString()) ?? 0;
            totalOmzet = int.tryParse(row[10].toString()) ?? 0;
            final modalRaw = int.tryParse(row[11].toString()) ?? 0;
            final labaRaw = int.tryParse(row[12].toString()) ?? 0;
            final subtotalAsli =
                totalOmzet + (diskonCloud > 0 ? diskonCloud : 0);
            totalModal = modalRaw > 0
                ? modalRaw
                : (totalOmzet - labaRaw).clamp(0, subtotalAsli);
            jsonItemsRaw = row.length >= 14 ? row[13].toString().trim() : '';
          } else {
            pelangganCloud = 'Pelanggan Umum';
            metodeBayar = row[3].toString();
            rincianStr = row[4].toString();
            totalOmzet = int.tryParse(row[5].toString()) ?? 0;
            final labaBersih = int.tryParse(row[6].toString()) ?? 0;
            komponenJasaCloud = 0;
            komponenBarangCloud = 0;
            diskonCloud =
                row.length >= 8 ? (int.tryParse(row[7].toString()) ?? 0) : 0;
            catatanCloud = row.length >= 9 ? row[8].toString().trim() : '';
            final subtotalAsli =
                totalOmzet + (diskonCloud > 0 ? diskonCloud : 0);
            totalModal = (totalOmzet - labaBersih).clamp(0, subtotalAsli);
            jsonItemsRaw = '';
          }

          final subtotalAsli = totalOmzet + (diskonCloud > 0 ? diskonCloud : 0);
          List<DetailLaporanModel> detailItems = _decodeDetailItems(jsonItemsRaw);

          // Jika kolom JSON kosong (data transaksi lama), gunakan fallback paket
          if (detailItems.isEmpty) {
            if (isFormatTerurut &&
                (komponenJasaCloud > 0 || komponenBarangCloud > 0)) {
              if (komponenJasaCloud > 0) {
                detailItems.add(
                  DetailLaporanModel(
                    tipeItem: 'jasa',
                    kodeItem: 'CLOUD-JASA',
                    namaItem: komponenBarangCloud == 0 && rincianStr.isNotEmpty
                        ? rincianStr
                        : 'Layanan Jasa ($rincianStr)',
                    qty: 1,
                    satuan: 'paket',
                    hargaModal: 0,
                    hargaJual: komponenJasaCloud,
                    hargaFleksibel: false,
                  ),
                );
              }
              if (komponenBarangCloud > 0) {
                detailItems.add(
                  DetailLaporanModel(
                    tipeItem: 'produk',
                    kodeItem: 'CLOUD-BRG',
                    namaItem: komponenJasaCloud == 0 && rincianStr.isNotEmpty
                        ? rincianStr
                        : 'Produk Barang ($rincianStr)',
                    qty: 1,
                    satuan: 'paket',
                    hargaModal: totalModal,
                    hargaJual: komponenBarangCloud,
                    hargaFleksibel: false,
                  ),
                );
              }
            } else {
              detailItems.add(
                DetailLaporanModel(
                  tipeItem: 'produk',
                  kodeItem: 'CLOUD',
                  namaItem: rincianStr.isEmpty ? 'Transaksi Kasir' : rincianStr,
                  qty: 1,
                  satuan: 'paket',
                  hargaModal: totalModal,
                  hargaJual: subtotalAsli,
                  hargaFleksibel: false,
                ),
              );
            }
          }

          final notaBaru = LaporanModel(
            noNota: noNota,
            tanggal: tanggal,
            namaKasir: namaKasir,
            namaPelanggan:
                pelangganCloud.isEmpty ? 'Pelanggan Umum' : pelangganCloud,
            metodeBayar: metodeBayar,
            catatan: catatanCloud == '-' ? '' : catatanCloud,
            totalBayar: totalOmzet,
            totalModal: totalModal,
            uangDiterima: totalOmzet,
            kembalian: 0,
            items: detailItems,
          );

          await db.insertLaporanDariCloud(notaBaru);
        }

        for (final lokal in lokalLaporan) {
          if (lokal.id != null && !setNotaCloud.contains(lokal.noNota.trim())) {
            await db.deleteLaporan(lokal.id!);
          }
        }
      }

      // ---------------------------------------------------------------------
      // D. Sinkronkan Profil Usaha & URL Logo dari Cloud ke Lokal
      // ---------------------------------------------------------------------
      final List<dynamic> cloudProfil = decoded['profil'] ?? [];
      if (cloudProfil.isNotEmpty) {
        final row = cloudProfil.first;
        if (row is List && row.isNotEmpty) {
          final namaUsahaCloud = row[0].toString().trim();
          final jenisUsahaCloud =
              row.length >= 2 ? row[1].toString().trim() : '';
          final alamatCloud = row.length >= 3 ? row[2].toString().trim() : '';
          final teleponCloud = row.length >= 4 ? row[3].toString().trim() : '';
          final logoUrlCloud = row.length >= 5 ? row[4].toString().trim() : '';

          if (namaUsahaCloud.isNotEmpty) {
            final profilLokal = await db.getPengaturanToko();
            final String? logoFinal = logoUrlCloud == 'NONE'
                ? null
                : (logoUrlCloud.isNotEmpty
                    ? logoUrlCloud
                    : profilLokal.logoPath);

            final adaPerubahan = profilLokal.namaUsaha != namaUsahaCloud ||
                (jenisUsahaCloud.isNotEmpty &&
                    profilLokal.jenisUsaha != jenisUsahaCloud) ||
                profilLokal.alamat != alamatCloud ||
                profilLokal.telepon != teleponCloud ||
                profilLokal.logoPath != logoFinal;

            if (adaPerubahan) {
              await db.updatePengaturanToko(
                TokoModel(
                  id: profilLokal.id,
                  namaUsaha: namaUsahaCloud,
                  jenisUsaha: jenisUsahaCloud.isNotEmpty
                      ? jenisUsahaCloud
                      : profilLokal.jenisUsaha,
                  alamat: alamatCloud,
                  telepon: teleponCloud,
                  logoPath: logoFinal,
                  fiturJasaAktif: profilLokal.fiturJasaAktif,
                ),
              );
            }
          }
        }
      }

      // ---------------------------------------------------------------------
      // E. Sinkronkan Data Role & Hak Akses dari Cloud ke Lokal
      // ---------------------------------------------------------------------
      final List<dynamic> cloudRole = decoded['role'] ?? [];
      if (cloudRole.isNotEmpty) {
        final Set<String> roleCloudLower = {};

        for (final row in cloudRole) {
          if (row is! List || row.length < 3) continue;
          final namaRole = row[0].toString().trim();
          final deskripsi = row[1].toString().trim();
          final hakAksesStr = row[2].toString().trim();
          final roleSistemStr =
              row.length >= 4 ? row[3].toString().trim().toLowerCase() : '';

          if (namaRole.isEmpty) continue;
          roleCloudLower.add(namaRole.toLowerCase());

          final isSystem = roleSistemStr == 'ya' ||
              roleSistemStr == '1' ||
              roleSistemStr == 'true' ||
              namaRole.toLowerCase() == 'admin' ||
              namaRole.toLowerCase() == 'kasir';

          final listAkses = hakAksesStr.isEmpty
              ? <String>[]
              : hakAksesStr
                  .split(',')
                  .map((e) => e.trim())
                  .where((e) => e.isNotEmpty)
                  .toList();

          await db.upsertRoleDariCloud(
            RoleModel(
              namaRole: namaRole,
              deskripsi: deskripsi,
              hakAkses: listAkses,
              isSystemRole: isSystem,
            ),
          );
        }

        if (roleCloudLower.isNotEmpty) {
          final lokalRoles = await db.getAllRoles();
          for (final r in lokalRoles) {
            if (!r.isSystemRole &&
                r.id != null &&
                !roleCloudLower.contains(r.namaRole.trim().toLowerCase())) {
              await db.deleteRole(r.id!);
            }
          }
        }
      }

      // ---------------------------------------------------------------------
      // F. Sinkronkan Data Akun Pengguna (Ter-hash SHA-256) dari Cloud ke Lokal
      // ---------------------------------------------------------------------
      final List<dynamic> cloudAkun = decoded['akun'] ?? [];
      if (cloudAkun.isNotEmpty) {
        final Set<String> usernameCloud = {};
        bool adaAdminDiCloud = false;

        for (final row in cloudAkun) {
          if (row is! List || row.length < 4) continue;
          final nama = row[0].toString().trim();
          final username = row[1].toString().trim().toLowerCase();
          final passwordHash = row[2].toString().trim();
          final roleRaw = row[3].toString().trim();
          final role = roleRaw.isEmpty ? 'kasir' : roleRaw;

          if (username.isEmpty || passwordHash.isEmpty) continue;
          usernameCloud.add(username);
          if (role.toLowerCase() == 'admin' || role.toLowerCase() == 'owner') {
            adaAdminDiCloud = true;
          }

          await db.upsertUserDariCloud(
            nama: nama.isEmpty ? username : nama,
            username: username,
            passwordHash: passwordHash,
            role: role,
          );
        }

        if (adaAdminDiCloud && usernameCloud.isNotEmpty) {
          final lokalUsers = await db.getAllUsers();
          for (final u in lokalUsers) {
            if (!usernameCloud.contains(u.username.trim().toLowerCase())) {
              await db.deleteUserByUsername(u.username);
            }
          }
        }
      }

      // ---------------------------------------------------------------------
      // G. Sinkronkan Data Diskon & Voucher dari Cloud ke Lokal
      // ---------------------------------------------------------------------
      if (decoded.containsKey('diskon') && decoded['diskon'] is List) {
        final List<dynamic> cloudDiskon = decoded['diskon'];
        final sqfliteDb = await db.database;
        final diskonCtrl = DiskonController();
        await diskonCtrl.pastikanTabelAda(sqfliteDb);

        final Set<String> idDiskonCloud = {};
        for (final row in cloudDiskon) {
          if (row is! List || row.length < 10) continue;
          final id = row[0].toString().trim();
          if (id.isEmpty) continue;
          idDiskonCloud.add(id);

          final aktifStr = row[9].toString().trim().toLowerCase();
          final itemDiskon = DiskonModel(
            id: id,
            kodeVoucher: row[1].toString().trim(),
            namaPromo: row[2].toString().trim(),
            tipePotongan: row[3].toString().trim(),
            nilaiPotongan: int.tryParse(row[4].toString()) ?? 0,
            minBelanja: int.tryParse(row[5].toString()) ?? 0,
            maksPotongan: int.tryParse(row[6].toString()) ?? 0,
            tanggalMulai:
                DateTime.tryParse(row[7].toString()) ?? DateTime.now(),
            tanggalSelesai:
                DateTime.tryParse(row[8].toString()) ?? DateTime.now(),
            aktif: aktifStr == '1' || aktifStr == 'true' || aktifStr == 'ya',
          );

          await diskonCtrl.simpanDiskon(
            sqfliteDb,
            itemDiskon,
            syncKeCloud: false,
          );
        }

        final lokalDiskon = await diskonCtrl.ambilSemuaDiskon(sqfliteDb);
        for (final d in lokalDiskon) {
          if (!idDiskonCloud.contains(d.id)) {
            await sqfliteDb.delete(
              'diskon_voucher',
              where: 'id = ?',
              whereArgs: [d.id],
            );
          }
        }
      }

      // ---------------------------------------------------------------------
      // H. Sinkronkan Data Pengeluaran & Stok Terbuang dari Cloud ke Lokal
      // ---------------------------------------------------------------------
      if (decoded.containsKey('pengeluaran') &&
          decoded['pengeluaran'] is List) {
        final List<dynamic> cloudPengeluaran = decoded['pengeluaran'];
        final sqfliteDb = await db.database;
        final pengeluaranCtrl = PengeluaranController();
        await pengeluaranCtrl.pastikanTabelAda(sqfliteDb);

        final Set<String> idCloud = {};
        for (final row in cloudPengeluaran) {
          if (row is! List || row.length < 10) continue;
          final id = row[0].toString().trim();
          if (id.isEmpty) continue;
          idCloud.add(id);

          final kodePrd = row[5].toString().trim();
          final namaPrd = row[6].toString().trim();

          final item = PengeluaranModel(
            id: id,
            tanggal: DateTime.tryParse(row[1].toString()) ?? DateTime.now(),
            jenis: row[2].toString().trim(),
            kategori: row[3].toString().trim(),
            keterangan: row[4].toString().trim(),
            kodeProduk: kodePrd == '-' || kodePrd.isEmpty ? null : kodePrd,
            namaProduk: namaPrd == '-' || namaPrd.isEmpty ? null : namaPrd,
            qtyProduk: int.tryParse(row[7].toString()) ?? 0,
            nominal: int.tryParse(row[8].toString()) ?? 0,
            dicatatOleh: row[9].toString().trim(),
          );

          await sqfliteDb.insert(
            'pengeluaran_operasional',
            item.toMap(),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }

        final lokalPengeluaran = await pengeluaranCtrl.ambilSemuaPengeluaran();
        for (final p in lokalPengeluaran) {
          if (!idCloud.contains(p.id)) {
            await sqfliteDb.delete(
              'pengeluaran_operasional',
              where: 'id = ?',
              whereArgs: [p.id],
            );
          }
        }
      }

      // ---------------------------------------------------------------------
      // I. Sinkronkan Data Supplier dari Cloud ke Lokal
      // ---------------------------------------------------------------------
      if (decoded.containsKey('supplier') && decoded['supplier'] is List) {
        final List<dynamic> cloudSupplier = decoded['supplier'];
        final sqfliteDb = await db.database;
        final pembelianCtrl = PembelianController();
        await pembelianCtrl.pastikanTabelAda(sqfliteDb);

        final Set<String> idSupplierCloud = {};
        for (final row in cloudSupplier) {
          if (row is! List || row.length < 2) continue;
          final id = row[0].toString().trim();
          final nama = row[1].toString().trim();
          if (id.isEmpty || nama.isEmpty) continue;
          idSupplierCloud.add(id);

          final telp = row.length >= 3 ? row[2].toString().trim() : '';
          final alamat = row.length >= 4 ? row[3].toString().trim() : '';
          final kat = row.length >= 5 ? row[4].toString().trim() : 'Umum';

          await pembelianCtrl.simpanSupplier(
            SupplierModel(
              id: id,
              nama: nama,
              telepon: telp == '-' ? '' : telp,
              alamat: alamat == '-' ? '' : alamat,
              kategoriPemasok: kat.isEmpty ? 'Umum' : kat,
            ),
            syncKeCloud: false,
          );
        }

        final lokalSupplier = await pembelianCtrl.ambilSemuaSupplier();
        for (final s in lokalSupplier) {
          if (!idSupplierCloud.contains(s.id)) {
            await sqfliteDb.delete(
              'supplier',
              where: 'id = ?',
              whereArgs: [s.id],
            );
          }
        }
      }

      // ---------------------------------------------------------------------
      // J. Sinkronkan Data Pembelian Stok & Bahan Baku dari Cloud ke Lokal
      // ---------------------------------------------------------------------
      if (decoded.containsKey('pembelian') && decoded['pembelian'] is List) {
        final List<dynamic> cloudPembelian = decoded['pembelian'];
        final sqfliteDb = await db.database;
        final pembelianCtrl = PembelianController();
        await pembelianCtrl.pastikanTabelAda(sqfliteDb);

        final lokalPembelian = await pembelianCtrl.ambilSemuaPembelian();
        final setIdLokal = lokalPembelian.map((p) => p.id.trim()).toSet();
        final Set<String> setIdCloud = {};

        for (final row in cloudPembelian) {
          if (row is! List || row.length < 6) continue;
          final id = row[0].toString().trim();
          if (id.isEmpty) continue;
          setIdCloud.add(id);

          if (setIdLokal.contains(id)) continue;

          final tgl = DateTime.tryParse(row[1].toString()) ?? DateTime.now();
          final supplierNama = row[2].toString().trim();
          final metode = row[3].toString().trim();
          final rincianStr = row[4].toString().trim();
          final total = int.tryParse(row[5].toString()) ?? 0;
          final catatan = row.length >= 7 ? row[6].toString().trim() : '';
          final pencatat = row.length >= 8 ? row[7].toString().trim() : 'Admin';
          final jsonItemsRaw = row.length >= 9 ? row[8].toString().trim() : '';

          await sqfliteDb.insert(
            'pembelian_stok',
            PembelianModel(
              id: id,
              tanggal: tgl,
              namaSupplier: supplierNama.isEmpty
                  ? 'Belanja Umum / Pasar'
                  : supplierNama,
              metodeBayar: metode.isEmpty ? 'Tunai' : metode,
              catatan: catatan == '-' ? '' : catatan,
              totalBelanja: total,
              dicatatOleh: pencatat.isEmpty ? 'Admin' : pencatat,
            ).toMap(),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );

          bool berhasilParseJson = false;
          if (jsonItemsRaw.startsWith('[')) {
            try {
              final dynamic decodedItems = jsonDecode(jsonItemsRaw);
              if (decodedItems is List && decodedItems.isNotEmpty) {
                for (final item in decodedItems) {
                  if (item is Map) {
                    final mapItem = Map<String, dynamic>.from(item);
                    mapItem['pembelian_id'] = id;
                    await sqfliteDb.insert(
                      'detail_pembelian_stok',
                      DetailPembelianModel.fromMap(mapItem).toMap(),
                    );
                  }
                }
                berhasilParseJson = true;
              }
            } catch (_) {}
          }

          // Fallback jika nota lama belum memiliki kolom JSON
          if (!berhasilParseJson) {
            await sqfliteDb.insert(
              'detail_pembelian_stok',
              DetailPembelianModel(
                pembelianId: id,
                tipeItem: 'bahan_baku',
                kodeItem: 'CLOUD-PO',
                namaItem:
                    rincianStr.isEmpty ? 'Belanja Stok & Bahan' : rincianStr,
                satuan: 'paket',
                qty: 1,
                hargaBeliSatuan: total,
              ).toMap(),
            );
          }
        }

        for (final lokal in lokalPembelian) {
          if (!setIdCloud.contains(lokal.id.trim())) {
            await sqfliteDb.delete(
              'detail_pembelian_stok',
              where: 'pembelian_id = ?',
              whereArgs: [lokal.id],
            );
            await sqfliteDb.delete(
              'pembelian_stok',
              where: 'id = ?',
              whereArgs: [lokal.id],
            );
          }
        }
      }

      // ---------------------------------------------------------------------
      // K. Sinkronkan Data Refund dari Cloud ke Lokal
      // ---------------------------------------------------------------------
      if (decoded.containsKey('refund') && decoded['refund'] is List) {
        final List<dynamic> cloudRefund = decoded['refund'];
        final sqfliteDb = await db.database;
        final refundCtrl = RefundController();
        await refundCtrl.pastikanTabelAda(sqfliteDb);

        final Set<String> idRefundCloud = {};
        for (final row in cloudRefund) {
          if (row is! List || row.length < 11) continue;
          final id = row[0].toString().trim();
          if (id.isEmpty) continue;
          idRefundCloud.add(id);

          final kembaliStr = row[8].toString().trim().toLowerCase();
          final itemRefund = RefundModel(
            id: id,
            idLaporan: row[1].toString().trim(),
            tanggal: DateTime.tryParse(row[2].toString()) ?? DateTime.now(),
            kodeProduk: row[3].toString().trim(),
            namaProduk: row[4].toString().trim(),
            qtyRefund: int.tryParse(row[5].toString()) ?? 0,
            nominalRefund: int.tryParse(row[6].toString()) ?? 0,
            hppRefund: int.tryParse(row[7].toString()) ?? 0,
            kembalikanStok:
                kembaliStr == '1' || kembaliStr == 'true' || kembaliStr == 'ya',
            alasan: row[9].toString().trim(),
            diprosesOleh: row[10].toString().trim(),
          );

          await sqfliteDb.insert(
            'refund_transaksi',
            itemRefund.toMap(),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }

        final lokalRefund = await refundCtrl.ambilSemuaRefund();
        for (final r in lokalRefund) {
          if (!idRefundCloud.contains(r.id)) {
            await sqfliteDb.delete(
              'refund_transaksi',
              where: 'id = ?',
              whereArgs: [r.id],
            );
          }
        }
      }

      // ---------------------------------------------------------------------
      // L. Sinkronkan Master Bahan Baku (beserta sisa gram) dari Cloud ke Lokal
      // ---------------------------------------------------------------------
      if (decoded.containsKey('bahan_baku') && decoded['bahan_baku'] is List) {
        final List<dynamic> cloudBahan = decoded['bahan_baku'];
        final sqfliteDb = await db.database;
        await _pastikanTabelBomAda(sqfliteDb);

        final Set<String> idBahanCloud = {};
        for (final row in cloudBahan) {
          if (row is! List || row.length < 4) continue;
          final id = row[0].toString().trim();
          final nama = row[1].toString().trim();
          if (id.isEmpty || nama.isEmpty) continue;
          idBahanCloud.add(id);

          final satuanTerkecil = row[2].toString().trim();
          final stokTersedia = double.tryParse(row[3].toString()) ?? 0.0;
          final minStok =
              row.length >= 5 ? (double.tryParse(row[4].toString()) ?? 0.0) : 0.0;
          final hargaPerSatuan =
              row.length >= 6 ? (double.tryParse(row[5].toString()) ?? 0.0) : 0.0;

          await sqfliteDb.insert(
            'bahan_baku',
            {
              'id': id,
              'nama': nama,
              'satuan_terkecil':
                  satuanTerkecil.isEmpty ? 'gram' : satuanTerkecil,
              'stok_tersedia': stokTersedia,
              'min_stok': minStok,
              'harga_per_satuan': hargaPerSatuan,
            },
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }

        if (idBahanCloud.isNotEmpty) {
          final lokalBahan = await sqfliteDb.query('bahan_baku', columns: ['id']);
          for (final b in lokalBahan) {
            final lokalId = b['id']?.toString() ?? '';
            if (lokalId.isNotEmpty && !idBahanCloud.contains(lokalId)) {
              await sqfliteDb.delete(
                'bahan_baku',
                where: 'id = ?',
                whereArgs: [lokalId],
              );
            }
          }
        }
      }

      // ---------------------------------------------------------------------
      // M. Sinkronkan Data Resep BOM (resep_produk) dari Cloud ke Lokal
      // ---------------------------------------------------------------------
      if (decoded.containsKey('resep_bom') && decoded['resep_bom'] is List) {
        final List<dynamic> cloudResep = decoded['resep_bom'];
        final sqfliteDb = await db.database;
        await _pastikanTabelBomAda(sqfliteDb);

        if (cloudResep.isNotEmpty) {
          await sqfliteDb.delete('resep_produk');
          for (final row in cloudResep) {
            if (row is! List || row.length < 4) continue;
            final kodeProduk = row[0].toString().trim();
            final jsonRaw = row[3].toString().trim();

            if (kodeProduk.isEmpty || jsonRaw.isEmpty) continue;

            // Format gabungan: Kode Produk, Nama Produk, Rincian Bahan, Data JSON
            if (jsonRaw.startsWith('[')) {
              try {
                final List<dynamic> listBahan = jsonDecode(jsonRaw);
                for (final b in listBahan) {
                  if (b is! Map) continue;
                  final idBahan = (b['id_bahan'] ?? '').toString().trim();
                  final takaran =
                      double.tryParse((b['takaran'] ?? 0).toString()) ?? 0.0;
                  if (idBahan.isEmpty) continue;

                  await sqfliteDb.insert(
                    'resep_produk',
                    {
                      'kode_produk': kodeProduk,
                      'bahan_baku_id': idBahan,
                      'takaran_per_porsi': takaran,
                    },
                    conflictAlgorithm: ConflictAlgorithm.replace,
                  );
                }
              } catch (_) {}
            }
          }
        }
      }

      _terakhirTarikSukses = DateTime.now();
      return null;
    } catch (_) {
      return 'Gagal terhubung ke Google Sheets saat menarik data.';
    } finally {
      _sedangTarikData = false;
    }
  }

  // =========================================================================
  // 2. KIRIM DATA DARI LOKAL KE GOOGLE SHEETS (doPost)
  // =========================================================================
  Future<String?> sinkronkanRoleSaja() async {
    if (_sedangTarikData) return null;
    if (!await _pastikanUrlSiap()) {
      return 'URL Google Apps Script belum diisi.';
    }

    try {
      final daftarRole = await DatabaseService.instance.getAllRoles();
      if (daftarRole.isEmpty) return null;

      final roleRows = daftarRole.map((r) {
        return [
          r.namaRole,
          r.deskripsi,
          r.hakAksesString,
          r.isSystemRole ? 'Ya' : 'Tidak',
          DateTime.now().toIso8601String(),
        ];
      }).toList();

      final res = await http
          .post(
            Uri.parse(webhookUrl.trim()),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'tipe': 'Role',
              'mode': 'replace',
              'allow_empty': false,
              'headers': [
                'Nama Role',
                'Deskripsi',
                'Hak Akses',
                'Role Sistem',
                'Terakhir Update'
              ],
              'rows': roleRows,
            }),
          )
          .timeout(const Duration(seconds: 12));

      if (res.statusCode != 200 && res.statusCode != 302) {
        return 'Gagal menyinkronkan data Role (HTTP ${res.statusCode}).';
      }
      return null;
    } catch (_) {
      return 'Koneksi internet terputus saat menyinkronkan data Role.';
    }
  }

  Future<String?> sinkronkanAkunSaja() async {
    if (_sedangTarikData) return null;
    if (!await _pastikanUrlSiap()) {
      return 'URL Google Apps Script belum diisi.';
    }

    try {
      final daftarAkun = await DatabaseService.instance.getAllUsers();
      if (daftarAkun.isEmpty) return null;

      final akunRows = daftarAkun.map((u) {
        return [
          u.nama,
          u.username.trim().toLowerCase(),
          DatabaseService.hashPassword(u.password),
          u.roleRaw,
          DateTime.now().toIso8601String(),
        ];
      }).toList();

      final res = await http
          .post(
            Uri.parse(webhookUrl.trim()),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'tipe': 'Akun',
              'mode': 'replace',
              'allow_empty': false,
              'headers': [
                'Nama Lengkap',
                'Username',
                'Password (SHA-256)',
                'Role',
                'Terakhir Update'
              ],
              'rows': akunRows,
            }),
          )
          .timeout(const Duration(seconds: 12));

      if (res.statusCode != 200 && res.statusCode != 302) {
        return 'Gagal menyinkronkan data Akun (HTTP ${res.statusCode}).';
      }
      return null;
    } catch (_) {
      return 'Koneksi internet terputus saat menyinkronkan data Akun.';
    }
  }

  Future<String?> sinkronkanProfilUsaha() async {
    if (_sedangTarikData) return null;
    if (!await _pastikanUrlSiap()) {
      return 'URL Google Apps Script belum diisi.';
    }

    try {
      final profil = await DatabaseService.instance.getPengaturanToko();
      String? logoFinal = profil.logoPath;

      if (logoFinal != null &&
          logoFinal.isNotEmpty &&
          !logoFinal.startsWith('http://') &&
          !logoFinal.startsWith('https://')) {
        final fileLogo = File(logoFinal);
        if (await fileLogo.exists()) {
          final urlDrive =
              await uploadGambarKeDrive(fileLogo, prefix: 'logo_usaha');
          if (urlDrive != null && urlDrive.isNotEmpty) {
            logoFinal = urlDrive;
            await DatabaseService.instance.updatePengaturanToko(
              TokoModel(
                id: profil.id,
                namaUsaha: profil.namaUsaha,
                jenisUsaha: profil.jenisUsaha,
                alamat: profil.alamat,
                telepon: profil.telepon,
                logoPath: urlDrive,
                fiturJasaAktif: profil.fiturJasaAktif,
              ),
            );
          }
        }
      }

      final logoKolom = (logoFinal != null &&
              (logoFinal.startsWith('http://') ||
                  logoFinal.startsWith('https://')))
          ? logoFinal
          : 'NONE';

      final res = await http
          .post(
            Uri.parse(webhookUrl.trim()),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'tipe': 'Profil',
              'mode': 'replace',
              'allow_empty': false,
              'headers': [
                'Nama Usaha',
                'Jenis Usaha',
                'Alamat',
                'Telepon',
                'URL Logo',
                'Terakhir Update'
              ],
              'rows': [
                [
                  profil.namaUsaha,
                  profil.jenisUsaha,
                  profil.alamat,
                  profil.telepon,
                  logoKolom,
                  DateTime.now().toIso8601String(),
                ]
              ],
            }),
          )
          .timeout(const Duration(seconds: 12));

      if (res.statusCode != 200 && res.statusCode != 302) {
        return 'Gagal menyinkronkan Profil Usaha (HTTP ${res.statusCode}).';
      }
      return null;
    } catch (_) {
      return 'Koneksi internet terputus saat menyinkronkan Profil Usaha.';
    }
  }

  Future<String?> sinkronkanStokSaja({bool allowEmpty = false}) async {
    if (_sedangTarikData) return null;
    if (!await _pastikanUrlSiap()) {
      return 'URL Google Apps Script belum diisi.';
    }

    try {
      final daftarStok = await DatabaseService.instance.getAllStok();
      if (daftarStok.isEmpty && !allowEmpty) return null;

      // Ambil ringkasan porsi & HPP otomatis untuk produk yang punya Resep BOM
      final mapBom = await ResepController().ambilSemuaRingkasanBom();

      final stokRows = daftarStok.map((s) {
        final bom = mapBom[s.kode];
        final punyaResep = bom != null && bom.punyaResep;

        final modalTampil = punyaResep ? bom.hppOtomatis : s.modal;
        final stokTampil = punyaResep ? bom.porsiSiapJual : s.stok;
        final marginTampil = s.jual - modalTampil;

        return [
          s.kode,
          s.nama,
          s.kategori,
          s.satuan,
          modalTampil,
          s.jual,
          marginTampil,
          stokTampil,
          s.minStok,
          DateTime.now().toIso8601String(),
          s.gambar ?? '',
        ];
      }).toList();

      final res = await http
          .post(
            Uri.parse(webhookUrl.trim()),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'tipe': 'Stok',
              'mode': 'replace',
              'allow_empty': allowEmpty,
              'headers': [
                'Kode',
                'Nama Produk',
                'Kategori',
                'Satuan',
                'Harga Modal',
                'Harga Jual',
                'Margin',
                'Sisa Stok',
                'Batas Min',
                'Terakhir Update',
                'URL Gambar'
              ],
              'rows': stokRows,
            }),
          )
          .timeout(const Duration(seconds: 12));

      if (res.statusCode != 200 && res.statusCode != 302) {
        return 'Gagal mengirim data Stok (HTTP ${res.statusCode}).';
      }
      return null;
    } catch (_) {
      return 'Koneksi internet terputus atau URL tidak valid.';
    }
  }

  Future<String?> sinkronkanJasaSaja({bool allowEmpty = false}) async {
    if (_sedangTarikData) return null;
    if (!await _pastikanUrlSiap()) {
      return 'URL Google Apps Script belum diisi.';
    }

    try {
      final daftarJasa = await DatabaseService.instance.getAllJasa();
      if (daftarJasa.isEmpty && !allowEmpty) return null;

      final jasaRows = daftarJasa.map((j) {
        final m = j.toMap();
        return [
          m['kode'] ?? j.kode,
          m['nama'] ?? j.nama,
          m['kategori'] ?? 'Jasa & Layanan',
          m['harga'] ?? m['tarif'] ?? 0,
          (m['harga_fleksibel'] == 1) ? 'Fleksibel' : 'Tarif Tetap',
          DateTime.now().toIso8601String(),
        ];
      }).toList();

      final res = await http
          .post(
            Uri.parse(webhookUrl.trim()),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'tipe': 'Jasa',
              'mode': 'replace',
              'allow_empty': allowEmpty,
              'headers': [
                'Kode Jasa',
                'Nama Layanan',
                'Kategori',
                'Tarif (Rp)',
                'Tipe Harga',
                'Terakhir Update'
              ],
              'rows': jasaRows,
            }),
          )
          .timeout(const Duration(seconds: 12));

      if (res.statusCode != 200 && res.statusCode != 302) {
        return 'Gagal mengirim data Jasa (HTTP ${res.statusCode}).';
      }
      return null;
    } catch (_) {
      return 'Koneksi internet terputus atau URL tidak valid.';
    }
  }

  Future<String?> sinkronkanTransaksiSaja({bool allowEmpty = false}) async {
    if (_sedangTarikData) return null;
    if (!await _pastikanUrlSiap()) {
      return 'URL Google Apps Script belum diisi.';
    }

    try {
      final daftarLaporan = await DatabaseService.instance.getAllLaporan();
      final daftarRefund = await RefundController().ambilSemuaRefund();
      if (daftarLaporan.isEmpty && !allowEmpty) return null;

      final transaksiRows = daftarLaporan.map((lap) {
        final refundNota =
            daftarRefund.where((r) => r.idLaporan == lap.noNota).toList();
        final totalRefund =
            refundNota.fold<int>(0, (sum, r) => sum + r.nominalRefund);

        final ringkasanItem = lap.items
            .map((i) => '${i.namaItem} (${i.qty} ${i.satuan})')
            .join(', ');
        final jasa = lap.komponenJasa;
        final barang = lap.komponenBarang;
        final subtotalAsli = jasa + barang;
        final potongan =
            (subtotalAsli - lap.totalBayar).clamp(0, subtotalAsli);

        // Simpan nilai ASLI transaksi sebelum refund agar saat ditarik ulang
        // selisih refund tidak terbaca sebagai Diskon dan tidak terpotong 2x
        final totalBayarAsli = lap.totalBayar;
        final totalModalAsli = lap.totalModal;
        final labaBersihAsli = totalBayarAsli - totalModalAsli;

        String catatanFinal =
            lap.catatan.trim().isEmpty ? '-' : lap.catatan.trim();
        if (totalRefund > 0 && !catatanFinal.contains('REFUND')) {
          final infoRefund = 'REFUND -Rp $totalRefund';
          catatanFinal =
              catatanFinal == '-' ? infoRefund : '$catatanFinal | $infoRefund';
        }

        final dataJsonItem = _encodeDetailItems(lap.items);

        return [
          lap.noNota,
          lap.tanggal.toIso8601String(),
          lap.namaKasir,
          lap.namaPelanggan.trim().isEmpty
              ? 'Pelanggan Umum'
              : lap.namaPelanggan.trim(),
          lap.metodeBayar,
          ringkasanItem,
          catatanFinal,
          jasa,
          barang,
          potongan,
          totalBayarAsli,
          totalModalAsli,
          labaBersihAsli,
          dataJsonItem,
        ];
      }).toList();

      final res = await http
          .post(
            Uri.parse(webhookUrl.trim()),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'tipe': 'Transaksi',
              'mode': 'replace',
              'allow_empty': allowEmpty,
              'headers': _headersTransaksi,
              'rows': transaksiRows,
            }),
          )
          .timeout(const Duration(seconds: 12));

      if (res.statusCode != 200 && res.statusCode != 302) {
        return 'Gagal mengirim data Transaksi (HTTP ${res.statusCode}).';
      }
      return null;
    } catch (_) {
      return 'Koneksi internet terputus atau URL tidak valid.';
    }
  }

  Future<String?> sinkronkanDiskonSaja({bool allowEmpty = false}) async {
    if (_sedangTarikData) return null;
    if (!await _pastikanUrlSiap()) {
      return 'URL Google Apps Script belum diisi.';
    }

    try {
      final sqfliteDb = await DatabaseService.instance.database;
      final daftarDiskon = await DiskonController().ambilSemuaDiskon(sqfliteDb);
      if (daftarDiskon.isEmpty && !allowEmpty) return null;

      final diskonRows = daftarDiskon.map((d) {
        return [
          d.id,
          d.kodeVoucher,
          d.namaPromo,
          d.tipePotongan,
          d.nilaiPotongan,
          d.minBelanja,
          d.maksPotongan,
          d.tanggalMulai.toIso8601String(),
          d.tanggalSelesai.toIso8601String(),
          d.aktif ? 1 : 0,
        ];
      }).toList();

      final res = await http
          .post(
            Uri.parse(webhookUrl.trim()),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'tipe': 'Diskon',
              'mode': 'replace',
              'allow_empty': allowEmpty,
              'headers': [
                'ID',
                'Kode Voucher',
                'Nama Promo',
                'Tipe Potongan',
                'Nilai Potongan',
                'Min Belanja',
                'Maks Potongan',
                'Tanggal Mulai',
                'Tanggal Selesai',
                'Aktif',
              ],
              'rows': diskonRows,
            }),
          )
          .timeout(const Duration(seconds: 12));

      if (res.statusCode != 200 && res.statusCode != 302) {
        return 'Gagal menyinkronkan data Diskon (HTTP ${res.statusCode}).';
      }
      return null;
    } catch (_) {
      return 'Koneksi internet terputus saat menyinkronkan data Diskon.';
    }
  }

  Future<String?> sinkronkanPengeluaranSaja({bool allowEmpty = false}) async {
    if (_sedangTarikData) return null;
    if (!await _pastikanUrlSiap()) {
      return 'URL Google Apps Script belum diisi.';
    }

    try {
      final daftarPengeluaran =
          await PengeluaranController().ambilSemuaPengeluaran();
      if (daftarPengeluaran.isEmpty && !allowEmpty) return null;

      final pengeluaranRows = daftarPengeluaran.map((p) {
        return [
          p.id,
          p.tanggal.toIso8601String(),
          p.jenis,
          p.kategori,
          p.keterangan,
          (p.kodeProduk == null || p.kodeProduk!.isEmpty) ? '-' : p.kodeProduk!,
          (p.namaProduk == null || p.namaProduk!.isEmpty) ? '-' : p.namaProduk!,
          p.qtyProduk,
          p.nominal,
          p.dicatatOleh,
        ];
      }).toList();

      final res = await http
          .post(
            Uri.parse(webhookUrl.trim()),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'tipe': 'Pengeluaran',
              'mode': 'replace',
              'allow_empty': allowEmpty,
              'headers': _headersPengeluaran,
              'rows': pengeluaranRows,
            }),
          )
          .timeout(const Duration(seconds: 12));

      if (res.statusCode != 200 && res.statusCode != 302) {
        return 'Gagal menyinkronkan data Pengeluaran (HTTP ${res.statusCode}).';
      }
      return null;
    } catch (_) {
      return 'Koneksi internet terputus saat menyinkronkan data Pengeluaran.';
    }
  }

  Future<String?> sinkronkanSupplierSaja({bool allowEmpty = false}) async {
    if (_sedangTarikData) return null;
    if (!await _pastikanUrlSiap()) {
      return 'URL Google Apps Script belum diisi.';
    }

    try {
      final daftarSupplier =
          await PembelianController().ambilSemuaSupplier();
      if (daftarSupplier.isEmpty && !allowEmpty) return null;

      final supplierRows = daftarSupplier.map((s) {
        return [
          s.id,
          s.nama,
          s.telepon.trim().isEmpty ? '-' : s.telepon.trim(),
          s.alamat.trim().isEmpty ? '-' : s.alamat.trim(),
          s.kategoriPemasok.trim().isEmpty ? 'Umum' : s.kategoriPemasok.trim(),
        ];
      }).toList();

      final res = await http
          .post(
            Uri.parse(webhookUrl.trim()),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'tipe': 'Supplier',
              'mode': 'replace',
              'allow_empty': allowEmpty,
              'headers': _headersSupplier,
              'rows': supplierRows,
            }),
          )
          .timeout(const Duration(seconds: 12));

      if (res.statusCode != 200 && res.statusCode != 302) {
        return 'Gagal menyinkronkan data Supplier (HTTP ${res.statusCode}).';
      }
      return null;
    } catch (_) {
      return 'Koneksi internet terputus saat menyinkronkan data Supplier.';
    }
  }

  Future<String?> sinkronkanPembelianSaja({bool allowEmpty = false}) async {
    if (_sedangTarikData) return null;
    if (!await _pastikanUrlSiap()) {
      return 'URL Google Apps Script belum diisi.';
    }

    try {
      final daftarPembelian =
          await PembelianController().ambilSemuaPembelian();
      if (daftarPembelian.isEmpty && !allowEmpty) return null;

      final pembelianRows = daftarPembelian.map((p) {
        final dataJsonItem =
            jsonEncode(p.items.map((item) => item.toMap()).toList());

        return [
          p.id,
          p.tanggal.toIso8601String(),
          p.namaSupplier,
          p.metodeBayar,
          p.ringkasanItemText,
          p.totalBelanja,
          p.catatan.trim().isEmpty ? '-' : p.catatan.trim(),
          p.dicatatOleh,
          dataJsonItem,
        ];
      }).toList();

      final res = await http
          .post(
            Uri.parse(webhookUrl.trim()),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'tipe': 'Pembelian',
              'mode': 'replace',
              'allow_empty': allowEmpty,
              'headers': _headersPembelian,
              'rows': pembelianRows,
            }),
          )
          .timeout(const Duration(seconds: 12));

      if (res.statusCode != 200 && res.statusCode != 302) {
        return 'Gagal menyinkronkan data Pembelian (HTTP ${res.statusCode}).';
      }
      return null;
    } catch (_) {
      return 'Koneksi internet terputus saat menyinkronkan data Pembelian.';
    }
  }

  Future<String?> sinkronkanRefundSaja({bool allowEmpty = false}) async {
    if (_sedangTarikData) return null;
    if (!await _pastikanUrlSiap()) {
      return 'URL Google Apps Script belum diisi.';
    }

    try {
      final daftarRefund = await RefundController().ambilSemuaRefund();
      if (daftarRefund.isEmpty && !allowEmpty) return null;

      final refundRows = daftarRefund.map((r) {
        return [
          r.id,
          r.idLaporan,
          r.tanggal.toIso8601String(),
          r.kodeProduk,
          r.namaProduk,
          r.qtyRefund,
          r.nominalRefund,
          r.hppRefund,
          r.kembalikanStok ? 'Ya' : 'Tidak',
          r.alasan,
          r.diprosesOleh,
        ];
      }).toList();

      final res = await http
          .post(
            Uri.parse(webhookUrl.trim()),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'tipe': 'Refund',
              'mode': 'replace',
              'allow_empty': allowEmpty,
              'headers': _headersRefund,
              'rows': refundRows,
            }),
          )
          .timeout(const Duration(seconds: 12));

      if (res.statusCode != 200 && res.statusCode != 302) {
        return 'Gagal menyinkronkan data Refund (HTTP ${res.statusCode}).';
      }
      return null;
    } catch (_) {
      return 'Koneksi internet terputus saat menyinkronkan data Refund.';
    }
  }

  Future<String?> sinkronkanBahanBakuSaja({bool allowEmpty = false}) async {
    if (_sedangTarikData) return null;
    if (!await _pastikanUrlSiap()) {
      return 'URL Google Apps Script belum diisi.';
    }

    try {
      final sqfliteDb = await DatabaseService.instance.database;
      await _pastikanTabelBomAda(sqfliteDb);
      final rows = await sqfliteDb.query('bahan_baku');
      if (rows.isEmpty && !allowEmpty) return null;

      final bahanRows = rows.map((b) {
        return [
          b['id'] ?? '',
          b['nama'] ?? '',
          b['satuan_terkecil'] ?? 'gram',
          b['stok_tersedia'] ?? 0,
          b['min_stok'] ?? 0,
          b['harga_per_satuan'] ?? 0,
        ];
      }).toList();

      final res = await http
          .post(
            Uri.parse(webhookUrl.trim()),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'tipe': 'Bahan_Baku',
              'mode': 'replace',
              'allow_empty': allowEmpty,
              'headers': _headersBahanBaku,
              'rows': bahanRows,
            }),
          )
          .timeout(const Duration(seconds: 12));

      if (res.statusCode != 200 && res.statusCode != 302) {
        return 'Gagal menyinkronkan data Bahan Baku (HTTP ${res.statusCode}).';
      }
      return null;
    } catch (_) {
      return 'Koneksi internet terputus saat menyinkronkan data Bahan Baku.';
    }
  }

  Future<String?> sinkronkanResepBomSaja({bool allowEmpty = false}) async {
    if (_sedangTarikData) return null;
    if (!await _pastikanUrlSiap()) {
      return 'URL Google Apps Script belum diisi.';
    }

    try {
      final sqfliteDb = await DatabaseService.instance.database;
      await _pastikanTabelBomAda(sqfliteDb);
      final rows = await sqfliteDb.query('resep_produk');
      if (rows.isEmpty && !allowEmpty) return null;

      final daftarStok = await DatabaseService.instance.getAllStok();
      final mapNamaProduk = {for (var s in daftarStok) s.kode: s.nama};

      final rowsBahan = await sqfliteDb.query('bahan_baku');
      final mapBahan = {
        for (var b in rowsBahan) (b['id']?.toString() ?? ''): b
      };

      // Kelompokkan resep berdasarkan kode_produk
      final Map<String, List> groupByProduk = {};
      for (final r in rows) {
        final kodeProduk = r['kode_produk']?.toString() ?? '';
        if (kodeProduk.isEmpty) continue;
        groupByProduk.putIfAbsent(kodeProduk, () => []).add(r);
      }

      final resepRows = groupByProduk.entries.map((entry) {
        final kodeProduk = entry.key;
        final namaProduk = mapNamaProduk[kodeProduk] ?? '-';
        final listItem = entry.value;

        final List<String> rincianTeks = [];
        final List dataJson = [];

        for (final r in listItem) {
          final idBahan = r['bahan_baku_id']?.toString() ?? '';
          final takaranRaw = (r['takaran_per_porsi'] as num?)?.toDouble() ?? 0.0;

          // Jika bilangan bulat (misal 20.0) ubah jadi "20", jika desimal (misal 2.5) tetap "2.5"
          final takaranTeks = takaranRaw == takaranRaw.toInt()
              ? takaranRaw.toInt().toString()
              : takaranRaw.toString();

          final bahan = mapBahan[idBahan];
          final namaBahan = bahan?['nama']?.toString() ?? '-';
          final satuan = bahan?['satuan_terkecil']?.toString() ?? 'gram';

          rincianTeks.add('$namaBahan ($takaranTeks $satuan)');
          dataJson.add({
            'id_bahan': idBahan,
            'takaran': takaranRaw == takaranRaw.toInt()
                ? takaranRaw.toInt()
                : takaranRaw,
          });
        }

        return [
          kodeProduk,
          namaProduk,
          rincianTeks.join(', '),
          jsonEncode(dataJson),
        ];
      }).toList();

      final res = await http
          .post(
            Uri.parse(webhookUrl.trim()),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'tipe': 'Resep_BOM',
              'mode': 'replace',
              'allow_empty': allowEmpty,
              'headers': _headersResepBom,
              'rows': resepRows,
            }),
          )
          .timeout(const Duration(seconds: 12));

      if (res.statusCode != 200 && res.statusCode != 302) {
        return 'Gagal menyinkronkan data Resep BOM (HTTP ${res.statusCode}).';
      }
      return null;
    } catch (_) {
      return 'Koneksi internet terputus saat menyinkronkan data Resep BOM.';
    }
  }

  /// Sinkronisasi manual dari tombol di halaman Usaha & Akun
  Future<String?> sinkronkanMasterData() async {
    if (!await _pastikanUrlSiap()) {
      return 'URL Google Apps Script belum diisi.';
    }

    final errStok = await sinkronkanStokSaja(allowEmpty: false);
    if (errStok != null) {
      return 'Koneksi internet terputus atau URL tidak valid. Data tetap aman tersimpan lokal.';
    }

    await sinkronkanJasaSaja(allowEmpty: false);
    await sinkronkanTransaksiSaja(allowEmpty: false);
    await sinkronkanProfilUsaha();
    await sinkronkanRoleSaja();
    await sinkronkanAkunSaja();
    await sinkronkanDiskonSaja(allowEmpty: false);
    await sinkronkanPengeluaranSaja(allowEmpty: false);
    await sinkronkanSupplierSaja(allowEmpty: false);
    await sinkronkanPembelianSaja(allowEmpty: false);
    await sinkronkanRefundSaja(allowEmpty: false);
    await sinkronkanBahanBakuSaja(allowEmpty: false);
    await sinkronkanResepBomSaja(allowEmpty: false);
    return null;
  }

  Future<bool> kirimTransaksiBaru({
    required String noNota,
    required String tanggal,
    required String namaKasir,
    required String metodeBayar,
    required String ringkasanItem,
    required int totalBelanja,
    required int totalLaba,
    int komponenJasa = 0,
    int komponenBarang = 0,
    int diskon = 0,
    int totalModal = 0,
    String namaPelanggan = 'Pelanggan Umum',
    String catatan = '',
    List<DetailLaporanModel> items = const [],
  }) async {
    if (!await _pastikanUrlSiap()) return false;

    try {
      final dataJsonItem = items.isNotEmpty ? _encodeDetailItems(items) : '';

      final response = await http
          .post(
            Uri.parse(webhookUrl.trim()),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'tipe': 'Transaksi',
              'mode': 'append',
              'headers': _headersTransaksi,
              'rows': [
                [
                  noNota,
                  tanggal,
                  namaKasir,
                  namaPelanggan.trim().isEmpty
                      ? 'Pelanggan Umum'
                      : namaPelanggan.trim(),
                  metodeBayar,
                  ringkasanItem,
                  catatan.trim().isEmpty ? '-' : catatan.trim(),
                  komponenJasa,
                  komponenBarang,
                  diskon,
                  totalBelanja,
                  totalModal,
                  totalLaba,
                  dataJsonItem,
                ]
              ],
            }),
          )
          .timeout(const Duration(seconds: 8));

      jadwalkanSyncStok(allowEmpty: false);
      jadwalkanSyncBahanBaku(allowEmpty: false);

      return response.statusCode == 200 || response.statusCode == 302;
    } catch (_) {
      return false;
    }
  }
}