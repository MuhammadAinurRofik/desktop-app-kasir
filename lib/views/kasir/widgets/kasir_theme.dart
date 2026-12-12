import 'package:material_ui/material_ui.dart';

class KasirTheme {
  // Palet Utama TokuPOS (Deep Navy, Vibrant Orange & Soft Ice Blue)
  static const Color navyPrimary = Color(0xFF0B4B6C);
  static const Color navyDark = Color(0xFF073248);
  static const Color orangeAccent = Color(0xFFF26E11);
  static const Color orangeSoft = Color(0xFFFFF7ED);
  static const Color orangeBorder = Color(0xFFFED7AA);
  static const Color iceBgLight = Color(0xFFEEF7FC);
  static const Color iceSoft = Color(0xFFE0F2FE);
  static const Color iceBorder = Color(0xFFBAE6FD);
  static const Color textDark = Color(0xFF0F172A);
  static const Color textMuted = Color(0xFF64748B);
  static const Color checkoutGreen = Color(0xFF16A34A);

  static const List<String> _namaBulanSingkat = [
    'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
    'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'
  ];

  static String formatRupiah(int angka) {
    final negatif = angka < 0;
    final str = angka.abs().toString();
    final buffer = StringBuffer();
    for (int i = 0; i < str.length; i++) {
      if (i > 0 && (str.length - i) % 3 == 0) buffer.write('.');
      buffer.write(str[i]);
    }
    return '${negatif ? '-' : ''}Rp $buffer';
  }

  static String formatTanggalJam(DateTime dt) {
    final bln = _namaBulanSingkat[dt.month - 1];
    final jam = dt.hour.toString().padLeft(2, '0');
    final mnt = dt.minute.toString().padLeft(2, '0');
    return '${dt.day} $bln ${dt.year} • $jam:$mnt WIB';
  }
}