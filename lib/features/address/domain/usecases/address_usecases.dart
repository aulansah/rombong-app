import 'package:equatable/equatable.dart';

import '../../../../core/result.dart';
import '../../../../core/usecase.dart';
import '../entities/address.dart';
import '../repositories/address_repository.dart';

class GetAddresses implements UseCase<List<Address>, NoParams> {
  const GetAddresses(this._repository);
  final AddressRepository _repository;

  @override
  Future<Result<List<Address>>> call(NoParams _) => _repository.getAddresses();
}

class SaveAddressParams extends Equatable {
  const SaveAddressParams({this.id, required this.draft});

  /// Null creates a new address.
  final String? id;
  final AddressDraft draft;

  @override
  List<Object?> get props => [id, draft];
}

class SaveAddress implements UseCase<Address, SaveAddressParams> {
  const SaveAddress(this._repository);
  final AddressRepository _repository;

  @override
  Future<Result<Address>> call(SaveAddressParams p) {
    final draft = AddressDraft(
      label: p.draft.label.trim(),
      recipientName: p.draft.recipientName.trim(),
      // The backend wants digits only; people type "0812-3456 789".
      phone: p.draft.phone.replaceAll(RegExp(r'\D'), ''),
      addressLine: p.draft.addressLine.trim(),
      city: p.draft.city.trim(),
      postalCode: p.draft.postalCode.trim(),
      notes: p.draft.notes.trim(),
      point: p.draft.point,
      isDefault: p.draft.isDefault,
    );
    final id = p.id;
    return id == null ? _repository.createAddress(draft) : _repository.updateAddress(id, draft);
  }
}

class DeleteAddress implements UseCase<void, String> {
  const DeleteAddress(this._repository);
  final AddressRepository _repository;

  @override
  Future<Result<void>> call(String id) => _repository.deleteAddress(id);
}

class SetDefaultAddress implements UseCase<Address, String> {
  const SetDefaultAddress(this._repository);
  final AddressRepository _repository;

  @override
  Future<Result<Address>> call(String id) => _repository.setDefault(id);
}

class QuoteShipping implements UseCase<ShippingQuote, String> {
  const QuoteShipping(this._repository);
  final AddressRepository _repository;

  @override
  Future<Result<ShippingQuote>> call(String addressId) => _repository.quoteShipping(addressId);
}

class SearchPlaces implements UseCase<List<PlaceResult>, String> {
  const SearchPlaces(this._repository);
  final AddressRepository _repository;

  @override
  Future<Result<List<PlaceResult>>> call(String query) async {
    final q = query.trim();
    if (q.length < 3) return const Ok([]);
    return _repository.searchPlaces(q);
  }
}

/// Same rules as address.Request in rombong-api, with Indonesian messages.
abstract final class AddressValidators {
  static String? label(String? v) {
    final s = v?.trim() ?? '';
    return s.length < 2 || s.length > 30 ? 'Label 2–30 karakter' : null;
  }

  static String? name(String? v) => (v?.trim().length ?? 0) < 2 ? 'Isi nama penerima' : null;

  static String? phone(String? v) {
    final digits = (v ?? '').replaceAll(RegExp(r'\D'), '');
    return digits.length < 8 || digits.length > 20 ? 'Nomor HP 8–20 digit' : null;
  }

  static String? addressLine(String? v) => (v?.trim().length ?? 0) < 5 ? 'Alamat terlalu pendek' : null;

  static String? city(String? v) => (v?.trim().length ?? 0) < 2 ? 'Isi nama kota' : null;

  static String? postalCode(String? v) {
    final s = v?.trim() ?? '';
    return s.isEmpty || RegExp(r'^\d{5}$').hasMatch(s) ? null : 'Kode pos 5 digit';
  }
}
