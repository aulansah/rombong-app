import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../catalog/presentation/widgets/catalog_widgets.dart';
import '../../domain/entities/address.dart';
import '../controllers/address_controllers.dart';

/// The buyer's saved addresses (max 10).
class AddressListPage extends ConsumerWidget {
  const AddressListPage({super.key});

  static const maxAddresses = 10;

  void _snack(BuildContext context, String message) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));

  Future<void> _delete(BuildContext context, WidgetRef ref, Address a) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus alamat?'),
        content: Text('"${a.label}" akan dihapus. Pesanan lama tetap menyimpan alamat pengirimannya.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Hapus')),
        ],
      ),
    );
    if (ok != true) return;
    final failure = await ref.read(addressListControllerProvider.notifier).delete(a.id);
    if (context.mounted) _snack(context, failure?.message ?? 'Alamat dihapus');
  }

  Future<void> _setDefault(BuildContext context, WidgetRef ref, Address a) async {
    final failure = await ref.read(addressListControllerProvider.notifier).setDefault(a.id);
    if (context.mounted) _snack(context, failure?.message ?? '${a.label} jadi alamat utama');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final addresses = ref.watch(addressListControllerProvider);
    final count = addresses.value?.length ?? 0;

    return Scaffold(
      appBar: AppBar(title: const Text('Alamat saya')),
      floatingActionButton: count >= maxAddresses || !addresses.hasValue
          ? null
          : FloatingActionButton.extended(
              onPressed: () => context.push('/addresses/new'),
              icon: const Icon(Icons.add_location_alt_outlined),
              label: const Text('Tambah alamat'),
            ),
      body: switch (addresses) {
        AsyncValue(:final value?) when value.isEmpty => StateView(
            icon: Icons.location_off_outlined,
            title: 'Belum ada alamat',
            message: 'Tambahkan alamat supaya ongkir bisa dihitung saat checkout.',
            actionLabel: 'Tambah alamat',
            onAction: () => context.push('/addresses/new'),
          ),
        AsyncValue(:final value?) => RefreshIndicator(
            onRefresh: () => ref.refresh(addressListControllerProvider.future),
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
              itemCount: value.length,
              separatorBuilder: (_, _) => const SizedBox(height: AppSizes.space12),
              itemBuilder: (context, i) => AddressCard(
                address: value[i],
                onEdit: () => context.push('/addresses/${value[i].id}'),
                onDelete: () => _delete(context, ref, value[i]),
                onSetDefault: value[i].isDefault ? null : () => _setDefault(context, ref, value[i]),
              ),
            ),
          ),
        AsyncError(:final error) =>
          StateView.error(error, onRetry: () => ref.invalidate(addressListControllerProvider)),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

class AddressCard extends StatelessWidget {
  const AddressCard({super.key, required this.address, this.onEdit, this.onDelete, this.onSetDefault, this.selected});

  final Address address;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final VoidCallback? onSetDefault;

  /// Non-null in a picker: shows the radio state.
  final bool? selected;

  @override
  Widget build(BuildContext context) {
    final muted = AppTextStyles.caption.copyWith(color: AppColors.textMuted);
    final isSelected = selected ?? false;
    return Container(
      padding: const EdgeInsets.all(AppSizes.space16),
      decoration: BoxDecoration(
        color: isSelected ? const Color(0xFFFFFAF6) : AppColors.surface,
        borderRadius: BorderRadius.circular(AppSizes.radius12),
        border: Border.all(color: isSelected ? AppColors.primary : AppColors.border, width: isSelected ? 1.5 : 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (selected != null) ...[
                Icon(isSelected ? Icons.radio_button_checked : Icons.radio_button_off,
                    size: 20, color: isSelected ? AppColors.primary : AppColors.textMuted),
                const SizedBox(width: AppSizes.space8),
              ],
              Text(address.label, style: AppTextStyles.titleSmall),
              if (address.isDefault) ...[
                const SizedBox(width: AppSizes.space8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppColors.primaryContainer,
                    borderRadius: BorderRadius.circular(AppSizes.radiusFull),
                  ),
                  child: Text('Utama', style: AppTextStyles.caption.copyWith(color: AppColors.onPrimaryContainer)),
                ),
              ],
            ],
          ),
          const SizedBox(height: AppSizes.space4),
          Text('${address.recipientName} · ${address.phone}', style: AppTextStyles.body),
          Text(address.fullText, style: muted),
          if (onEdit != null || onDelete != null || onSetDefault != null) ...[
            const SizedBox(height: AppSizes.space8),
            Wrap(
              spacing: AppSizes.space8,
              children: [
                if (onSetDefault != null) TextButton(onPressed: onSetDefault, child: const Text('Jadikan utama')),
                if (onEdit != null) TextButton(onPressed: onEdit, child: const Text('Ubah')),
                if (onDelete != null)
                  TextButton(
                    style: TextButton.styleFrom(foregroundColor: AppColors.error),
                    onPressed: onDelete,
                    child: const Text('Hapus'),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
