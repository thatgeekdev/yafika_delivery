import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/format/dates.dart';
import '../../../core/format/money.dart';
import '../../../core/launch/url_opener.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/async_views.dart';
import '../../../core/widgets/brand_widgets.dart';
import '../data/order_models.dart';
import '../data/order_repository.dart';
import 'order_providers.dart';

/// "1 057,82 MT" -> "1057.82", to paste into the M-Pesa amount box.
String plainAmount(int minor) =>
    '${minor ~/ 100}.${(minor % 100).toString().padLeft(2, '0')}';

/// A one-line reminder of what the customer must do next, for the status header.
String? paymentHint(Order order) {
  final products = order.paymentSplit?.products;
  if (products == null || order.status != 'pending_partner') return null;

  if (products.isSubmitted) return 'A loja está a confirmar o seu pagamento.';
  if (products.needsReference) {
    return products.isRejected
        ? 'A loja não encontrou o pagamento. Corrija a referência.'
        : 'Falta pagar os produtos à loja.';
  }

  return null;
}

/// The two payments of an order, kept apart: the products go to the store
/// (M-Pesa, before it prepares) and the delivery goes to the courier (cash,
/// at the door). Shows the M-Pesa details, takes the reference and opens the
/// receipts.
class PaymentSection extends ConsumerStatefulWidget {
  const PaymentSection({super.key, required this.order});

  final Order order;

  @override
  ConsumerState<PaymentSection> createState() => _PaymentSectionState();
}

class _PaymentSectionState extends ConsumerState<PaymentSection> {
  final _reference = TextEditingController();
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _reference.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final reference = _reference.text.trim().toUpperCase();
    if (!RegExp(r'^[A-Z0-9]{6,30}$').hasMatch(reference)) {
      setState(() => _error = 'A referência tem 6 a 30 letras ou números.');
      return;
    }

    setState(() {
      _sending = true;
      _error = null;
    });

    try {
      await ref.read(orderRepositoryProvider).submitPaymentReference(widget.order.id, reference);
      _reference.clear();
      ref.invalidate(orderProvider(widget.order.id));
      ref.invalidate(ordersProvider);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
      ref.invalidate(orderProvider(widget.order.id));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _copy(String text, String what) async {
    final messenger = ScaffoldMessenger.of(context);
    await Clipboard.setData(ClipboardData(text: text));
    messenger.showSnackBar(SnackBar(content: Text('$what copiado.')));
  }

  @override
  Widget build(BuildContext context) {
    final order = widget.order;
    final split = order.paymentSplit;
    if (split == null) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final products = split.products;
    final delivery = split.delivery;
    final open = order.status == 'pending_partner';
    final hasReceipts = split.parts.any((p) => p.receiptNumber != null);

    return Column(
      key: const Key('payment-section'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Como paga este pedido', style: theme.textTheme.titleMedium),
        const SizedBox(height: 4),
        Text(
          'São dois pagamentos separados: os produtos vão para a loja e a entrega para o entregador.',
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 12),
        if (products != null)
          _PartCard(
            key: const Key('payment-products'),
            step: '1',
            title: 'Produtos',
            payee: 'Paga à loja ${split.storeName}',
            how: 'M-Pesa, antes de a loja preparar',
            part: products,
            currency: order.currency,
            child: _productsBody(context, split, products, open),
          ),
        const SizedBox(height: 12),
        if (delivery != null)
          _PartCard(
            key: const Key('payment-delivery'),
            step: '2',
            title: 'Entrega',
            payee: 'Paga ao entregador',
            how: 'Numerário, quando receber o pedido',
            part: delivery,
            currency: order.currency,
            child: delivery.isConfirmed
                ? const Text('Recebido pelo entregador. Obrigado!')
                : const Text(
                    'Só paga isto ao entregador, em mão, quando o pedido chegar. '
                    'Os produtos já ficam pagos à loja.',
                  ),
          ),
        if (hasReceipts) ...[
          const SizedBox(height: 12),
          OutlinedButton.icon(
            key: const Key('receipts-open'),
            onPressed: () => _showReceipts(context),
            icon: const Icon(Icons.receipt_long_rounded),
            label: const Text('Ver comprovativos'),
          ),
        ],
      ],
    );
  }

  Widget _productsBody(BuildContext context, PaymentSplit split, PaymentPart products, bool open) {
    final theme = Theme.of(context);
    final amount = formatMoney(products.amountMinor, currency: widget.order.currency);

    if (products.isConfirmed) {
      return const Text('A loja confirmou que recebeu o pagamento.');
    }

    if (products.isSubmitted) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Referência enviada: ${products.reference ?? ''}',
            key: const Key('payment-reference-sent'),
          ),
          const SizedBox(height: 4),
          const Text('A loja está a confirmar no seu M-Pesa. Assim que confirmar, começa a preparar.'),
        ],
      );
    }

    // Not paid yet, or the store did not find the payment.
    if (!open || !products.needsReference) {
      return const Text('Este pedido já não precisa de pagamento.');
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (products.isRejected)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              'A loja não encontrou este pagamento'
              '${products.rejectionNote == null || products.rejectionNote!.isEmpty ? '' : ': ${products.rejectionNote}'}. '
              'Confira a referência e envie de novo.',
              key: const Key('payment-rejected'),
              style: TextStyle(color: theme.colorScheme.error),
            ),
          ),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: theme.colorScheme.primaryContainer.withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Pague pelo M-Pesa', style: theme.textTheme.titleSmall),
              const SizedBox(height: 8),
              if (split.mpesaNumber == null || split.mpesaNumber!.isEmpty)
                const Text('A loja ainda não indicou o número M-Pesa. Fale com a loja.')
              else ...[
                _CopyRow(
                  label: 'Número da loja',
                  value: split.mpesaNumber!,
                  copyKey: const Key('payment-copy-number'),
                  onCopy: () => _copy(split.mpesaNumber!, 'Número'),
                ),
                if (split.mpesaHolder != null && split.mpesaHolder!.isNotEmpty)
                  _CopyRow(label: 'Nome na conta', value: split.mpesaHolder!),
                _CopyRow(
                  label: 'Valor a enviar',
                  value: amount,
                  copyKey: const Key('payment-copy-amount'),
                  onCopy: () => _copy(plainAmount(products.amountMinor), 'Valor'),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Depois de pagar, escreva a referência da mensagem do M-Pesa.',
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 8),
        TextField(
          key: const Key('payment-reference'),
          controller: _reference,
          maxLength: 30,
          textCapitalization: TextCapitalization.characters,
          decoration: InputDecoration(
            labelText: 'Referência do M-Pesa',
            hintText: 'Ex.: CGH7K2L9P4',
            errorText: _error,
          ),
        ),
        FilledButton.icon(
          key: const Key('payment-reference-send'),
          onPressed: _sending ? null : _send,
          icon: _sending
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.send_rounded),
          label: const Text('Enviar referência'),
        ),
      ],
    );
  }

  void _showReceipts(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _ReceiptsSheet(orderId: widget.order.id),
    );
  }
}

