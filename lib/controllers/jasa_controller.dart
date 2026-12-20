import '../models/jasa_model.dart';
import '../models/toko_model.dart';
import '../services/database_service.dart';
import '../services/sheets_sync_service.dart';

class JasaController {
  final DatabaseService _dbService = DatabaseService.instance;

  Future<List<JasaModel>> ambilSemuaJasa() async {
    return await _dbService.getAllJasa();
  }

  Future<String?> tambahJasa({
    required String nama,
    required String satuan,
    required String ketentuanKasir,
    required int harga,
    required bool hargaFleksibel,
  }) async {
    if (nama.trim().isEmpty) {
      return 'Nama layanan jasa wajib diisi.';
    }
    if (harga < 0) {
      return 'Tarif baku tidak valid.';
    }

    final semua = await _dbService.getAllJasa();
    final nomorUrut = (semua.length + 1).toString().padLeft(2, '0');
    final kodeOtomatis = 'JSA-$nomorUrut';

    final jasaBaru = JasaModel(
      kode: kodeOtomatis,
      nama: nama.trim(),
      satuan: satuan.trim().isEmpty ? 'per pengerjaan' : satuan.trim(),
      ketentuanKasir: ketentuanKasir.trim().isEmpty
          ? (hargaFleksibel ? 'Bisa disesuaikan di kasir' : 'Harga mati di kasir')
          : ketentuanKasir.trim(),
      harga: harga,
      hargaFleksibel: hargaFleksibel,
    );

    await _dbService.insertJasa(jasaBaru);
    SheetsSyncService.instance.jadwalkanSyncJasa();
    return null;
  }

  Future<String?> editJasa(JasaModel item) async {
    if (item.id == null) return 'ID layanan tidak ditemukan.';
    if (item.nama.trim().isEmpty) return 'Nama layanan wajib diisi.';
    if (item.harga < 0) return 'Tarif jasa tidak valid.';

    await _dbService.updateJasa(item);
    SheetsSyncService.instance.jadwalkanSyncJasa();
    return null;
  }

  Future<void> hapusJasa(int id) async {
    await _dbService.deleteJasa(id);
    SheetsSyncService.instance.jadwalkanSyncJasa(allowEmpty: true);
  }

  // ==================== PENGATURAN MODUL JASA & PROFIL TOKO ====================
  Future<TokoModel> ambilProfilToko() async {
    return await _dbService.getPengaturanToko();
  }

  Future<void> ubahStatusModulJasa(bool aktif) async {
    final profilSaatIni = await _dbService.getPengaturanToko();
    final profilUpdate = TokoModel(
      id: profilSaatIni.id,
      namaUsaha: profilSaatIni.namaUsaha,
      jenisUsaha: profilSaatIni.jenisUsaha,
      alamat: profilSaatIni.alamat,
      telepon: profilSaatIni.telepon,
      fiturJasaAktif: aktif,
    );
    await _dbService.updatePengaturanToko(profilUpdate);
  }
}