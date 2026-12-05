import 'package:equatable/equatable.dart';

import '../../../../core/pagination.dart';
import '../../../../core/result.dart';
import '../../../../core/usecase.dart';
import '../entities/order.dart';
import '../repositories/order_repository.dart';

/// Checkout of the whole cart. The parameter is the delivery address id.
class PlaceOrder implements UseCase<Order, String?> {
  const PlaceOrder(this._repository);
  final OrderRepository _repository;

  @override
  Future<Result<Order>> call(String? addressId) => _repository.placeOrder(addressId: addressId);
}

class OrderPageParams extends Equatable {
  const OrderPageParams({required this.page, required this.limit});
  final int page;
  final int limit;

  @override
  List<Object?> get props => [page, limit];
}

class GetOrders implements UseCase<Paged<Order>, OrderPageParams> {
  const GetOrders(this._repository);
  final OrderRepository _repository;

  @override
  Future<Result<Paged<Order>>> call(OrderPageParams p) => _repository.getOrders(page: p.page, limit: p.limit);
}

class GetOrderDetail implements UseCase<Order, String> {
  const GetOrderDetail(this._repository);
  final OrderRepository _repository;

  @override
  Future<Result<Order>> call(String id) => _repository.getOrder(id);
}

class CancelOrder implements UseCase<Order, String> {
  const CancelOrder(this._repository);
  final OrderRepository _repository;

  @override
  Future<Result<Order>> call(String id) => _repository.cancelOrder(id);
}

class BuyNowParams extends Equatable {
  const BuyNowParams({required this.productId, required this.quantity, this.addressId});
  final String productId;
  final int quantity;
  final String? addressId;

  @override
  List<Object?> get props => [productId, quantity, addressId];
}

/// "Beli sekarang": an order for one product, without going through the cart.
class BuyNow implements UseCase<Order, BuyNowParams> {
  const BuyNow(this._repository);
  final OrderRepository _repository;

  @override
  Future<Result<Order>> call(BuyNowParams p) => _repository.buyNow(productId: p.productId, quantity: p.quantity, addressId: p.addressId);
}

/// The buyer confirms receipt of a shipped order.
class CompleteOrder implements UseCase<Order, String> {
  const CompleteOrder(this._repository);
  final OrderRepository _repository;

  @override
  Future<Result<Order>> call(String id) => _repository.completeOrder(id);
}
