import 'dart:async';

import 'package:yafika_delivery/core/network/api_exception.dart';
import 'package:yafika_delivery/features/cart/domain/cart.dart';
import 'package:yafika_delivery/features/order/data/order_models.dart';
import 'package:yafika_delivery/features/order/data/order_repository.dart';

Quote testQuote({
  String id = 'Q1',
  DateTime? expiresAt,
  int addressId = 1,
}) => Quote(
  id: id,
  storeId: 1,
  addressId: addressId,
  currency: 'MZN',
  items: const [
    PricedItem(
      name: 'Pizza Margherita',
      quantity: 2,
      unitPriceMinor: 45000,
      lineTotalMinor: 90000,
      optionNames: ['Grande'],
    ),
  ],
  itemsSubtotalMinor: 90000,
  deliveryFeeMinor: 15782,
  distanceMetres: 2300,
  totalMinor: 105782,
  expiresAt: expiresAt ?? DateTime.utc(2099),
);

/// An order paid the "store by M-Pesa, courier in cash" way.
///
/// [products] is the state of the products payment (`pending`, `submitted`,
/// `rejected` or `confirmed`); the delivery payment is `confirmed` only when
/// [deliveryPaid].
Order testDirectOrder({
  int id = 9,
  String status = 'pending_partner',
  String products = 'pending',
  bool deliveryPaid = false,
  String? reference,
  String? rejectionNote,
  String? mpesaNumber = '+258841112223',
}) {
  final base = testOrder(id: id, status: status);

  return Order(
    id: base.id,
    number: base.number,
    status: base.status,
    paymentStatus: base.paymentStatus,
    paymentMethod: 'direct',
    currency: base.currency,
    storeName: base.storeName,
    items: base.items,
    itemsSubtotalMinor: base.itemsSubtotalMinor,
    deliveryFeeMinor: base.deliveryFeeMinor,
    totalMinor: base.totalMinor,
    placedAt: base.placedAt,
    neighborhood: base.neighborhood,
    referencePoint: base.referencePoint,
    timeline: base.timeline,
    paymentSplit: PaymentSplit(
      storeName: 'Pizzaria Beira',
      mpesaNumber: mpesaNumber,
      mpesaHolder: 'Pizzaria Beira Lda',
      parts: [
        PaymentPart(
          kind: 'products',
          label: 'Produtos, pagos à loja',
          payee: 'Pizzaria Beira',
          method: 'mpesa',
          amountMinor: 90000,
          status: products,
          reference: reference,
          rejectionNote: rejectionNote,
          receiptNumber: products == 'confirmed' ? 'YF-2026-000001' : null,
        ),
        PaymentPart(
          kind: 'delivery',
          label: 'Entrega, paga ao entregador',
          payee: 'Entregador',
          method: 'cash',
          amountMinor: 15782,
          status: deliveryPaid ? 'confirmed' : 'pending',
          receiptNumber: deliveryPaid ? 'YF-2026-000002' : null,
        ),
      ],
    ),
  );
}

OrderReceipt testReceipt({String number = 'YF-2026-000001'}) => OrderReceipt(
  number: number,
  kind: 'products',
  label: 'Produtos, pagos à loja',
  payerName: 'Maria Joaquina',
  payeeName: 'Pizzaria Beira',
  amountMinor: 90000,
  currency: 'MZN',
  issuedAt: DateTime.utc(2026, 12, 15, 12, 5),
  reference: 'CGH7K2L9P4',
  printUrl: 'https://yafika.test/comprovativos/1?signature=abc',
);

Order testOrder({
  int id = 9,
  String status = 'pending_partner',
  List<TimelineEntry>? timeline,
  String storeName = 'Pizzaria Beira',
  int totalMinor = 105782,
  DateTime? placedAt,
}) => Order(
  id: id,
  number: 'YF-${id.toString().padLeft(6, '0')}',
  status: status,
  paymentStatus: 'pending',
  paymentMethod: 'cash',
  currency: 'MZN',
  storeName: storeName,
  items: const [
    PricedItem(
      name: 'Pizza Margherita',
      quantity: 2,
      unitPriceMinor: 45000,
      lineTotalMinor: 90000,
      optionNames: ['Grande'],
    ),
  ],
  itemsSubtotalMinor: 90000,
  deliveryFeeMinor: 15782,
  totalMinor: totalMinor,
  placedAt: placedAt ?? DateTime.utc(2026, 12, 15, 12),
  neighborhood: 'Macuti',
  referencePoint: 'Portão azul',
  timeline: timeline ??
      [TimelineEntry(status: 'pending_partner', at: DateTime.utc(2026, 12, 15, 12))],
);

