import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../models/jasa_model.dart';
import '../models/laporan_model.dart';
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

  bool _sedangTarikData = false;
  DateTime? _terakhirTarikSukses;

  bool get isConfigured =>
      webhookUrl.trim().isNotEmpty &&
      webhookUrl.trim().startsWith('https://script.google.com/');

  Future<bool> _pastikanUrlSiap() async {
    if (!isConfigured) {
      webhookUrl = await AppStorageService.instance.bacaWebhookUrl();
    }
    return isConfigured;
  }

  void jadwalkanSyncStok() {
    if (_sedangTarikData) return;
    _timerStok?.cancel();
    _timerStok = Timer(const Duration(milliseconds: 1500), () {
      sinkronkanStokSaja();
    });
  }

  void jadwalkanSyncJasa() {
    if (_sedangTarikData) return;
    _timerJasa?.cancel();
    _timerJasa = Timer(const Duration(milliseconds: 1500), () {
      sinkronkanJasaSaja();
    });
  }

  void jadwalkanSyncTransaksi({bool allowEmpty = false}) {
    if (_sedangTarikData) return;
    _timerTransaksi?.cancel();
    _timerTransaksi = Timer(const Duration(milliseconds: 1500), () {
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
      final List<dynamic> cloudStok = decoded['stok'] ?? [];
      if (cloudStok.isNotEmpty) {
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
      final List<dynamic> cloudJasa = decoded['jasa'] ?? [];
      if (cloudJasa.isNotEmpty) {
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
      final List<dynamic> cloudTransaksi = decoded['transaksi'] ?? [];
      if (cloudTransaksi.isNotEmpty) {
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
          final metodeBayar = row[3].toString();
          final rincianStr = row[4].toString();
          final totalOmzet = int.tryParse(row[5].toString()) ?? 0;
          final labaBersih = int.tryParse(row[6].toString()) ?? 0;
          final totalModal = (totalOmzet - labaBersih).clamp(0, totalOmzet);

          final notaBaru = LaporanModel(
            noNota: noNota,
            tanggal: tanggal,
            namaKasir: namaKasir,
            namaPelanggan: 'Pelanggan Umum',
            metodeBayar: metodeBayar,
            catatan: '',
            totalBayar: totalOmzet,
            totalModal: totalModal,
            uangDiterima: totalOmzet,
            kembalian: 0,
            items: [
              DetailLaporanModel(
                tipeItem: 'produk',
                kodeItem: 'CLOUD',
                namaItem: rincianStr.isEmpty ? 'Transaksi Kasir' : rincianStr,
                qty: 1,
                satuan: 'paket',
                hargaModal: totalModal,
                hargaJual: totalOmzet,
                hargaFleksibel: false,
              ),
            ],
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

        // Hapus role custom lokal yang sudah dihapus dari Google Sheets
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

        // Hapus akun lokal yang sudah dihapus dari spreadsheet (hanya jika minimal ada 1 admin di cloud)
        if (adaAdminDiCloud && usernameCloud.isNotEmpty) {
          final lokalUsers = await db.getAllUsers();
          for (final u in lokalUsers) {
            if (!usernameCloud.contains(u.username.trim().toLowerCase())) {
              await db.deleteUserByUsername(u.username);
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
          u.roleRaw, // Menyimpan nama role dinamis (admin, kasir, atau role custom)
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

      final stokRows = daftarStok
          .map((s) => [
                s.kode,
                s.nama,
                s.kategori,
                s.satuan,
                s.modal,
                s.jual,
                s.margin,
                s.stok,
                s.minStok,
                DateTime.now().toIso8601String(),
                s.gambar ?? '',
              ])
          .toList();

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
      if (daftarLaporan.isEmpty && !allowEmpty) return null;

      final transaksiRows = daftarLaporan.map((lap) {
        final ringkasanItem = lap.items
            .map((i) => '${i.namaItem} (${i.qty} ${i.satuan})')
            .join(', ');
        final labaBersih = lap.totalBayar - lap.totalModal;

        return [
          lap.noNota,
          lap.tanggal.toIso8601String(),
          lap.namaKasir,
          lap.metodeBayar,
          ringkasanItem,
          lap.totalBayar,
          labaBersih,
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
              'headers': [
                'No Nota',
                'Waktu Transaksi',
                'Kasir',
                'Metode Bayar',
                'Rincian Item',
                'Total Omzet (Rp)',
                'Laba Bersih (Rp)'
              ],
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

  /// Sinkronisasi manual dari tombol di halaman Usaha & Akun
  Future<String?> sinkronkanMasterData() async {
    if (!await _pastikanUrlSiap()) {
      return 'URL Google Apps Script belum diisi.';
    }

    final errStok = await sinkronkanStokSaja();
    if (errStok != null) {
      return 'Koneksi internet terputus atau URL tidak valid. Data tetap aman tersimpan lokal.';
    }

    await sinkronkanJasaSaja();
    await sinkronkanTransaksiSaja();
    await sinkronkanProfilUsaha();
    await sinkronkanRoleSaja();
    await sinkronkanAkunSaja();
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
  }) async {
    if (!await _pastikanUrlSiap()) return false;

    try {
      final response = await http
          .post(
            Uri.parse(webhookUrl.trim()),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'tipe': 'Transaksi',
              'mode': 'append',
              'headers': [
                'No Nota',
                'Waktu Transaksi',
                'Kasir',
                'Metode Bayar',
                'Rincian Item',
                'Total Omzet (Rp)',
                'Laba Bersih (Rp)'
              ],
              'rows': [
                [
                  noNota,
                  tanggal,
                  namaKasir,
                  metodeBayar,
                  ringkasanItem,
                  totalBelanja,
                  totalLaba,
                ]
              ],
            }),
          )
          .timeout(const Duration(seconds: 8));

      jadwalkanSyncStok();

      return response.statusCode == 200 || response.statusCode == 302;
    } catch (_) {
      return false;
    }
  }
}