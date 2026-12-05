import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import 'data/datasources/address_remote_data_source.dart';
import 'data/repositories/address_repository_impl.dart';
import 'domain/repositories/address_repository.dart';
import 'domain/usecases/address_usecases.dart';

final addressRemoteDataSourceProvider = Provider<AddressRemoteDataSource>(
  (ref) => AddressRemoteDataSource(ref.watch(dioProvider)),
);

final placeSearchDataSourceProvider = Provider<PlaceSearchDataSource>((ref) => PlaceSearchDataSource());

final addressRepositoryProvider = Provider<AddressRepository>(
  (ref) => AddressRepositoryImpl(ref.watch(addressRemoteDataSourceProvider), ref.watch(placeSearchDataSourceProvider)),
);

final getAddressesUseCaseProvider = Provider((ref) => GetAddresses(ref.watch(addressRepositoryProvider)));
final saveAddressUseCaseProvider = Provider((ref) => SaveAddress(ref.watch(addressRepositoryProvider)));
final deleteAddressUseCaseProvider = Provider((ref) => DeleteAddress(ref.watch(addressRepositoryProvider)));
final setDefaultAddressUseCaseProvider = Provider((ref) => SetDefaultAddress(ref.watch(addressRepositoryProvider)));
final quoteShippingUseCaseProvider = Provider((ref) => QuoteShipping(ref.watch(addressRepositoryProvider)));
final searchPlacesUseCaseProvider = Provider((ref) => SearchPlaces(ref.watch(addressRepositoryProvider)));