class FakeOrderRepository implements OrderRepository {
  FakeOrderRepository({Quote? quote}) : quoteToReturn = quote ?? testQuote();

  Quote quoteToReturn;

  /// Queue of errors for the next calls to place(), oldest first.
  final List<ApiException> placeErrors = [];

  /// When set, place() waits for it (to test double taps).
  Completer<void>? placeGate;

  final List<({String quoteId, String key, String? notes})> placeCalls = [];

  /// The `payment_method` of each place() call, in order.
  final List<String> paymentMethods = [];

  /// What submitPaymentReference() received, and what the server would answer.
  final List<({int orderId, String reference})> references = [];
  ApiException? referenceError;
  List<OrderReceipt> receiptsToReturn = [];
  final List<({int addressId, List<CartLine> lines})> quoteCalls = [];
  final List<String> cancelled = [];

  List<Order> orders = [];
  ApiException? quoteError;
  ApiException? listError;
  int getCalls = 0;
  Order? current;
  OrderDelivery? deliveryToReturn;
  OrderRating? ratingToReturn;
  ApiException? rateError;
  final List<({int orderId, int storeRating, int? courierRating, String? comment})> rated = [];
  List<OrderIssue> issuesToReturn = [];
  final List<({int orderId, IssueCategory category, String description})> issuesOpened = [];

  @override
  Future<Quote> quote({
    required int storeId,
    required int addressId,
    required List<CartLine> lines,
  }) async {
    quoteCalls.add((addressId: addressId, lines: lines));
    if (quoteError != null) throw quoteError!;
    return quoteToReturn;
  }

  @override
  Future<Order> place({
    required String quoteId,
    required String idempotencyKey,
    String paymentMethod = 'cash',
    String? notes,
  }) async {
    placeCalls.add((quoteId: quoteId, key: idempotencyKey, notes: notes));
    paymentMethods.add(paymentMethod);
    if (placeGate != null) await placeGate!.future;
    if (placeErrors.isNotEmpty) throw placeErrors.removeAt(0);
    final placed = testOrder();
    orders.add(placed);
    return placed;
  }

  @override
  Future<List<Order>> list({bool? active}) async {
    if (listError != null) throw listError!;

    return [
      for (final o in orders)
        if (active == null || o.isActive == active) o,
    ];
  }

  @override
  Future<Order> get(int id) async {
    getCalls++;
    return current ?? orders.firstWhere((o) => o.id == id);
  }

  @override
  Future<OrderDelivery?> delivery(int id) async => deliveryToReturn;

  @override
  Future<OrderRating?> rating(int orderId) async => ratingToReturn;

  @override
  Future<OrderRating> rate(
    int orderId, {
    required int storeRating,
    int? courierRating,
    String? comment,
  }) async {
    if (rateError != null) throw rateError!;
    rated.add((orderId: orderId, storeRating: storeRating, courierRating: courierRating, comment: comment));
    ratingToReturn = OrderRating(
      orderId: orderId,
      storeRating: storeRating,
      courierRating: courierRating,
      comment: comment,
    );
    return ratingToReturn!;
  }

  @override
  Future<List<OrderIssue>> issues(int orderId) async => issuesToReturn;

  @override
  Future<OrderIssue> openIssue(
    int orderId, {
    required IssueCategory category,
    required String description,
  }) async {
    issuesOpened.add((orderId: orderId, category: category, description: description));
    final issue = OrderIssue(
      id: issuesOpened.length,
      category: category.apiValue,
      description: description,
      status: 'open',
    );
    issuesToReturn = [issue, ...issuesToReturn];
    return issue;
  }

  @override
  Future<Order> submitPaymentReference(int orderId, String reference) async {
    if (referenceError != null) throw referenceError!;
    references.add((orderId: orderId, reference: reference));
    current = testDirectOrder(id: orderId, products: 'submitted', reference: reference);
    return current!;
  }

  @override
  Future<List<OrderReceipt>> receipts(int orderId) async => receiptsToReturn;

  @override
  Future<Order> cancel(int id, String reason) async {
    cancelled.add(reason);
    current = testOrder(id: id, status: 'cancelled');
    return current!;
  }
}
