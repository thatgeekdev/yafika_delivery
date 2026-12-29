import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/order_models.dart';
import '../data/order_repository.dart';

/// How often an active order refreshes while its screen is open. Push
/// notifications replace this later; polling stays as the fallback.
const Duration orderRefreshInterval = Duration(seconds: 15);

final ordersProvider = FutureProvider.autoDispose<List<Order>>(
  (ref) => ref.watch(orderRepositoryProvider).list(),
);

final orderProvider = FutureProvider.autoDispose.family<Order, int>(
  (ref, id) => ref.watch(orderRepositoryProvider).get(id),
);

/// The delivery of an order (courier, position, code), or null if it has none yet.
final orderDeliveryProvider = FutureProvider.autoDispose.family<OrderDelivery?, int>(
  (ref, id) => ref.watch(orderRepositoryProvider).delivery(id),
);

/// The rating of a delivered order, or null if the customer has not rated it.
final orderRatingProvider = FutureProvider.autoDispose.family<OrderRating?, int>(
  (ref, id) => ref.watch(orderRepositoryProvider).rating(id),
);

final orderIssuesProvider = FutureProvider.autoDispose.family<List<OrderIssue>, int>(
  (ref, id) => ref.watch(orderRepositoryProvider).issues(id),
);

/// The receipts of an order (empty until a payment is confirmed).
final orderReceiptsProvider = FutureProvider.autoDispose.family<List<OrderReceipt>, int>(
  (ref, id) => ref.watch(orderRepositoryProvider).receipts(id),
);
