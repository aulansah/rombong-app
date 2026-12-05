import 'package:rombong/core/utils/date_format.dart';
import 'package:rombong/features/orders/data/models/order_models.dart';
import 'package:rombong/features/orders/domain/entities/order.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('OrderModel parses the backend order, including a deleted product', () {
    final order = OrderModel.fromJson({
      'id': 'o1',
      'user_id': 'u1',
      'order_number': 'ORD-20261118-ABC123',
      'status': 'PENDING',
      'total_amount': 200000,
      'items': [
        {'id': 'i1', 'product_id': 'p1', 'product_name': 'Kopi', 'unit_price': 85000, 'quantity': 2, 'subtotal': 170000},
        {'id': 'i2', 'product_id': null, 'product_name': 'Teh (dihapus)', 'unit_price': 30000, 'quantity': 1, 'subtotal': 30000},
      ],
      'created_at': '2026-11-18T03:27:00Z',
      'updated_at': '2026-11-18T03:27:00Z',
    });

    expect(order.status, OrderStatus.pending);
    expect(order.status.canCancel, isTrue);
    expect(order.totalItems, 3);
    expect(order.items.last.productId, isNull);
    expect(order.createdAt, DateTime.utc(2026, 11, 18, 3, 27));
  });

  test('OrderModel reads shipping and receipt details', () {
    final order = OrderModel.fromJson({
      'id': 'o1',
      'order_number': 'ORD-1',
      'status': 'SHIPPED',
      'total_amount': 1000,
      'items': const [],
      'tracking_number': 'JNE0123456789',
      'shipped_at': '2026-11-21T10:00:00Z',
      'completed_at': null,
      'created_at': '2026-11-20T10:00:00Z',
    });

    expect(order.trackingNumber, 'JNE0123456789');
    expect(order.shippedAt, DateTime.utc(2026, 11, 21, 10));
    expect(order.completedAt, isNull);
    expect(order.status.canConfirmReceipt, isTrue);
    expect(order.status.nextForAdmin, isNull, reason: 'only the buyer completes a shipped order');
  });

  test('OrderModel reads the fee and the address snapshot', () {
    final order = OrderModel.fromJson({
      'id': 'o1',
      'order_number': 'ORD-1',
      'status': 'PAID',
      'total_amount': 108000,
      'subtotal': 85000,
      'shipping_fee': 23000,
      'shipping': {
        'recipient_name': 'Sari',
        'phone': '081234567890',
        'address': 'Jl. Margonda 12, Depok 16424',
        'latitude': -6.3683,
        'longitude': 106.8331,
        'distance_km': 5.7,
      },
      'items': const [],
      'created_at': '2026-11-22T02:00:00Z',
    });

    expect(order.shippingFee, 23000);
    expect(order.subtotal, 85000);
    expect(order.shipping!.recipientName, 'Sari');
    expect(order.shipping!.hasPoint, isTrue);
    expect(order.shipping!.distanceKm, 5.7);
  });

  test('an order without an address has no shipping and no fee', () {
    final order = OrderModel.fromJson({
      'id': 'o1',
      'order_number': 'ORD-1',
      'status': 'PENDING',
      'total_amount': 5000,
      'shipping': null,
      'items': const [],
      'created_at': '2026-11-22T02:00:00Z',
    });

    expect(order.shipping, isNull);
    expect(order.shippingFee, 0);
    expect(order.subtotal, 5000);
  });

  test('unknown statuses do not crash the app', () {
    expect(OrderStatus.fromApi('REFUNDED'), OrderStatus.unknown);
    expect(OrderStatus.fromApi(null), OrderStatus.unknown);
    expect(OrderStatus.fromApi('PAID').canCancel, isFalse);
  });

  test('formatDateTime', () {
    final local = DateTime(2026, 11, 8, 9, 5);
    expect(formatDateTime(local), '8 Nov 2026, 09:05');
  });
}
