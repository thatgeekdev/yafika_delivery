import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../address/data/address_repository.dart';
import '../../cart/presentation/cart_controller.dart';
import '../../order/data/order_models.dart';
import '../../order/data/order_repository.dart';

/// Makes a fresh idempotency key. Overridden in tests.
final idempotencyKeyGeneratorProvider = Provider<String Function()>((ref) {
  final random = Random.secure();
  const alphabet = 'abcdefghijklmnopqrstuvwxyz0123456789';

  return () => 'yf-${List.generate(24, (_) => alphabet[random.nextInt(alphabet.length)]).join()}';
});

/// "Now", replaceable in tests.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

class CheckoutState {
  const CheckoutState({
    this.address,
    this.quote,
    this.quoting = false,
    this.placing = false,
    this.message,
    this.notes = '',
    this.placed,
    this.addressesLoaded = false,
  });

  final Address? address;
  final Quote? quote;
  final bool quoting;
  final bool placing;

  /// Something the customer must read (error or "price updated").
  final String? message;
  final String notes;
  final Order? placed;
  final bool addressesLoaded;

  bool get busy => quoting || placing;

  CheckoutState copyWith({
    Address? address,
    Quote? Function()? quote,
    bool? quoting,
    bool? placing,
    String? Function()? message,
    String? notes,
    Order? placed,
    bool? addressesLoaded,
  }) => CheckoutState(
    address: address ?? this.address,
    quote: quote != null ? quote() : this.quote,
    quoting: quoting ?? this.quoting,
    placing: placing ?? this.placing,
    message: message != null ? message() : this.message,
    notes: notes ?? this.notes,
    placed: placed ?? this.placed,
    addressesLoaded: addressesLoaded ?? this.addressesLoaded,
  );
}

class CheckoutController extends AutoDisposeNotifier<CheckoutState> {
  /// One key per confirmation attempt of the same quote: tapping "Confirmar"
  /// twice (or retrying after a lost answer) can only create one order.
  String? _key;

  @override
  CheckoutState build() => const CheckoutState();

  /// Picks the default address (or the first) and prices the cart.
  Future<void> start() async {
    try {
      final addresses = await ref.read(addressRepositoryProvider).list();
      state = state.copyWith(addressesLoaded: true);
      if (addresses.isEmpty) return;

      final chosen = addresses.firstWhere((a) => a.isDefault, orElse: () => addresses.first);
      await selectAddress(chosen);
    } on ApiException catch (e) {
      state = state.copyWith(addressesLoaded: true, message: () => e.message);
    }
  }

  Future<void> selectAddress(Address address) async {
    state = state.copyWith(address: address);
    await requote();
  }

  void setNotes(String value) => state = state.copyWith(notes: value);

  Future<void> requote({String? notice}) async {
    final address = state.address;
    final cart = ref.read(cartProvider).cart;

    if (address == null || cart.isEmpty || cart.storeId == null) return;

    _key = null; // a new quote is a new attempt
    state = state.copyWith(quoting: true, quote: () => null, message: () => notice);

    try {
      final quote = await ref.read(orderRepositoryProvider).quote(
        storeId: cart.storeId!,
        addressId: address.id,
        lines: cart.lines,
      );
      state = state.copyWith(quote: () => quote, quoting: false);
    } on ApiException catch (e) {
      state = state.copyWith(quoting: false, message: () => e.message);
    }
  }

  Future<void> confirm() async {
    if (state.busy) return;

    final quote = state.quote;
    if (quote == null) return;

    if (quote.isExpiredAt(ref.read(clockProvider)())) {
      await requote(notice: 'O preço expirou. Actualizámos o valor: confirme de novo.');
      return;
    }

    _key ??= ref.read(idempotencyKeyGeneratorProvider)();
    state = state.copyWith(placing: true, message: () => null);

    try {
      final order = await ref.read(orderRepositoryProvider).place(
        quoteId: quote.id,
        idempotencyKey: _key!,
        notes: state.notes,
      );
      ref.read(cartProvider.notifier).clear();
      state = state.copyWith(placing: false, placed: order);
    } on ApiException catch (e) {
      if (e.code == 'quote_expired') {
        state = state.copyWith(placing: false);
        await requote(notice: 'O preço expirou. Actualizámos o valor: confirme de novo.');
        return;
      }
      // Anything else keeps the same key: retrying the same quote is safe.
      state = state.copyWith(placing: false, message: () => e.message);
    }
  }
}

final checkoutProvider =
    NotifierProvider.autoDispose<CheckoutController, CheckoutState>(
  CheckoutController.new,
);
