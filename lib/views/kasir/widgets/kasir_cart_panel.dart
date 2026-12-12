import 'package:material_ui/material_ui.dart';
import '../../../controllers/kasir_controller.dart';
import 'kasir_item_card.dart';
import 'kasir_theme.dart';

class KasirCartPanel extends StatelessWidget {
  final List<CartItemModel> keranjang;
  final int subtotalKeranjang;
  final int totalQtyKeranjang;
  final bool isBottomSheet;
  final VoidCallback onClearCart;
  final void Function(int index) onDecrementItem;
  final void Function(int index) onIncrementItem;
  final void Function(CartItemModel item) onEditTarifCustom;
  final VoidCallback onCheckoutPressed;

  const KasirCartPanel({
    super.key,
    required this.keranjang,
    required this.subtotalKeranjang,
    required this.totalQtyKeranjang,
    this.isBottomSheet = false,
    required this.onClearCart,
    required this.onDecrementItem,
    required this.onIncrementItem,
    required this.onEditTarifCustom,
    required this.onCheckoutPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: isBottomSheet
            ? const BorderRadius.vertical(top: Radius.circular(24))
            : const BorderRadius.horizontal(left: Radius.circular(26)),
        boxShadow: isBottomSheet
            ? null
            : [
                BoxShadow(
                  color: KasirTheme.navyPrimary.withValues(alpha: 0.06),
                  blurRadius: 16,
                  offset: const Offset(-4, 0),
                ),
              ],
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (isBottomSheet)
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color: const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Text(
                    'Keranjang',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: KasirTheme.textDark,
                    ),
                  ),
                  if (totalQtyKeranjang > 0) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: KasirTheme.orangeAccent,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '$totalQtyKeranjang',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              if (keranjang.isNotEmpty)
                IconButton(
                  tooltip: 'Kosongkan Keranjang',
                  onPressed: onClearCart,
                  icon: const Icon(Icons.delete_sweep_outlined,
                      size: 21, color: Color(0xFFDC2626)),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: keranjang.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 60,
                          height: 60,
                          decoration: const BoxDecoration(
                            color: KasirTheme.iceBgLight,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.shopping_basket_outlined,
                            size: 28,
                            color: KasirTheme.navyPrimary,
                          ),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Keranjang Masih Kosong',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF334155),
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Pilih produk atau jasa untuk mulai transaksi.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12,
                            color: Color(0xFF94A3B8),
                          ),
                        ),
                      ],
                    ),
                  )
                : ListView.separated(
                    itemCount: keranjang.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final item = keranjang[index];
                      return Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(
                          color: KasirTheme.iceBgLight.withValues(alpha: 0.65),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: KasirTheme.iceSoft),
                        ),
                        child: Row(
                          children: [
                            KasirItemAvatar(
                              pathGambar: item.gambar,
                              radius: 20,
                              isJasa: item.tipeItem == 'jasa',
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${item.qty} × ${item.namaItem}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.bold,
                                      color: KasirTheme.textDark,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Row(
                                    children: [
                                      InkWell(
                                        onTap: () => onDecrementItem(index),
                                        child: Container(
                                          width: 28,
                                          height: 28,
                                          decoration: BoxDecoration(
                                            color: Colors.white,
                                            borderRadius:
                                                BorderRadius.circular(7),
                                            border: Border.all(
                                                color: const Color(0xFFCBD5E1)),
                                          ),
                                          child:
                                              const Icon(Icons.remove, size: 15),
                                        ),
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 10),
                                        child: Text(
                                          '${item.qty}',
                                          style: const TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.bold),
                                        ),
                                      ),
                                      InkWell(
                                        onTap: () => onIncrementItem(index),
                                        child: Container(
                                          width: 28,
                                          height: 28,
                                          decoration: BoxDecoration(
                                            color: KasirTheme.orangeAccent,
                                            borderRadius:
                                                BorderRadius.circular(7),
                                          ),
                                          child: const Icon(Icons.add,
                                              size: 15, color: Colors.white),
                                        ),
                                      ),
                                      if (item.hargaFleksibel) ...[
                                        const SizedBox(width: 8),
                                        InkWell(
                                          onTap: () =>
                                              onEditTarifCustom(item),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 7, vertical: 4),
                                            decoration: BoxDecoration(
                                              color: KasirTheme.orangeSoft,
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                              border: Border.all(
                                                  color:
                                                      KasirTheme.orangeBorder),
                                            ),
                                            child: const Text(
                                              'Ubah Tarif',
                                              style: TextStyle(
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.bold,
                                                color: KasirTheme.orangeAccent,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              KasirTheme.formatRupiah(item.subtotal),
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.bold,
                                color: KasirTheme.navyPrimary,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: KasirTheme.iceBgLight,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: KasirTheme.iceBorder, width: 1.2),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Subtotal',
                        style: TextStyle(
                            fontSize: 12.5, color: Color(0xFF475569))),
                    Text(
                      KasirTheme.formatRupiah(subtotalKeranjang),
                      style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: KasirTheme.textDark),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Jumlah Item',
                        style: TextStyle(
                            fontSize: 12.5, color: Color(0xFF475569))),
                    Text(
                      '$totalQtyKeranjang item',
                      style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: KasirTheme.navyPrimary),
                    ),
                  ],
                ),
                const Divider(height: 16, color: KasirTheme.iceBorder),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Total',
                      style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: KasirTheme.textDark),
                    ),
                    Text(
                      KasirTheme.formatRupiah(subtotalKeranjang),
                      style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: KasirTheme.orangeAccent),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 50,
            child: ElevatedButton(
              onPressed: keranjang.isEmpty ? null : onCheckoutPressed,
              style: ElevatedButton.styleFrom(
                backgroundColor: KasirTheme.orangeAccent,
                disabledBackgroundColor: const Color(0xFFCBD5E1),
                foregroundColor: Colors.white,
                elevation: 2,
                shadowColor: KasirTheme.orangeAccent.withValues(alpha: 0.35),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
              ),
              child: const Text(
                'Bayar / Checkout',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
    );
  }
}