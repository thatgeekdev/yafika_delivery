import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/format/dates.dart';
import '../../../core/format/money.dart';
import '../../../core/router/app_router.dart';
import '../../../core/widgets/async_views.dart';
import '../../address/data/address_repository.dart';
import '../../auth/presentation/auth_widgets.dart';
import '../../cart/presentation/cart_controller.dart';
import 'checkout_controller.dart';

class CheckoutScreen extends ConsumerStatefulWidget {
  const CheckoutScreen({super.key});

  @override
  ConsumerState<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends ConsumerState<CheckoutScreen> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    // Lets the "price expired" state appear without any tap.
    _tick = Timer.periodic(const Duration(seconds: 5), (_) {
      if (mounted) setState(() {});
    });
    Future.microtask(() => ref.read(checkoutProvider.notifier).start());
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _changeAddress() async {
    final picked = await context.push<Address>('${AppRoutes.addresses}?pick=1');
    if (picked != null && mounted) {
      await ref.read(checkoutProvider.notifier).selectAddress(picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = ref.watch(cartProvider).cart;
    final checkout = ref.watch(checkoutProvider);
    final controller = ref.read(checkoutProvider.notifier);

    ref.listen(checkoutProvider.select((s) => s.placed), (_, order) {
      if (order != null) context.go('${AppRoutes.orders}/${order.id}');
    });

    if (cart.isEmpty && checkout.placed == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Finalizar')),
        body: const EmptyView(
          message: 'O carrinho está vazio.',
          icon: Icons.shopping_bag_outlined,
        ),
      );
    }

    final quote = checkout.quote;
    final expired = quote != null && quote.isExpiredAt(ref.read(clockProvider)());
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Finalizar pedido')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (checkout.message != null) ErrorBanner(checkout.message!),
          Text('Entregar em', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          _AddressCard(
            address: checkout.address,
            loaded: checkout.addressesLoaded,
            onChange: _changeAddress,
            onAdd: () async {
              await context.push(AppRoutes.addressNew);
              if (mounted) await controller.start();
            },
          ),
          const SizedBox(height: 24),
          Text('Resumo', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          if (checkout.quoting)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: CircularProgressIndicator(key: Key('quoting')),
              ),
            )
          else if (quote == null)
            Text(
              checkout.address == null
                  ? 'Escolha uma morada para ver o preço da entrega.'
                  : 'Não foi possível calcular o preço.',
            )
          else ...[
            for (final item in quote.items)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${item.quantity}× ${item.name}'
                        '${item.optionNames.isEmpty ? '' : ' (${item.optionNames.join(', ')})'}',
                      ),
                    ),
                    Text(formatMoney(item.lineTotalMinor, currency: quote.currency)),
                  ],
                ),
              ),
            const Divider(),
            _Row('Produtos', quote.itemsSubtotalMinor, quote.currency),
            _Row('Entrega', quote.deliveryFeeMinor, quote.currency, key: const Key('delivery-fee')),
            const SizedBox(height: 4),
            _Row('Total', quote.totalMinor, quote.currency, bold: true, key: const Key('quote-total')),
            const SizedBox(height: 4),
            Text(
              expired
                  ? 'O preço expirou.'
                  : 'Preço válido até às ${formatTime(quote.expiresAt)}.',
              key: const Key('quote-validity'),
              style: theme.textTheme.bodySmall,
            ),
          ],
          const SizedBox(height: 24),
          Text('Pagamento', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          _MethodTile(
            tileKey: const Key('pay-direct'),
            selected: checkout.paymentMethod == PayMethod.direct,
            icon: Icons.phone_android_rounded,
            title: 'Pagar à loja e ao entregador',
            subtitle: quote == null
                ? 'Produtos à loja por M-Pesa; entrega ao entregador em numerário.'
                : 'Agora, à loja por M-Pesa: ${formatMoney(quote.itemsSubtotalMinor, currency: quote.currency)}\n'
                      'Na entrega, ao entregador em numerário: ${formatMoney(quote.deliveryFeeMinor, currency: quote.currency)}',
            onTap: () => controller.selectPaymentMethod(PayMethod.direct),
          ),
          const SizedBox(height: 8),
          _MethodTile(
            tileKey: const Key('pay-cash'),
            selected: checkout.paymentMethod == PayMethod.cash,
            icon: Icons.payments_outlined,
            title: 'Tudo em numerário na entrega',
            subtitle: 'Pague tudo ao entregador quando receber.',
            onTap: () => controller.selectPaymentMethod(PayMethod.cash),
          ),
          if (checkout.paymentMethod == PayMethod.direct)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'Depois de confirmar, a app mostra o número M-Pesa da loja. '
                'A loja só começa a preparar quando confirmar o seu pagamento.',
                key: const Key('pay-direct-note'),
                style: theme.textTheme.bodySmall,
              ),
            ),
          const SizedBox(height: 16),
          TextField(
            key: const Key('order-notes'),
            maxLength: 300,
            onChanged: controller.setNotes,
            decoration: const InputDecoration(
              labelText: 'Nota para a loja (opcional)',
            ),
          ),
          const SizedBox(height: 16),
          if (expired)
            OutlinedButton(
              key: const Key('refresh-quote'),
              onPressed: checkout.busy ? null : () => controller.requote(),
              child: const Text('Actualizar preço'),
            )
          else
            FilledButton(
              key: const Key('confirm-order'),
              onPressed: checkout.busy || quote == null ? null : controller.confirm,
              child: checkout.placing
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(
                      quote == null
                          ? 'Confirmar pedido'
                          : 'Confirmar pedido · ${formatMoney(quote.totalMinor, currency: quote.currency)}',
                    ),
            ),
        ],
      ),
    );
  }
}

/// One way of paying, as a selectable card.
class _MethodTile extends StatelessWidget {
  const _MethodTile({
    required this.tileKey,
    required this.selected,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final Key tileKey;
  final bool selected;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Card(
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: selected ? scheme.primary : scheme.outlineVariant,
          width: selected ? 2 : 1,
        ),
      ),
      child: ListTile(
        key: tileKey,
        onTap: onTap,
        selected: selected,
        leading: Icon(icon, color: selected ? scheme.primary : null),
        title: Text(title),
        subtitle: Text(subtitle),
        trailing: Icon(
          selected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
          color: selected ? scheme.primary : null,
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.minor, this.currency, {super.key, this.bold = false});

  final String label;
  final int minor;
  final String currency;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final style = bold
        ? Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)
        : null;

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: style),
        Text(formatMoney(minor, currency: currency), style: style),
      ],
    );
  }
}

class _AddressCard extends StatelessWidget {
  const _AddressCard({
    required this.address,
    required this.loaded,
    required this.onChange,
    required this.onAdd,
  });

  final Address? address;
  final bool loaded;
  final VoidCallback onChange;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final a = address;

    if (a == null) {
      return !loaded
          ? const LinearProgressIndicator()
          : OutlinedButton.icon(
              key: const Key('checkout-add-address'),
              onPressed: onAdd,
              icon: const Icon(Icons.add_location_alt_outlined),
              label: const Text('Adicionar morada de entrega'),
            );
    }

    return Card(
      child: ListTile(
        key: const Key('checkout-address'),
        leading: const Icon(Icons.place_outlined),
        title: Text(a.label),
        subtitle: Text(a.summary),
        trailing: TextButton(
          key: const Key('change-address'),
          onPressed: onChange,
          child: const Text('Alterar'),
        ),
      ),
    );
  }
}
