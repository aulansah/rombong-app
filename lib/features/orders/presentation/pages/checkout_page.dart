import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/currency.dart';
import '../../../../core/widgets/form_widgets.dart';
import '../../../address/domain/entities/address.dart';
import '../../../address/presentation/controllers/address_controllers.dart';
import '../../../address/presentation/pages/address_list_page.dart';
import '../../../cart/presentation/controllers/cart_controller.dart';
import '../../../catalog/presentation/controllers/catalog_queries.dart';
import '../../../catalog/presentation/widgets/catalog_widgets.dart';
import '../controllers/order_controllers.dart';

/// One row on the checkout screen, from the cart or from "Beli sekarang".
class _Line {
  const _Line({required this.name, required this.unitPrice, required this.quantity, required this.available});
  final String name;
  final int unitPrice;
  final int quantity;
  final bool available;

  int get subtotal => unitPrice * quantity;
}

/// Review the items, pick the delivery address, see the shipping fee, and
/// place the order. With [buyNowProductId] it orders that one product and
/// leaves the cart alone; otherwise it checks out the cart.
///
/// Prices shown are the current ones; the backend snapshots them (and the
/// address) into the order and computes the fee itself.
class CheckoutPage extends ConsumerWidget {
  const CheckoutPage({super.key, this.buyNowProductId, this.buyNowQuantity = 1});

  final String? buyNowProductId;
  final int buyNowQuantity;

  Future<void> _place(BuildContext context, WidgetRef ref, Address address) async {
    final notifier = ref.read(checkoutControllerProvider.notifier);
    final productId = buyNowProductId;
    final order = productId == null
        ? await notifier.placeOrder(addressId: address.id)
        : await notifier.buyNow(productId, buyNowQuantity, addressId: address.id);
    if (order == null || !context.mounted) return;

    // Stock just went down; show the new number if the buyer goes back.
    if (productId != null) ref.invalidate(productDetailProvider(productId));
    // Back from payment goes to the order, then the catalog.
    context.go('/home');
    context.push('/orders/${order.id}');
    context.push('/orders/${order.id}/pay');
  }

  AsyncValue<List<_Line>> _lines(WidgetRef ref) {
    final productId = buyNowProductId;
    if (productId == null) {
      return ref.watch(cartControllerProvider).whenData((cart) => [
            for (final i in cart.items)
              _Line(name: i.productName, unitPrice: i.unitPrice, quantity: i.quantity, available: i.available),
          ]);
    }
    return ref.watch(productDetailProvider(productId)).whenData((p) => [
          _Line(name: p.name, unitPrice: p.price, quantity: buyNowQuantity, available: p.stock >= buyNowQuantity),
        ]);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lines = _lines(ref);
    final checkout = ref.watch(checkoutControllerProvider);
    final addresses = ref.watch(addressListControllerProvider);
    final address = ref.watch(checkoutAddressProvider);
    final quote = address == null ? null : ref.watch(shippingQuoteProvider(address.id));

    final items = lines.value ?? const <_Line>[];
    final subtotal = items.fold(0, (sum, l) => sum + l.subtotal);
    final fee = quote?.value?.fee;
    final allAvailable = items.every((l) => l.available);
    final canPlace = items.isNotEmpty && allAvailable && address != null && fee != null && !checkout.isLoading;

    return Scaffold(
      appBar: AppBar(title: Text(buyNowProductId == null ? 'Checkout' : 'Beli sekarang')),
      body: switch (lines) {
        AsyncValue(:final value?) when value.isEmpty => StateView(
            icon: Icons.shopping_cart_outlined,
            title: 'Keranjang kosong',
            message: 'Tambahkan produk dulu sebelum checkout.',
            actionLabel: 'Lihat katalog',
            onAction: () => context.go('/home'),
          ),
        AsyncValue(:final value?) => ListView(
            padding: const EdgeInsets.all(AppSizes.space16),
            children: [
              if (checkout.error case final error?) ...[
                ErrorBanner.fromError(error),
                const SizedBox(height: AppSizes.space12),
              ],
              const Text('Alamat pengiriman', style: AppTextStyles.titleSmall),
              const SizedBox(height: AppSizes.space8),
              _AddressSection(addresses: addresses, address: address, quote: quote),
              const SizedBox(height: AppSizes.space24),
              const Text('Produk', style: AppTextStyles.titleSmall),
              const SizedBox(height: AppSizes.space8),
              _Summary(lines: value, subtotal: subtotal, fee: fee),
              if (!allAvailable) ...[
                const SizedBox(height: AppSizes.space12),
                Text(
                  buyNowProductId == null
                      ? 'Stok beberapa produk berubah. Sesuaikan keranjang dulu.'
                      : 'Stok tidak cukup untuk jumlah ini.',
                  style: AppTextStyles.body.copyWith(color: AppColors.error),
                ),
              ],
              const SizedBox(height: AppSizes.space16),
              Text(
                'Harga, stok dan alamat dikunci saat pesanan dibuat. Kamu pilih metode bayar setelah ini.',
                style: AppTextStyles.caption.copyWith(color: AppColors.textMuted),
              ),
            ],
          ),
        AsyncError(:final error) => StateView.error(error, onRetry: () {
            final id = buyNowProductId;
            if (id == null) {
              ref.invalidate(cartControllerProvider);
            } else {
              ref.invalidate(productDetailProvider(id));
            }
          }),
        _ => const Center(child: CircularProgressIndicator()),
      },
      bottomNavigationBar: items.isEmpty
          ? null
          : SafeArea(
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                decoration: const BoxDecoration(
                  color: AppColors.surface,
                  border: Border(top: BorderSide(color: AppColors.border)),
                ),
                child: PrimaryButton(
                  label: fee == null ? 'Buat pesanan' : 'Buat pesanan · ${formatRupiah(subtotal + fee)}',
                  loading: checkout.isLoading,
                  onPressed: canPlace && address != null ? () => _place(context, ref, address) : null,
                ),
              ),
            ),
    );
  }
}

