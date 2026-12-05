import '../../domain/entities/order.dart';

class OrderModel extends Order {
  const OrderModel({
    required super.id,
    required super.orderNumber,
    required super.status,
    required super.totalAmount,
    required super.items,
    required super.createdAt,
    super.trackingNumber,
    super.shippedAt,
    super.completedAt,
    super.shippingFee,
    super.shipping,
  });

  factory OrderModel.fromJson(Map<String, dynamic> json) => OrderModel(
        id: json['id'] as String,
        orderNumber: json['order_number'] as String,
        status: OrderStatus.fromApi(json['status'] as String?),
        totalAmount: (json['total_amount'] as num).toInt(),
        items: ((json['items'] as List<dynamic>?) ?? const [])
            .map((e) => OrderItemModel.fromJson(e as Map<String, dynamic>))
            .toList(),
        createdAt: DateTime.parse(json['created_at'] as String),
        trackingNumber: json['tracking_number'] as String?,
        shippedAt: _date(json['shipped_at']),
        completedAt: _date(json['completed_at']),
        shippingFee: (json['shipping_fee'] as num?)?.toInt() ?? 0,
        shipping: switch (json['shipping']) {
          final Map<String, dynamic> s => OrderShipping(
              recipientName: s['recipient_name'] as String,
              phone: s['phone'] as String,
              address: s['address'] as String,
              latitude: (s['latitude'] as num?)?.toDouble(),
              longitude: (s['longitude'] as num?)?.toDouble(),
              distanceKm: (s['distance_km'] as num?)?.toDouble(),
            ),
          _ => null,
        },
      );

  static DateTime? _date(Object? value) => value == null ? null : DateTime.parse(value as String);
}

class OrderItemModel extends OrderItem {
  const OrderItemModel({
    required super.id,
    required super.productId,
    required super.productName,
    required super.unitPrice,
    required super.quantity,
  });

  factory OrderItemModel.fromJson(Map<String, dynamic> json) => OrderItemModel(
        id: json['id'] as String,
        productId: json['product_id'] as String?,
        productName: json['product_name'] as String,
        unitPrice: (json['unit_price'] as num).toInt(),
        quantity: (json['quantity'] as num).toInt(),
      );
}
