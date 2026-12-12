import 'dart:io';
import 'package:material_ui/material_ui.dart';
import 'kasir_theme.dart';

class KasirItemAvatar extends StatelessWidget {
  final String? pathGambar;
  final double radius;
  final bool isJasa;

  const KasirItemAvatar({
    super.key,
    required this.pathGambar,
    this.radius = 34,
    this.isJasa = false,
  });

  @override
  Widget build(BuildContext context) {
    if (isJasa) {
      return CircleAvatar(
        radius: radius,
        backgroundColor: KasirTheme.iceSoft,
        child: Icon(
          Icons.build_circle_rounded,
          size: radius * 1.1,
          color: KasirTheme.navyPrimary,
        ),
      );
    }

    if (pathGambar != null && pathGambar!.isNotEmpty) {
      if (pathGambar!.startsWith('http://') ||
          pathGambar!.startsWith('https://')) {
        return CircleAvatar(
          radius: radius,
          backgroundColor: KasirTheme.iceBgLight,
          backgroundImage: NetworkImage(pathGambar!),
          onBackgroundImageError: (_, _) {},
        );
      }

      if (File(pathGambar!).existsSync()) {
        return CircleAvatar(
          radius: radius,
          backgroundColor: KasirTheme.iceBgLight,
          backgroundImage: FileImage(File(pathGambar!)),
        );
      }
    }

    return CircleAvatar(
      radius: radius,
      backgroundColor: KasirTheme.iceBgLight,
      child: Icon(
        Icons.inventory_2_outlined,
        size: radius * 0.9,
        color: KasirTheme.navyPrimary,
      ),
    );
  }
}

class KasirItemCard extends StatelessWidget {
  final String nama;
  final String subInfo;
  final int harga;
  final bool isSelected;
  final bool isHabis;
  final Widget avatar;
  final VoidCallback onTap;

  const KasirItemCard({
    super.key,
    required this.nama,
    required this.subInfo,
    required this.harga,
    required this.isSelected,
    required this.isHabis,
    required this.avatar,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: isHabis ? null : onTap,
      borderRadius: BorderRadius.circular(18),
      child: Stack(
        alignment: Alignment.topCenter,
        children: [
          Container(
            margin: const EdgeInsets.only(top: 28),
            padding: const EdgeInsets.fromLTRB(12, 42, 12, 12),
            decoration: BoxDecoration(
              color: isHabis
                  ? const Color(0xFFF1F5F9)
                  : (isSelected ? KasirTheme.orangeAccent : Colors.white),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: isHabis
                    ? Colors.transparent
                    : (isSelected
                        ? KasirTheme.orangeAccent
                        : KasirTheme.iceSoft),
                width: 1.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: (isSelected
                          ? KasirTheme.orangeAccent
                          : KasirTheme.navyPrimary)
                      .withValues(alpha: isSelected ? 0.22 : 0.05),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  children: [
                    Text(
                      nama,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        height: 1.25,
                        color: isHabis
                            ? const Color(0xFF94A3B8)
                            : (isSelected
                                ? Colors.white
                                : KasirTheme.textDark),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      subInfo,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 10.5,
                        color: isHabis
                            ? const Color(0xFFEF4444)
                            : (isSelected
                                ? Colors.white.withValues(alpha: 0.9)
                                : KasirTheme.textMuted),
                      ),
                    ),
                  ],
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        KasirTheme.formatRupiah(harga),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: isHabis
                              ? const Color(0xFF94A3B8)
                              : (isSelected
                                  ? Colors.white
                                  : KasirTheme.navyPrimary),
                        ),
                      ),
                    ),
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: isHabis
                            ? const Color(0xFFCBD5E1)
                            : (isSelected
                                ? Colors.white
                                : KasirTheme.orangeAccent),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.add_rounded,
                        size: 18,
                        color: isHabis
                            ? Colors.white
                            : (isSelected
                                ? KasirTheme.orangeAccent
                                : Colors.white),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: KasirTheme.navyDark.withValues(alpha: 0.12),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: avatar,
          ),
        ],
      ),
    );
  }
}