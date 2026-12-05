import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/failure.dart';
import '../../../../core/result.dart';
import '../../../../core/usecase.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../address_providers.dart';
import '../../domain/entities/address.dart';
import '../../domain/usecases/address_usecases.dart';

/// The signed-in buyer's addresses, default first.
///
/// Every change reloads the list from the server: setting a default or
/// deleting one changes other rows too, and the list is short (max 10).
class AddressListController extends AsyncNotifier<List<Address>> {
  @override
  Future<List<Address>> build() async {
    // Another user must never see these addresses.
    ref.watch(authControllerProvider.select((auth) => auth.value?.id));
    return _fetch();
  }

  Future<List<Address>> _fetch() async => switch (await ref.read(getAddressesUseCaseProvider)(const NoParams())) {
        Ok(:final value) => value,
        Err(:final failure) => throw failure,
      };

  /// Creates ([id] null) or updates an address. On success the list is
  /// reloaded before the result is returned.
  Future<Result<Address>> save(AddressDraft draft, {String? id}) async {
    final result = await ref.read(saveAddressUseCaseProvider)(SaveAddressParams(id: id, draft: draft));
    if (result is Ok<Address>) await _reload();
    return result;
  }

  Future<Failure?> delete(String id) => _run(ref.read(deleteAddressUseCaseProvider)(id));

  Future<Failure?> setDefault(String id) => _run(ref.read(setDefaultAddressUseCaseProvider)(id));

  Future<Failure?> _run(Future<Result<Object?>> action) async {
    final result = await action;
    if (!ref.mounted) return null;
    switch (result) {
      case Ok():
        await _reload();
        return null;
      case Err(:final failure):
        return failure;
    }
  }

  Future<void> _reload() async {
    final result = await ref.read(getAddressesUseCaseProvider)(const NoParams());
    if (!ref.mounted) return;
    if (result case Ok(:final value)) state = AsyncData(value);
  }
}

final addressListControllerProvider =
    AsyncNotifierProvider<AddressListController, List<Address>>(AddressListController.new);

/// The address picked on the checkout screen. Null means "use the default".
class CheckoutAddressSelection extends Notifier<String?> {
  @override
  String? build() => null;

  void select(String id) => state = id;
}

final checkoutAddressSelectionProvider =
    NotifierProvider.autoDispose<CheckoutAddressSelection, String?>(CheckoutAddressSelection.new);

/// The address checkout will use: the picked one if it still exists,
/// otherwise the default, otherwise the first. Null when there is none.
final checkoutAddressProvider = Provider.autoDispose<Address?>((ref) {
  final list = ref.watch(addressListControllerProvider).value ?? const <Address>[];
  if (list.isEmpty) return null;
  final picked = ref.watch(checkoutAddressSelectionProvider);
  for (final a in list) {
    if (a.id == picked) return a;
  }
  return list.firstWhere((a) => a.isDefault, orElse: () => list.first);
});

/// Distance and fee for one address, from the backend.
final shippingQuoteProvider = FutureProvider.autoDispose.family<ShippingQuote, String>((ref, addressId) async {
  return switch (await ref.watch(quoteShippingUseCaseProvider)(addressId)) {
    Ok(:final value) => value,
    Err(:final failure) => throw failure,
  };
});

/// 409 from the quote endpoint: the address is beyond the delivery range.
bool isOutOfRange(Object? error) => error is ServerFailure && error.statusCode == 409;
