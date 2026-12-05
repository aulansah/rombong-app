import '../../../../core/result.dart';
import '../entities/address.dart';

abstract interface class AddressRepository {
  /// GET /addresses: the default address first.
  Future<Result<List<Address>>> getAddresses();
  Future<Result<Address>> createAddress(AddressDraft draft);
  Future<Result<Address>> updateAddress(String id, AddressDraft draft);

  /// Deleting the default address makes the oldest remaining one default.
  Future<Result<void>> deleteAddress(String id);
  Future<Result<Address>> setDefault(String id);

  /// GET /addresses/{id}/shipping. 409 when the address is too far away.
  Future<Result<ShippingQuote>> quoteShipping(String addressId);

  /// Finds places by name for the map picker.
  Future<Result<List<PlaceResult>>> searchPlaces(String query);
}
