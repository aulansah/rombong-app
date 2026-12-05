import 'package:dio/dio.dart';

import '../../domain/entities/address.dart';
import '../models/address_models.dart';

class AddressRemoteDataSource {
  const AddressRemoteDataSource(this._dio);
  final Dio _dio;

  Map<String, dynamic> _data(Response<Map<String, dynamic>> res) => res.data!['data'] as Map<String, dynamic>;

  Future<List<AddressModel>> list() async {
    final res = await _dio.get<Map<String, dynamic>>('/addresses');
    return (res.data!['data'] as List<dynamic>).map((e) => AddressModel.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<AddressModel> create(AddressDraft draft) async =>
      AddressModel.fromJson(_data(await _dio.post('/addresses', data: addressDraftToJson(draft))));

  Future<AddressModel> update(String id, AddressDraft draft) async =>
      AddressModel.fromJson(_data(await _dio.put('/addresses/$id', data: addressDraftToJson(draft))));

  Future<void> delete(String id) async {
    await _dio.delete<void>('/addresses/$id');
  }

  Future<AddressModel> setDefault(String id) async =>
      AddressModel.fromJson(_data(await _dio.post('/addresses/$id/default')));

  Future<ShippingQuote> quote(String id) async => shippingQuoteFromJson(_data(await _dio.get('/addresses/$id/shipping')));
}

/// OpenStreetMap's free geocoder. Its own Dio: no auth header, other host.
class PlaceSearchDataSource {
  PlaceSearchDataSource([Dio? dio])
      : _dio = dio ??
            Dio(BaseOptions(
              baseUrl: 'https://nominatim.openstreetmap.org',
              connectTimeout: const Duration(seconds: 10),
              receiveTimeout: const Duration(seconds: 10),
              // Nominatim's usage policy asks for an identifying User-Agent.
              headers: {'User-Agent': 'Rombong/1.0 (com.aulansah.rombong)', 'Accept-Language': 'id'},
            ));
  final Dio _dio;

  Future<List<PlaceResult>> search(String query) async {
    final res = await _dio.get<List<dynamic>>('/search', queryParameters: {
      'q': query,
      'format': 'json',
      'limit': 5,
      'countrycodes': 'id',
    });
    return (res.data ?? const []).map((e) => placeFromJson(e as Map<String, dynamic>)).toList();
  }
}
