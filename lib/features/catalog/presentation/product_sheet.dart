import 'package:flutter/material.dart';

import '../../../core/format/money.dart';
import '../data/catalog_models.dart';
import '../domain/product_selection.dart';

/// Opens the product detail. [onAdd] is called with a valid selection; when it
/// is null the sheet only shows the product (browsing).
Future<void> showProductSheet(
  BuildContext context, {
  required Store store,
  required Product product,
  void Function(ProductSelection selection)? onAdd,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => ProductDetailSheet(product: product, onAdd: onAdd),
  );
}

class ProductDetailSheet extends StatefulWidget {
  const ProductDetailSheet({super.key, required this.product, this.onAdd});

  final Product product;
  final void Function(ProductSelection selection)? onAdd;

  @override
  State<ProductDetailSheet> createState() => _ProductDetailSheetState();
}

class _ProductDetailSheetState extends State<ProductDetailSheet> {
  late ProductSelection _selection = ProductSelection(product: widget.product);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final product = widget.product;
    final currency = product.currency;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Flexible(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
              shrinkWrap: true,
              children: [
                Text(
                  product.name,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (product.description != null) ...[
                  const SizedBox(height: 4),
                  Text(product.description!),
                ],
                const SizedBox(height: 4),
                Text(
                  formatMoney(product.priceMinor, currency: currency),
                  style: theme.textTheme.titleMedium,
                ),
                if (widget.onAdd != null) ...[
                  const SizedBox(height: 16),
                  TextField(
                    key: const Key('product-note'),
                    maxLength: 140,
                    onChanged: (v) =>
                        setState(() => _selection = _selection.withNote(v)),
                    decoration: const InputDecoration(
                      labelText: 'Nota para a loja (opcional)',
                      hintText: 'Ex.: sem cebola',
                    ),
                  ),
                ],
                for (final group in product.optionGroups) ...[
                  const SizedBox(height: 16),
                  _GroupHeader(group: group),
                  for (final option in group.options)
                    _OptionTile(
                      group: group,
                      option: option,
                      currency: currency,
                      selected: _selection.picked(group).contains(option.id),
                      onTap: () => setState(
                        () => _selection = _selection.toggle(group, option),
                      ),
                    ),
                ],
              ],
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _QuantityStepper(
                      quantity: _selection.quantity,
                      onChanged: (q) =>
                          setState(() => _selection = _selection.withQuantity(q)),
                    ),
                    Text(
                      formatMoney(_selection.totalMinor, currency: currency),
                      key: const Key('indicative-total'),
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Preço indicativo. O valor final é confirmado antes de pagar.',
                  style: theme.textTheme.bodySmall,
                ),
                if (widget.onAdd != null) ...[
                  const SizedBox(height: 12),
                  FilledButton(
                    key: const Key('add-to-cart'),
                    onPressed: _selection.isValid
                        ? () {
                            widget.onAdd!(_selection);
                            Navigator.of(context).pop();
                          }
                        : null,
                    child: Text(
                      _selection.isValid
                          ? 'Adicionar'
                          : 'Escolha: ${_selection.missingGroups.map((g) => g.name).join(', ')}',
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GroupHeader extends StatelessWidget {
  const _GroupHeader({required this.group});

  final OptionGroup group;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hint = group.isRequired
        ? 'Obrigatório'
        : group.isSingleChoice
        ? 'Opcional'
        : 'Opcional · até ${group.maxSelect}';

    return Row(
      children: [
        Expanded(
          child: Text(
            group.name,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Text(hint, style: theme.textTheme.bodySmall),
      ],
    );
  }
}

class _OptionTile extends StatelessWidget {
  const _OptionTile({
    required this.group,
    required this.option,
    required this.currency,
    required this.selected,
    required this.onTap,
  });

  final OptionGroup group;
  final ProductOption option;
  final String currency;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final single = group.isSingleChoice;

    return ListTile(
      key: Key('option-${option.id}'),
      contentPadding: EdgeInsets.zero,
      dense: true,
      enabled: option.isAvailable,
      onTap: option.isAvailable ? onTap : null,
      leading: Icon(
        single
            ? (selected ? Icons.radio_button_checked : Icons.radio_button_off)
            : (selected ? Icons.check_box : Icons.check_box_outline_blank),
        color: selected ? Theme.of(context).colorScheme.primary : null,
      ),
      title: Text(option.name),
      trailing: Text(
        !option.isAvailable
            ? 'Indisponível'
            : option.priceDeltaMinor == 0
            ? ''
            : '+ ${formatMoney(option.priceDeltaMinor, currency: currency)}',
      ),
    );
  }
}

class _QuantityStepper extends StatelessWidget {
  const _QuantityStepper({required this.quantity, required this.onChanged});

  final int quantity;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        IconButton.outlined(
          key: const Key('qty-minus'),
          tooltip: 'Menos',
          onPressed: quantity > 1 ? () => onChanged(quantity - 1) : null,
          icon: const Icon(Icons.remove),
        ),
        SizedBox(
          width: 40,
          child: Text(
            '$quantity',
            key: const Key('qty-value'),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        IconButton.outlined(
          key: const Key('qty-plus'),
          tooltip: 'Mais',
          onPressed: quantity < ProductSelection.maxQuantity
              ? () => onChanged(quantity + 1)
              : null,
          icon: const Icon(Icons.add),
        ),
      ],
    );
  }
}
