import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/currency.dart';
import '../../../../core/utils/date_format.dart';
import '../../../../core/widgets/form_widgets.dart';
import '../../../address/domain/entities/address.dart';
import '../../../address/presentation/widgets/osm_map.dart';
import '../../../admin/admin_providers.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../catalog/presentation/widgets/catalog_widgets.dart';
import '../../domain/entities/order.dart';
import '../controllers/order_controllers.dart';
import '../widgets/order_widgets.dart';

class OrderDetailPage extends ConsumerStatefulWidget {
  const OrderDetailPage({super.key, required this.orderId});
  final String orderId;

  @override
  ConsumerState<OrderDetailPage> createState() => _OrderDetailPageState();
}

class _OrderDetailPageState extends ConsumerState<OrderDetailPage> {
  bool _cancelling = false;
  bool _advancing = false;
  bool _confirming = false;

  void _snack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  /// Seller: next fulfilment step. Shipping asks for the tracking number.
  Future<void> _advance(Order order) async {
    String? resi;
    if (order.status.nextForAdmin == OrderStatus.shipped) {
      resi = await showDialog<String>(context: context, builder: (_) => const _TrackingDialog());
      if (resi == null || !mounted) return;
    }
    setState(() => _advancing = true);
    final failure = await ref.read(adminActionsProvider).advanceOrder(order, trackingNumber: resi);
    if (!mounted) return;
    setState(() => _advancing = false);
    _snack(failure?.message ?? 'Status diperbarui');
  }

  /// Buyer: the package arrived.
  Future<void> _confirmReceived() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Pesanan sudah diterima?'),
        content: const Text('Pastikan barang sudah sampai dan sesuai. Pesanan akan ditandai selesai.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Belum')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Sudah diterima')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _confirming = true);
    final failure = await ref.read(orderDetailControllerProvider(widget.orderId).notifier).confirmReceived();
    if (!mounted) return;
    setState(() => _confirming = false);
    _snack(failure?.message ?? 'Terima kasih, pesanan selesai');
  }

  Future<void> _cancel() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Batalkan pesanan?'),
        content: const Text('Stok produk akan dikembalikan dan pesanan tidak bisa dibayar lagi.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Tidak')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Batalkan')),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    setState(() => _cancelling = true);
    final failure = await ref.read(orderDetailControllerProvider(widget.orderId).notifier).cancel();
    if (!mounted) return;
    setState(() => _cancelling = false);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(failure?.message ?? 'Pesanan dibatalkan')));
  }

  @override
  Widget build(BuildContext context) {
    final provider = orderDetailControllerProvider(widget.orderId);
    final order = ref.watch(provider);
    final isAdmin = ref.watch(authControllerProvider.select((a) => a.value?.isAdmin ?? false));

    return Scaffold(
      appBar: AppBar(title: const Text('Detail pesanan')),
      body: switch (order) {
        AsyncValue(:final value?) => RefreshIndicator(
            onRefresh: () => ref.refresh(provider.future),
            child: _Body(order: value),
          ),
        AsyncError(:final error) => StateView.error(error, onRetry: () => ref.invalidate(provider)),
        _ => const Center(child: CircularProgressIndicator()),
      },
      bottomNavigationBar: switch (order.value) {
        // Admin: move a paid order through fulfilment.
        final value? when isAdmin && value.status.nextForAdmin != null => SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: PrimaryButton(
                label: 'Ubah status ke "${value.status.nextForAdmin!.label}"',
                loading: _advancing,
                onPressed: () => _advance(value),
              ),
            ),
          ),
        // Buyer: confirm the shipped order arrived.
        final value? when !isAdmin && value.status.canConfirmReceipt => SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: PrimaryButton(
                label: 'Pesanan sudah diterima',
                loading: _confirming,
                onPressed: _confirmReceived,
              ),
            ),
          ),
        final value? when value.status.canPay => SafeArea(
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              decoration: const BoxDecoration(
                color: AppColors.surface,
                border: Border(top: BorderSide(color: AppColors.border)),
              ),
              child: Row(
                children: [
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 52),
                      foregroundColor: AppColors.error,
                      side: const BorderSide(color: AppColors.border),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppSizes.radius12)),
                    ),
                    onPressed: _cancelling ? null : _cancel,
                    child: _cancelling
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Text('Batalkan'),
                  ),
                  const SizedBox(width: AppSizes.space12),
                  Expanded(
                    child: FilledButton(
                      onPressed: _cancelling ? null : () => context.push('/orders/${widget.orderId}/pay'),
                      child: Text('Bayar ${formatRupiah(value.totalAmount)}'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        _ => null,
      },
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.order});
  final Order order;

  @override
  Widget build(BuildContext context) {
    final muted = AppTextStyles.caption.copyWith(color: AppColors.textMuted);
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(AppSizes.space16),
      children: [
        Row(
          children: [
            Expanded(child: Text(order.orderNumber, style: AppTextStyles.title)),
            OrderStatusChip(status: order.status),
          ],
        ),
        const SizedBox(height: AppSizes.space4),
        Text(formatDateTime(order.createdAt), style: muted),
        const SizedBox(height: AppSizes.space24),
        OrderTimeline(status: order.status),
        if (order.trackingNumber != null) ...[
          const SizedBox(height: AppSizes.space16),
          _ShippingCard(order: order),
        ],
        if (order.shipping case final shipping?) ...[
          const SizedBox(height: AppSizes.space24),
          const Text('Dikirim ke', style: AppTextStyles.titleSmall),
          const SizedBox(height: AppSizes.space8),
          _DeliveryCard(shipping: shipping),
        ],
        const SizedBox(height: AppSizes.space24),
        const Text('Produk', style: AppTextStyles.titleSmall),
        const SizedBox(height: AppSizes.space8),
        Container(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppSizes.radius12),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            children: [
              for (final item in order.items)
                ListTile(
                  title: Text(item.productName, style: AppTextStyles.bodyMedium),
                  // Snapshot price: what the customer agreed to pay, even if
                  // the product price changed later.
                  subtitle: Text('${item.quantity} × ${formatRupiah(item.unitPrice)}', style: muted),
                  trailing: Text(formatRupiah(item.subtotal), style: AppTextStyles.bodyMedium),
                ),
              const Divider(height: 1, color: AppColors.border),
              if (order.shippingFee > 0) ...[
                const SizedBox(height: AppSizes.space8),
                _AmountRow(label: 'Subtotal', amount: order.subtotal),
                _AmountRow(label: 'Ongkir', amount: order.shippingFee),
              ],
              Padding(
                padding: const EdgeInsets.all(AppSizes.space16),
                child: Row(
                  children: [
                    const Text('Total', style: AppTextStyles.body),
                    const Spacer(),
                    Text(formatRupiah(order.totalAmount), style: AppTextStyles.priceLarge),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (order.status == OrderStatus.pending) ...[
          const SizedBox(height: AppSizes.space12),
          Text('Selesaikan pembayaran agar pesanan diproses.', style: muted),
        ],
      ],
    );
  }
}

class _AmountRow extends StatelessWidget {
  const _AmountRow({required this.label, required this.amount});
  final String label;
  final int amount;

  @override
  Widget build(BuildContext context) {
    final muted = AppTextStyles.body.copyWith(color: AppColors.textMuted);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSizes.space16, vertical: 2),
      child: Row(children: [Text(label, style: muted), const Spacer(), Text(formatRupiah(amount), style: muted)]),
    );
  }
}

