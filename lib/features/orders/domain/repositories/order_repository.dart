import '../../../../core/pagination.dart';
import '../../../../core/result.dart';
import '../entities/order.dart';

abstract interface class OrderRepository {
  /// Turns the server-side cart into an order, shipped to [addressId].
  Future<Result<Order>> placeOrder({String? addressId});

  /// Orders one product directly ("Beli sekarang"), leaving the cart alone.
  Future<Result<Order>> buyNow({required String productId, required int quantity, String? addressId});
  Future<Result<Paged<Order>>> getOrders({required int page, required int limit});
  Future<Result<Order>> getOrder(String id);
  Future<Result<Order>> cancelOrder(String id);

  /// The buyer confirms a shipped order was received.
  Future<Result<Order>> completeOrder(String id);
}
