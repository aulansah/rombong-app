import 'package:equatable/equatable.dart';

/// A point on the map, in degrees. Kept free of any map package so the
/// domain layer does not depend on the UI.
class GeoPoint extends Equatable {
  const GeoPoint(this.latitude, this.longitude);
  final double latitude;
  final double longitude;

  /// The backend rejects 0,0: it means "no point picked".
  bool get isSet => !(latitude == 0 && longitude == 0);

  @override
  List<Object?> get props => [latitude, longitude];
}

/// The store the orders ship from. Matches STORE_LAT / STORE_LNG in
/// rombong-api (Depok); the backend computes the real fee.
const storeLocation = GeoPoint(-6.4025, 106.7942);

/// What the buyer fills in. Also used to edit an existing address.
class AddressDraft extends Equatable {
  const AddressDraft({
    required this.label,
    required this.recipientName,
    required this.phone,
    required this.addressLine,
    required this.city,
    required this.point,
    this.postalCode = '',
    this.notes = '',
    this.isDefault = false,
  });

  final String label;
  final String recipientName;
  final String phone;
  final String addressLine;
  final String city;
  final String postalCode;
  final String notes;
  final GeoPoint point;
  final bool isDefault;

  @override
  List<Object?> get props => [label, recipientName, phone, addressLine, city, postalCode, notes, point, isDefault];
}

class Address extends AddressDraft {
  const Address({
    required this.id,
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

  final String id;

  /// One line for lists: "Jl. Margonda 12, Depok 16424 (pagar hijau)".
  String get fullText {
    final postal = postalCode.isEmpty ? '' : ' $postalCode';
    final note = notes.isEmpty ? '' : ' ($notes)';
    return '$addressLine, $city$postal$note';
  }

  @override
  List<Object?> get props => [id, ...super.props];
}

/// Distance from the store and the fee the backend will charge.
class ShippingQuote extends Equatable {
  const ShippingQuote({required this.distanceKm, required this.fee});
  final double distanceKm;
  final int fee;

  @override
  List<Object?> get props => [distanceKm, fee];
}

/// A place found by name (OpenStreetMap Nominatim).
class PlaceResult extends Equatable {
  const PlaceResult({required this.name, required this.point});
  final String name;
  final GeoPoint point;

  /// The first parts of a long Nominatim name, good enough for the address field.
  String get shortName => name.split(',').take(3).map((s) => s.trim()).join(', ');

  @override
  List<Object?> get props => [name, point];
}
