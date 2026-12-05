import '../../../../core/network/api_error_mapper.dart';
import '../../../../core/result.dart';
import '../../domain/entities/address.dart';
import '../../domain/repositories/address_repository.dart';
import '../datasources/address_remote_data_source.dart';

class AddressRepositoryImpl implements AddressRepository {
  const AddressRepositoryImpl(this._remote, this._places);
  final AddressRemoteDataSource _remote;
  final PlaceSearchDataSource _places;

  @override
  Future<Result<List<Address>>> getAddresses() => guard(_remote.list);

  @override
  Future<Result<Address>> createAddress(AddressDraft draft) => guard(() => _remote.create(draft));

  @override
  Future<Result<Address>> updateAddress(String id, AddressDraft draft) => guard(() => _remote.update(id, draft));

  @override
  Future<Result<void>> deleteAddress(String id) => guard(() => _remote.delete(id));

  @override
  Future<Result<Address>> setDefault(String id) => guard(() => _remote.setDefault(id));

  @override
  Future<Result<ShippingQuote>> quoteShipping(String addressId) => guard(() => _remote.quote(addressId));

  @override
  Future<Result<List<PlaceResult>>> searchPlaces(String query) => guard(() => _places.search(query));
}