/// The address copied into the order at checkout, with the route on a map.
class _DeliveryCard extends StatelessWidget {
  const _DeliveryCard({required this.shipping});
  final OrderShipping shipping;

  @override
  Widget build(BuildContext context) {
    final muted = AppTextStyles.caption.copyWith(color: AppColors.textMuted);
    final distance = shipping.distanceKm;
    return Container(
      padding: const EdgeInsets.all(AppSizes.space16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppSizes.radius12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('${shipping.recipientName} · ${shipping.phone}', style: AppTextStyles.bodyMedium),
          const SizedBox(height: 2),
          Text(shipping.address, style: muted),
          if (shipping.hasPoint) ...[
            const SizedBox(height: AppSizes.space12),
            OsmMap(point: GeoPoint(shipping.latitude!, shipping.longitude!), height: 180),
          ],
          if (distance != null) ...[
            const SizedBox(height: AppSizes.space8),
            Text('${distance.toStringAsFixed(1)} km dari toko', style: muted),
          ],
        ],
      ),
    );
  }
}

/// Tracking number and dates once the seller shipped the order.
class _ShippingCard extends StatelessWidget {
  const _ShippingCard({required this.order});
  final Order order;

  @override
  Widget build(BuildContext context) {
    final muted = AppTextStyles.caption.copyWith(color: AppColors.textMuted);
    return Container(
      padding: const EdgeInsets.all(AppSizes.space16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppSizes.radius12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          const Icon(Icons.local_shipping_outlined, color: AppColors.primary),
          const SizedBox(width: AppSizes.space12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Nomor resi', style: muted),
                const SizedBox(height: 2),
                SelectableText(order.trackingNumber!, style: AppTextStyles.bodyMedium),
                if (order.shippedAt != null) Text('Dikirim ${formatDateTime(order.shippedAt!)}', style: muted),
                if (order.completedAt != null) Text('Diterima ${formatDateTime(order.completedAt!)}', style: muted),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Asks the seller for the courier's tracking number before shipping.
class _TrackingDialog extends StatefulWidget {
  const _TrackingDialog();

  @override
  State<_TrackingDialog> createState() => _TrackingDialogState();
}

class _TrackingDialogState extends State<_TrackingDialog> {
  final _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final value = _controller.text.trim();
    if (value.length < 4) {
      setState(() => _error = 'Minimal 4 karakter');
      return;
    }
    Navigator.pop(context, value);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Kirim pesanan'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        textCapitalization: TextCapitalization.characters,
        decoration: InputDecoration(labelText: 'Nomor resi', hintText: 'Contoh: JNE0123456789', errorText: _error),
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Batal')),
        TextButton(onPressed: _submit, child: const Text('Kirim')),
      ],
    );
  }
}
