import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rombong/core/error/failure.dart';
import 'package:rombong/core/result.dart';
import 'package:rombong/features/address/address_providers.dart';
import 'package:rombong/features/address/data/models/address_models.dart';
import 'package:rombong/features/address/domain/entities/address.dart';
import 'package:rombong/features/address/domain/repositories/address_repository.dart';
import 'package:rombong/features/address/domain/usecases/address_usecases.dart';
import 'package:rombong/features/address/presentation/controllers/address_controllers.dart';
import 'package:rombong/features/auth/domain/entities/user.dart';
import 'package:rombong/features/auth/presentation/controllers/auth_controller.dart';

import '../../helpers/mocks.dart';
import '../../helpers/no_retry.dart';

class MockAddressRepository extends Mock implements AddressRepository {}

class _SignedIn extends AuthController {
  @override
  Future<User?> build() async => testUser;
}

Address _address(String id, {bool isDefault = false}) => Address(
      id: id,
      label: 'Rumah $id',
      recipientName: 'Sari',
      phone: '081234567890',
      addressLine: 'Jl. Margonda 12',
      city: 'Depok',
      point: const GeoPoint(-6.37, 106.83),
      isDefault: isDefault,
    );

const _draft = AddressDraft(
  label: ' Rumah ',
  recipientName: 'Sari ',
  phone: '0812-3456 789',
  addressLine: 'Jl. Margonda 12',
  city: 'Depok',
  point: GeoPoint(-6.37, 106.83),
);

