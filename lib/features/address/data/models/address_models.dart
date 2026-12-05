import '../../domain/entities/address.dart';

class AddressModel extends Address {
  const AddressModel({
    required super.id,
    required super.label,
    required super.recipientName,
    required super.phone,
    required super.addressLine,
    required super.city,
    required super.point,
    super.postalCode,
    super.notes,
    super.isDefault,
  });

  factory AddressModel.fromJson(Map<String, dynamic> json) => AddressModel(
        id: json['id'] as String,
        label: json['label'] as String,
        recipientName: json['recipient_name'] as String,
        phone: json['phone'] as String,
        addressLine: json['address_line'] as String,
        city: json['city'] as String,
        postalCode: (json['postal_code'] as String?) ?? '',
        notes: (json['notes'] as String?) ?? '',
        point: GeoPoint((json['latitude'] as num).toDouble(), (json['longitude'] as num).toDouble()),
        isDefault: (json['is_default'] as bool?) ?? false,
      );
}

Map<String, dynamic> addressDraftToJson(AddressDraft d) => {
      'label': d.label,
      'recipient_name': d.recipientName,
      'phone': d.phone,
      'address_line': d.addressLine,
      'city': d.city,
      'postal_code': d.postalCode,
      'notes': d.notes,
      'latitude': d.point.latitude,
      'longitude': d.point.longitude,
      'is_default': d.isDefault,
    };

ShippingQuote shippingQuoteFromJson(Map<String, dynamic> json) => ShippingQuote(
      distanceKm: (json['distance_km'] as num).toDouble(),
      fee: (json['fee'] as num).toInt(),
    );

/// One Nominatim search hit: {"display_name": "...", "lat": "-6.4", "lon": "106.8"}.
PlaceResult placeFromJson(Map<String, dynamic> json) => PlaceResult(
      name: json['display_name'] as String,
      point: GeoPoint(double.parse(json['lat'] as String), double.parse(json['lon'] as String)),
    );
