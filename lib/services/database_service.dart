import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:path/path.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import '../models/jasa_model.dart';
import '../models/kategori_model.dart';
import '../models/laporan_model.dart';
import '../models/role_model.dart';
import '../models/stok_model.dart';
import '../models/toko_model.dart';
import '../models/user_model.dart';

class DatabaseService {
  static final DatabaseService instance = DatabaseService._internal();
  static Database? _database;

  DatabaseService._internal();

  // Secret salt internal agar hash SHA-256 tidak mudah ditebak lewat rainbow table
  static const String _passwordSalt = 'UMKM_POS_SECURE_SALT_2026_#99';

  /// Mengubah password plain text menjadi hash SHA-256 (64 karakter hex).
  /// Jika input sudah berupa hash SHA-256 valid, kembalikan apa adanya.
  static String hashPassword(String input) {
    final bersih = input.trim();
    if (bersih.isEmpty) return '';
    if (bersih.startsWith('sha256:')) return bersih;
    final bytes = utf8.encode('$_passwordSalt:$bersih');
    final digest = sha256.convert(bytes);
    return 'sha256:${digest.toString()}';
  }

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }

    final String dbFolder = await getDatabasesPath();
    final String dbPath = join(dbFolder, 'umkm_pos_system.db');

    return await openDatabase(
      dbPath,
      version: 8,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
      onOpen: _onOpen,
    );
  }

  Future<void> _onOpen(Database db) async {
    final infoToko = await db.rawQuery("PRAGMA table_info(pengaturan_toko)");
    final adaLogoPath = infoToko.any((col) => col['name'] == 'logo_path');
    if (!adaLogoPath) {
      await db.execute("ALTER TABLE pengaturan_toko ADD COLUMN logo_path TEXT");
    }

    await _createRolesTable(db);
    await _seedDefaultRoles(db);
  }

  Future<void> _createRolesTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS roles (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        nama_role TEXT UNIQUE NOT NULL,
        deskripsi TEXT DEFAULT '',
        hak_akses TEXT NOT NULL DEFAULT '',
        is_system INTEGER NOT NULL DEFAULT 0
      )
    ''');
  }

  Future<void> _seedDefaultRoles(Database db) async {
    // Role Owner / Admin (akses penuh & tidak bisa dihapus)
    await db.insert(
      'roles',
      {
        'nama_role': 'admin',
        'deskripsi': 'Pemilik Usaha / Super Admin dengan akses penuh ke seluruh fitur',
        'hak_akses': AppPermissions.semuaIzin.join(','),
        'is_system': 1,
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );

    // Role Kasir bawaan
    await db.insert(
      'roles',
      {
        'nama_role': 'kasir',
        'deskripsi': 'Petugas Kasir operasional transaksi harian & cetak nota',
        'hak_akses': AppPermissions.defaultIzinKasir.join(','),
        'is_system': 1,
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE users (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        nama TEXT NOT NULL,
        username TEXT UNIQUE NOT NULL,
        password TEXT NOT NULL,
        role TEXT NOT NULL
      )
    ''');

    await _createRolesTable(db);

    await db.execute('''
      CREATE TABLE barang (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        kode TEXT UNIQUE NOT NULL,
        nama TEXT NOT NULL,
        kategori TEXT NOT NULL,
        satuan TEXT NOT NULL DEFAULT 'pcs',
        rak TEXT DEFAULT '-',
        gambar TEXT,
        modal INTEGER NOT NULL,
        jual INTEGER NOT NULL,
        stok INTEGER NOT NULL,
        min_stok INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE kategori (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        nama TEXT UNIQUE NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE pengaturan_toko (
        id INTEGER PRIMARY KEY CHECK (id = 1),
        nama_usaha TEXT NOT NULL,
        jenis_usaha TEXT NOT NULL,
        alamat TEXT DEFAULT '',
        telepon TEXT DEFAULT '',
        logo_path TEXT,
        fitur_jasa_aktif INTEGER NOT NULL DEFAULT 1
      )
    ''');

    await db.execute('''
      CREATE TABLE jasa (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        kode TEXT UNIQUE NOT NULL,
        nama TEXT NOT NULL,
        kategori TEXT NOT NULL DEFAULT 'Layanan Umum',
        harga INTEGER NOT NULL,
        harga_fleksibel INTEGER NOT NULL DEFAULT 0,
        estimasi_durasi TEXT DEFAULT '-'
      )
    ''');

    await _createLaporanTables(db);
    await _seedDefaultData(db);
  }

  Future<void> _createLaporanTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS transaksi (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        no_nota TEXT UNIQUE NOT NULL,
        tanggal TEXT NOT NULL,
        nama_kasir TEXT NOT NULL,
        nama_pelanggan TEXT DEFAULT 'Pelanggan Umum',
        metode_bayar TEXT NOT NULL DEFAULT 'Tunai',
        total_modal INTEGER NOT NULL DEFAULT 0,
        total_bayar INTEGER NOT NULL,
        uang_diterima INTEGER NOT NULL,
        kembalian INTEGER NOT NULL DEFAULT 0,
        catatan TEXT DEFAULT ''
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS detail_transaksi (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        transaksi_id INTEGER NOT NULL,
        tipe_item TEXT NOT NULL,
        kode_item TEXT NOT NULL,
        nama_item TEXT NOT NULL,
        qty INTEGER NOT NULL,
        satuan TEXT DEFAULT 'pcs',
        harga_modal INTEGER NOT NULL DEFAULT 0,
        harga_jual INTEGER NOT NULL,
        harga_fleksibel INTEGER NOT NULL DEFAULT 0,
        FOREIGN KEY (transaksi_id) REFERENCES transaksi (id) ON DELETE CASCADE
      )
    ''');
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute(
          "ALTER TABLE barang ADD COLUMN satuan TEXT NOT NULL DEFAULT 'pcs'");
      await db.execute('''
        CREATE TABLE IF NOT EXISTS kategori (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          nama TEXT UNIQUE NOT NULL
        )
      ''');
      await db.execute('''
        CREATE TABLE IF NOT EXISTS pengaturan_toko (
          id INTEGER PRIMARY KEY CHECK (id = 1),
          nama_usaha TEXT NOT NULL,
          jenis_usaha TEXT NOT NULL,
          alamat TEXT DEFAULT '',
          telepon TEXT DEFAULT '',
          logo_path TEXT,
          fitur_jasa_aktif INTEGER NOT NULL DEFAULT 1
        )
      ''');
      await _seedKategoriDanToko(db);
    }
    if (oldVersion < 3) {
      await db.execute('ALTER TABLE barang ADD COLUMN gambar TEXT');
    }
    if (oldVersion < 4) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS jasa (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          kode TEXT UNIQUE NOT NULL,
          nama TEXT NOT NULL,
          kategori TEXT NOT NULL DEFAULT 'Layanan Umum',
          harga INTEGER NOT NULL,
          harga_fleksibel INTEGER NOT NULL DEFAULT 0,
          estimasi_durasi TEXT DEFAULT '-'
        )
      ''');
    }
    if (oldVersion < 5) {
      await _createLaporanTables(db);
    }
    if (oldVersion >= 5 && oldVersion < 6) {
      await db.execute(
          'ALTER TABLE detail_transaksi ADD COLUMN harga_fleksibel INTEGER NOT NULL DEFAULT 0');
    }
    if (oldVersion < 7) {
      final infoToko = await db.rawQuery("PRAGMA table_info(pengaturan_toko)");
      final adaLogoPath = infoToko.any((col) => col['name'] == 'logo_path');
      if (!adaLogoPath) {
        await db.execute('ALTER TABLE pengaturan_toko ADD COLUMN logo_path TEXT');
      }
    }
    if (oldVersion < 8) {
      await _createRolesTable(db);
      await _seedDefaultRoles(db);
    }
  }

  Future<void> _seedDefaultData(Database db) async {
    await _seedDefaultRoles(db);

    await db.insert('users', {
      'nama': 'Budi Santoso (Pemilik)',
      'username': 'admin',
      'password': hashPassword('123'),
      'role': 'admin',
    });

    await db.insert('users', {
      'nama': 'Siti Aminah (Kasir)',
      'username': 'kasir',
      'password': hashPassword('123'),
      'role': 'kasir',
    });

    await _seedKategoriDanToko(db);
  }

  Future<void> _seedKategoriDanToko(Database db) async {
    final kategoriAwal = [
      'Makanan & Minuman',
      'Sembako & Bahan Pokok',
      'Produk Retail & Harian',
      'Suku Cadang & Teknis',
      'Lainnya',
    ];

    for (final nama in kategoriAwal) {
      await db.insert(
        'kategori',
        {'nama': nama},
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }

    await db.insert(
      'pengaturan_toko',
      {
        'id': 1,
        'nama_usaha': 'Usaha Maju Bersama',
        'jenis_usaha': 'Campuran (Produk & Jasa)',
        'alamat': '',
        'telepon': '',
        'logo_path': null,
        'fitur_jasa_aktif': 1,
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  // ==================== QUERY ROLES & HAK AKSES ====================
  Future<List<RoleModel>> getAllRoles() async {
    final db = await database;
    final res = await db.query('roles', orderBy: 'is_system DESC, id ASC');
    return res.map((e) => RoleModel.fromMap(e)).toList();
  }

  Future<RoleModel?> getRoleByName(String namaRole) async {
    final db = await database;
    final cleanName = namaRole.trim();
    final res = await db.query(
      'roles',
      where: 'LOWER(nama_role) = ?',
      whereArgs: [cleanName.toLowerCase()],
      limit: 1,
    );
    if (res.isNotEmpty) {
      return RoleModel.fromMap(res.first);
    }
    return null;
  }

  Future<int> insertRole(RoleModel role) async {
    final db = await database;
    return await db.insert('roles', role.toMap());
  }

  Future<int> updateRole(RoleModel role) async {
    final db = await database;
    if (role.id == null) return 0;
    return await db.update(
      'roles',
      {
        'nama_role': role.namaRole.trim(),
        'deskripsi': role.deskripsi.trim(),
        'hak_akses': role.hakAksesString,
      },
      where: 'id = ?',
      whereArgs: [role.id],
    );
  }

  /// Simpan atau perbarui role yang ditarik dari Google Sheets
  Future<void> upsertRoleDariCloud(RoleModel role) async {
    final db = await database;
    final cleanName = role.namaRole.trim();
    if (cleanName.isEmpty) return;

    final existing = await db.query(
      'roles',
      where: 'LOWER(nama_role) = ?',
      whereArgs: [cleanName.toLowerCase()],
    );

    if (existing.isNotEmpty) {
      final row = existing.first;
      // Jangan timpa role 'admin' agar pemilik tidak pernah terkunci dari cloud
      if (cleanName.toLowerCase() == 'admin' || cleanName.toLowerCase() == 'owner') {
        return;
      }
      await db.update(
        'roles',
        {
          'deskripsi': role.deskripsi.trim(),
          'hak_akses': role.hakAksesString,
        },
        where: 'id = ?',
        whereArgs: [row['id']],
      );
    } else {
      await db.insert('roles', {
        'nama_role': cleanName,
        'deskripsi': role.deskripsi.trim(),
        'hak_akses': role.hakAksesString,
        'is_system': role.isSystemRole ? 1 : 0,
      });
    }
  }

  Future<int> deleteRole(int id) async {
    final db = await database;
    return await db.delete(
      'roles',
      where: 'id = ? AND is_system = 0',
      whereArgs: [id],
    );
  }

  // ==================== QUERY AUTH & USERS ====================
  Future<UserModel?> authenticateUser(String username, String password) async {
    final db = await database;
    final userClean = username.trim().toLowerCase();
    final passHashed = hashPassword(password);

    // 1. Cek kecocokan dengan password terenkripsi (SHA-256)
    final res = await db.query(
      'users',
      where: 'username = ? AND password = ?',
      whereArgs: [userClean, passHashed],
    );
    if (res.isNotEmpty) {
      return UserModel.fromMap(res.first);
    }

    // 2. Kompatibilitas akun lama (plain text) -> auto-upgrade ke SHA-256 saat login
    final resLegacy = await db.query(
      'users',
      where: 'username = ? AND password = ?',
      whereArgs: [userClean, password.trim()],
    );
    if (resLegacy.isNotEmpty) {
      final user = UserModel.fromMap(resLegacy.first);
      if (user.id != null) {
        await db.update(
          'users',
          {'password': passHashed},
          where: 'id = ?',
          whereArgs: [user.id],
        );
      }
      return user;
    }

    return null;
  }

  Future<List<UserModel>> getAllUsers() async {
    final db = await database;
    final res = await db.query('users', orderBy: 'id ASC');
    return res.map((e) => UserModel.fromMap(e)).toList();
  }

  Future<int> insertUser({
    required String nama,
    required String username,
    required String password,
    required String role,
  }) async {
    final db = await database;
    return await db.insert('users', {
      'nama': nama.trim(),
      'username': username.trim().toLowerCase(),
      'password': hashPassword(password),
      'role': role,
    });
  }

  Future<int> updateUser({
    required int id,
    required String nama,
    required String username,
    required String password,
    required String role,
  }) async {
    final db = await database;
    return await db.update(
      'users',
      {
        'nama': nama.trim(),
        'username': username.trim().toLowerCase(),
        'password': hashPassword(password),
        'role': role,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Simpan atau perbarui akun yang ditarik dari Google Sheets
  Future<void> upsertUserDariCloud({
    required String nama,
    required String username,
    required String passwordHash,
    required String role,
  }) async {
    final db = await database;
    final userClean = username.trim().toLowerCase();
    final passFinal = hashPassword(passwordHash);

    final existing = await db.query(
      'users',
      where: 'username = ?',
      whereArgs: [userClean],
    );

    if (existing.isNotEmpty) {
      final row = existing.first;
      if (row['nama'] != nama.trim() ||
          row['password'] != passFinal ||
          row['role'] != role) {
        await db.update(
          'users',
          {
            'nama': nama.trim(),
            'password': passFinal,
            'role': role,
          },
          where: 'id = ?',
          whereArgs: [row['id']],
        );
      }
    } else {
      await db.insert('users', {
        'nama': nama.trim(),
        'username': userClean,
        'password': passFinal,
        'role': role,
      });
    }
  }

  Future<int> deleteUser(int id) async {
    final db = await database;
    return await db.delete('users', where: 'id = ?', whereArgs: [id]);
  }

  Future<int> deleteUserByUsername(String username) async {
    final db = await database;
    return await db.delete(
      'users',
      where: 'username = ?',
      whereArgs: [username.trim().toLowerCase()],
    );
  }

  // ==================== QUERY STOK / PRODUK ====================
  Future<List<StokModel>> getAllStok() async {
    final db = await database;
    final res = await db.query('barang', orderBy: 'id DESC');
    return res.map((e) => StokModel.fromMap(e)).toList();
  }

  Future<int> insertStok(StokModel item) async {
    final db = await database;
    return await db.insert(
      'barang',
      item.toMap(),
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  Future<int> updateStok(int id, int stokBaru) async {
    final db = await database;
    return await db.update(
      'barang',
      {'stok': stokBaru},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> updateProdukLengkap(StokModel item) async {
    final db = await database;
    return await db.update(
      'barang',
      item.toMap(),
      where: 'id = ?',
      whereArgs: [item.id],
    );
  }

  Future<int> deleteStok(int id) async {
    final db = await database;
    return await db.delete('barang', where: 'id = ?', whereArgs: [id]);
  }

  // ==================== QUERY KATALOG JASA / LAYANAN ====================
  Future<List<JasaModel>> getAllJasa() async {
    final db = await database;
    final res = await db.query('jasa', orderBy: 'id DESC');
    return res.map((e) => JasaModel.fromMap(e)).toList();
  }

  Future<int> insertJasa(JasaModel item) async {
    final db = await database;
    return await db.insert(
      'jasa',
      item.toMap(),
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  Future<int> updateJasa(JasaModel item) async {
    final db = await database;
    return await db.update(
      'jasa',
      item.toMap(),
      where: 'id = ?',
      whereArgs: [item.id],
    );
  }

  Future<int> deleteJasa(int id) async {
    final db = await database;
    return await db.delete('jasa', where: 'id = ?', whereArgs: [id]);
  }

  // ==================== QUERY LAPORAN & RIWAYAT NOTA ====================
  Future<int> insertLaporan(LaporanModel laporan) async {
    final db = await database;
    return await db.transaction((txn) async {
      final trxId = await txn.insert('transaksi', laporan.toMap());

      for (final item in laporan.items) {
        await txn.insert('detail_transaksi', {
          'transaksi_id': trxId,
          'tipe_item': item.tipeItem,
          'kode_item': item.kodeItem,
          'nama_item': item.namaItem,
          'qty': item.qty,
          'satuan': item.satuan,
          'harga_modal': item.hargaModal,
          'harga_jual': item.hargaJual,
          'harga_fleksibel': item.hargaFleksibel ? 1 : 0,
        });

        if (item.tipeItem == 'produk') {
          await txn.rawUpdate(
            'UPDATE barang SET stok = MAX(0, stok - ?) WHERE kode = ?',
            [item.qty, item.kodeItem],
          );
        }
      }

      return trxId;
    });
  }

  Future<int> insertLaporanDariCloud(LaporanModel laporan) async {
    final db = await database;
    return await db.transaction((txn) async {
      final trxId = await txn.insert(
        'transaksi',
        laporan.toMap(),
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );

      if (trxId == 0) return 0;

      for (final item in laporan.items) {
        await txn.insert('detail_transaksi', {
          'transaksi_id': trxId,
          'tipe_item': item.tipeItem,
          'kode_item': item.kodeItem,
          'nama_item': item.namaItem,
          'qty': item.qty,
          'satuan': item.satuan,
          'harga_modal': item.hargaModal,
          'harga_jual': item.hargaJual,
          'harga_fleksibel': item.hargaFleksibel ? 1 : 0,
        });
      }

      return trxId;
    });
  }

  Future<List<LaporanModel>> getAllLaporan() async {
    final db = await database;
    final trxRows =
        await db.query('transaksi', orderBy: 'tanggal DESC, id DESC');
    final List<LaporanModel> hasil = [];

    for (final row in trxRows) {
      final trxId = row['id'] as int;
      final detailRows = await db.query(
        'detail_transaksi',
        where: 'transaksi_id = ?',
        whereArgs: [trxId],
        orderBy: 'id ASC',
      );
      final items =
          detailRows.map((d) => DetailLaporanModel.fromMap(d)).toList();
      hasil.add(LaporanModel.fromMap(row, items: items));
    }

    return hasil;
  }

  Future<int> deleteLaporan(int id) async {
    final db = await database;
    await db
        .delete('detail_transaksi', where: 'transaksi_id = ?', whereArgs: [id]);
    return await db.delete('transaksi', where: 'id = ?', whereArgs: [id]);
  }

  // ==================== QUERY KATEGORI DINAMIS ====================
  Future<List<KategoriModel>> getAllKategori() async {
    final db = await database;
    final res = await db.query('kategori', orderBy: 'nama ASC');
    return res.map((e) => KategoriModel.fromMap(e)).toList();
  }

  Future<int> insertKategori(String nama) async {
    final db = await database;
    return await db.insert(
      'kategori',
      {'nama': nama.trim()},
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  Future<int> deleteKategori(int id) async {
    final db = await database;
    return await db.delete('kategori', where: 'id = ?', whereArgs: [id]);
  }

  // ==================== QUERY PENGATURAN TOKO ====================
  Future<TokoModel> getPengaturanToko() async {
    final db = await database;
    final res = await db.query('pengaturan_toko', where: 'id = 1');
    if (res.isNotEmpty) {
      return TokoModel.fromMap(res.first);
    }
    return TokoModel(
      namaUsaha: 'Usaha Maju Bersama',
      jenisUsaha: 'Campuran (Produk & Jasa)',
    );
  }

  Future<int> updatePengaturanToko(TokoModel toko) async {
    final db = await database;
    return await db.update(
      'pengaturan_toko',
      {
        'nama_usaha': toko.namaUsaha.trim(),
        'jenis_usaha': toko.jenisUsaha,
        'alamat': toko.alamat.trim(),
        'telepon': toko.telepon.trim(),
        'logo_path': toko.logoPath,
        'fitur_jasa_aktif': toko.fiturJasaAktif ? 1 : 0,
      },
      where: 'id = 1',
    );
  }
}