class _AddressSection extends ConsumerWidget {
  const _AddressSection({required this.addresses, required this.address, required this.quote});
  final AsyncValue<List<Address>> addresses;
  final Address? address;
  final AsyncValue<ShippingQuote>? quote;

  Future<void> _choose(BuildContext context, WidgetRef ref, List<Address> list) async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.75),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            children: [
              Row(
                children: [
                  const Expanded(child: Text('Pilih alamat', style: AppTextStyles.title)),
                  TextButton(
                    onPressed: () {
                      Navigator.pop(context);
                      context.push('/addresses');
                    },
                    child: const Text('Kelola'),
                  ),
                ],
              ),
              const SizedBox(height: AppSizes.space8),
              for (final a in list) ...[
                InkWell(
                  borderRadius: BorderRadius.circular(AppSizes.radius12),
                  onTap: () => Navigator.pop(context, a.id),
                  child: AddressCard(address: a, selected: a.id == address?.id),
                ),
                const SizedBox(height: AppSizes.space8),
              ],
            ],
          ),
        ),
      ),
    );
    if (picked != null) ref.read(checkoutAddressSelectionProvider.notifier).select(picked);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final muted = AppTextStyles.caption.copyWith(color: AppColors.textMuted);
    final current = address;

    if (addresses case AsyncError(:final error)) {
      return ErrorBanner.fromError(error);
    }
    if (!addresses.hasValue) {
      return const Padding(padding: EdgeInsets.all(16), child: LinearProgressIndicator());
    }
    if (current == null) {
      return OutlinedButton.icon(
        style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
        onPressed: () => context.push('/addresses/new'),
        icon: const Icon(Icons.add_location_alt_outlined),
        label: const Text('Tambah alamat pengiriman'),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(AppSizes.radius12),
          onTap: () => _choose(context, ref, addresses.value!),
          child: Stack(
            children: [
              AddressCard(address: current),
              const Positioned(
                right: 12,
                top: 12,
                child: Text('Ganti', style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600)),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSizes.space8),
        switch (quote) {
          AsyncValue(:final value?) => Text('${value.distanceKm.toStringAsFixed(1)} km dari toko', style: muted),
          AsyncError(:final error) => Text(
              isOutOfRange(error)
                  ? 'Alamat ini di luar jangkauan pengiriman. Pilih alamat lain.'
                  : 'Ongkir belum bisa dihitung. Tarik ke bawah atau coba lagi.',
              style: AppTextStyles.caption.copyWith(color: AppColors.error),
            ),
          _ => Text('Menghitung ongkir…', style: muted),
        },
      ],
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.lines, required this.subtotal, required this.fee});
  final List<_Line> lines;
  final int subtotal;
  final int? fee;

  @override
  Widget build(BuildContext context) {
    final muted = AppTextStyles.caption.copyWith(color: AppColors.textMuted);
    Widget row(String label, String value, {bool strong = false}) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Row(
            children: [
              Text(label, style: strong ? AppTextStyles.bodyMedium : AppTextStyles.body),
              const Spacer(),
              Text(value, style: strong ? AppTextStyles.priceLarge : AppTextStyles.body),
            ],
          ),
        );

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppSizes.radius12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          for (final l in lines)
            ListTile(
              title: Text(l.name, style: AppTextStyles.bodyMedium, maxLines: 2, overflow: TextOverflow.ellipsis),
              subtitle: Text(
                l.available ? '${l.quantity} × ${formatRupiah(l.unitPrice)}' : 'Stok tidak mencukupi',
                style: l.available ? muted : AppTextStyles.caption.copyWith(color: AppColors.error),
              ),
              trailing: Text(formatRupiah(l.subtotal), style: AppTextStyles.bodyMedium),
            ),
          const Divider(height: 1, color: AppColors.border),
          const SizedBox(height: 8),
          row('Subtotal', formatRupiah(subtotal)),
          row('Ongkir', fee == null ? '–' : formatRupiah(fee!)),
          const SizedBox(height: 4),
          row('Total', fee == null ? '–' : formatRupiah(subtotal + fee!), strong: true),
          const SizedBox(height: 12),
        ],
      ),
    );
  }
}