void main() {
  setUpAll(() => registerFallbackValue(_draft));

  group('models', () {
    test('AddressModel parses the backend address', () {
      final a = AddressModel.fromJson({
        'id': 'a1',
        'label': 'Kantor',
        'recipient_name': 'Sari',
        'phone': '081234567890',
        'address_line': 'Jl. Sudirman 52',
        'city': 'Jakarta Selatan',
        'postal_code': '12190',
        'notes': 'lobi',
        'latitude': -6.2253,
        'longitude': 106.809,
        'is_default': true,
        'created_at': '2026-11-22T02:00:00Z',
      });

      expect(a.point, const GeoPoint(-6.2253, 106.809));
      expect(a.isDefault, isTrue);
      expect(a.fullText, 'Jl. Sudirman 52, Jakarta Selatan 12190 (lobi)');
    });

    test('the request body uses the backend field names', () {
      final json = addressDraftToJson(_draft);
      expect(json.keys, containsAll(['recipient_name', 'address_line', 'postal_code', 'latitude', 'longitude', 'is_default']));
      expect(json['latitude'], -6.37);
    });

    test('Nominatim results', () {
      final p = placeFromJson({'display_name': 'Jalan Margonda, Pondok Cina, Beji, Depok, Jawa Barat', 'lat': '-6.36', 'lon': '106.83'});
      expect(p.point, const GeoPoint(-6.36, 106.83));
      expect(p.shortName, 'Jalan Margonda, Pondok Cina, Beji');
    });

    test('0,0 is not a picked point', () {
      expect(const GeoPoint(0, 0).isSet, isFalse);
      expect(storeLocation.isSet, isTrue);
    });
  });

  group('validators', () {
    test('accept a normal address and reject bad fields', () {
      expect(AddressValidators.label('Rumah'), isNull);
      expect(AddressValidators.label('R'), isNotNull);
      expect(AddressValidators.phone('0812-3456-789'), isNull);
      expect(AddressValidators.phone('123'), isNotNull);
      expect(AddressValidators.postalCode(''), isNull, reason: 'optional');
      expect(AddressValidators.postalCode('1642'), isNotNull);
      expect(AddressValidators.addressLine('Jl'), isNotNull);
    });
  });

  group('use cases', () {
    late MockAddressRepository repo;
    setUp(() => repo = MockAddressRepository());

    test('SaveAddress trims text and keeps only phone digits', () async {
      when(() => repo.createAddress(any())).thenAnswer((_) async => Ok(_address('a1')));

      await SaveAddress(repo)(const SaveAddressParams(draft: _draft));

      final sent = verify(() => repo.createAddress(captureAny())).captured.single as AddressDraft;
      expect(sent.label, 'Rumah');
      expect(sent.recipientName, 'Sari');
      expect(sent.phone, '08123456789');
    });

    test('SaveAddress with an id updates', () async {
      when(() => repo.updateAddress('a1', any())).thenAnswer((_) async => Ok(_address('a1')));
      await SaveAddress(repo)(const SaveAddressParams(id: 'a1', draft: _draft));
      verify(() => repo.updateAddress('a1', any())).called(1);
      verifyNever(() => repo.createAddress(any()));
    });

    test('SearchPlaces skips queries shorter than 3 characters', () async {
      final result = await SearchPlaces(repo)('jl');
      expect(result, isA<Ok<List<PlaceResult>>>());
      verifyNever(() => repo.searchPlaces(any()));
    });
  });

  group('controllers', () {
    late MockAddressRepository repo;
    late ProviderContainer container;

    setUp(() {
      repo = MockAddressRepository();
      container = ProviderContainer.test(retry: noRetry, overrides: [
        addressRepositoryProvider.overrideWithValue(repo),
        authControllerProvider.overrideWith(_SignedIn.new),
      ]);
    });

    test('checkout uses the default address until another is picked', () async {
      when(() => repo.getAddresses()).thenAnswer((_) async => Ok([_address('a1'), _address('a2', isDefault: true)]));
      container.listen(checkoutAddressProvider, (previous, next) {});
      await container.read(addressListControllerProvider.future);

      expect(container.read(checkoutAddressProvider)!.id, 'a2');

      container.read(checkoutAddressSelectionProvider.notifier).select('a1');
      expect(container.read(checkoutAddressProvider)!.id, 'a1');

      container.read(checkoutAddressSelectionProvider.notifier).select('deleted');
      expect(container.read(checkoutAddressProvider)!.id, 'a2', reason: 'falls back to the default');
    });

    test('no addresses → no checkout address', () async {
      when(() => repo.getAddresses()).thenAnswer((_) async => const Ok([]));
      container.listen(checkoutAddressProvider, (previous, next) {});
      await container.read(addressListControllerProvider.future);
      expect(container.read(checkoutAddressProvider), isNull);
    });

    test('saving reloads the list', () async {
      var loads = 0;
      when(() => repo.getAddresses()).thenAnswer((_) async {
        loads++;
        return Ok(loads == 1 ? const <Address>[] : [_address('a1', isDefault: true)]);
      });
      when(() => repo.createAddress(any())).thenAnswer((_) async => Ok(_address('a1', isDefault: true)));
      container.listen(addressListControllerProvider, (previous, next) {});
      await container.read(addressListControllerProvider.future);

      final result = await container.read(addressListControllerProvider.notifier).save(_draft);

      expect(result, isA<Ok<Address>>());
      expect(container.read(addressListControllerProvider).value!.single.id, 'a1');
    });

    test('a failed delete keeps the list and returns the failure', () async {
      when(() => repo.getAddresses()).thenAnswer((_) async => Ok([_address('a1')]));
      when(() => repo.deleteAddress('a1')).thenAnswer((_) async => const Err(ServerFailure('Address not found', statusCode: 404)));
      container.listen(addressListControllerProvider, (previous, next) {});
      await container.read(addressListControllerProvider.future);

      final failure = await container.read(addressListControllerProvider.notifier).delete('a1');

      expect(failure, isA<ServerFailure>());
      expect(container.read(addressListControllerProvider).value, hasLength(1));
    });

    test('a too-far address is reported as out of range', () async {
      when(() => repo.quoteShipping('a1')).thenAnswer(
        (_) async => const Err(ServerFailure('Address is beyond the delivery range', statusCode: 409)),
      );
      container.listen(shippingQuoteProvider('a1'), (previous, next) {});

      await expectLater(container.read(shippingQuoteProvider('a1').future), throwsA(isA<ServerFailure>()));
      expect(isOutOfRange(container.read(shippingQuoteProvider('a1')).error), isTrue);
    });
  });
}