/// One payment: step number, who gets it, how, the amount and its state.
class _PartCard extends StatelessWidget {
  const _PartCard({
    super.key,
    required this.step,
    required this.title,
    required this.payee,
    required this.how,
    required this.part,
    required this.currency,
    required this.child,
  });

  final String step;
  final String title;
  final String payee;
  final String how;
  final PaymentPart part;
  final String currency;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (label, color) = switch (part.status) {
      'confirmed' => ('Pago', AppColors.success),
      'submitted' => ('A confirmar', AppColors.warning),
      'rejected' => ('Não encontrado', theme.colorScheme.error),
      _ => (part.isProducts ? 'Por pagar' : 'Na entrega', AppColors.warning),
    };

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 14,
                  backgroundColor: theme.colorScheme.primary,
                  child: Text(
                    step,
                    style: TextStyle(
                      color: theme.colorScheme.onPrimary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(child: Text(title, style: theme.textTheme.titleMedium)),
                StatusPill(label: label, color: color),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              formatMoney(part.amountMinor, currency: currency),
              style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
            ),
            Text(payee, style: theme.textTheme.bodyMedium),
            Text(how, style: theme.textTheme.bodySmall),
            if (part.receiptNumber != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'Comprovativo ${part.receiptNumber}',
                  style: theme.textTheme.labelMedium,
                ),
              ),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }
}

class _CopyRow extends StatelessWidget {
  const _CopyRow({required this.label, required this.value, this.onCopy, this.copyKey});

  final String label;
  final String value;
  final VoidCallback? onCopy;
  final Key? copyKey;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: theme.textTheme.bodySmall),
              Text(value, style: theme.textTheme.titleMedium),
            ],
          ),
        ),
        if (onCopy != null)
          IconButton(
            key: copyKey,
            tooltip: 'Copiar',
            icon: const Icon(Icons.copy_rounded),
            onPressed: onCopy,
          ),
      ],
    );
  }
}

class _ReceiptsSheet extends ConsumerWidget {
  const _ReceiptsSheet({required this.orderId});

  final int orderId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final receipts = ref.watch(orderReceiptsProvider(orderId));
    final theme = Theme.of(context);

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.7),
        child: receipts.when(
          loading: () => const Padding(
            padding: EdgeInsets.all(32),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (e, _) => ErrorView(
            error: e,
            onRetry: () => ref.invalidate(orderReceiptsProvider(orderId)),
          ),
          data: (list) => ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            children: [
              Text('Comprovativos', style: theme.textTheme.titleLarge),
              const SizedBox(height: 4),
              Text(
                'Abre uma página que pode imprimir ou guardar em PDF. Mostre-a se lhe pedirem prova do pagamento.',
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              if (list.isEmpty)
                const Text('Ainda não há comprovativos.')
              else
                for (final r in list)
                  Card(
                    child: ListTile(
                      key: Key('receipt-${r.number}'),
                      leading: const Icon(Icons.verified_rounded, color: AppColors.success),
                      title: Text(r.number),
                      subtitle: Text(
                        '${r.label}\n'
                        '${formatMoney(r.amountMinor, currency: r.currency)} · ${formatDateTime(r.issuedAt)}',
                      ),
                      isThreeLine: true,
                      trailing: TextButton(
                        key: Key('receipt-open-${r.number}'),
                        onPressed: () => ref.read(urlOpenerProvider).open(r.printUrl),
                        child: const Text('Abrir'),
                      ),
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}
