import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../catalog/presentation/catalog_providers.dart';
import '../data/order_models.dart';
import '../data/order_repository.dart';
import 'order_providers.dart';

/// Row of five tappable stars. [onChanged] is null when it is read-only.
class StarPicker extends StatelessWidget {
  const StarPicker({super.key, required this.value, required this.keyPrefix, this.onChanged});

  final int value;
  final String keyPrefix;
  final ValueChanged<int>? onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var star = 1; star <= 5; star++)
          IconButton(
            key: Key('$keyPrefix-$star'),
            tooltip: '$star de 5',
            visualDensity: VisualDensity.compact,
            onPressed: onChanged == null ? null : () => onChanged!(star),
            icon: Icon(
              star <= value ? Icons.star_rounded : Icons.star_outline_rounded,
              color: Colors.amber,
              size: 32,
            ),
          ),
      ],
    );
  }
}

/// After the delivery: rate the store and, optionally, the courier.
class RatingSection extends ConsumerStatefulWidget {
  const RatingSection({super.key, required this.orderId});

  final int orderId;

  @override
  ConsumerState<RatingSection> createState() => _RatingSectionState();
}

class _RatingSectionState extends ConsumerState<RatingSection> {
  int _store = 0;
  int _courier = 0;
  final _comment = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _sending = true);

    try {
      await ref.read(orderRepositoryProvider).rate(
        widget.orderId,
        storeRating: _store,
        courierRating: _courier > 0 ? _courier : null,
        comment: _comment.text,
      );
      // The store average changes with this rating.
      ref.invalidate(storesProvider);
      ref.invalidate(orderRatingProvider(widget.orderId));
      messenger.showSnackBar(const SnackBar(content: Text('Obrigado pela sua avaliação!')));
    } on ApiException catch (e) {
      if (e.code == 'already_rated') ref.invalidate(orderRatingProvider(widget.orderId));
      // The order had no courier to rate: let the customer send the store rating alone.
      if (e.code == 'no_courier_to_rate') setState(() => _courier = 0);
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rating = ref.watch(orderRatingProvider(widget.orderId));

    return rating.when(
      loading: () => const SizedBox.shrink(),
      // Rating is a bonus: if it cannot be read, the order page still works.
      error: (_, _) => const SizedBox.shrink(),
      data: (given) {
        if (given != null) {
          return Card(
            key: const Key('rating-given'),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('A sua avaliação', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Text('Loja  '),
                      StarPicker(value: given.storeRating, keyPrefix: 'given-store'),
                    ],
                  ),
                  if (given.courierRating != null)
                    Row(
                      children: [
                        const Text('Entregador  '),
                        StarPicker(value: given.courierRating!, keyPrefix: 'given-courier'),
                      ],
                    ),
                  if (given.comment != null) Text(given.comment!),
                ],
              ),
            ),
          );
        }

        return Card(
          key: const Key('rating-form'),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Como correu o pedido?', style: theme.textTheme.titleMedium),
                const SizedBox(height: 8),
                const Text('Loja'),
                StarPicker(value: _store, keyPrefix: 'store-star', onChanged: (v) => setState(() => _store = v)),
                const Text('Entregador (opcional)'),
                StarPicker(value: _courier, keyPrefix: 'courier-star', onChanged: (v) => setState(() => _courier = v)),
                TextField(
                  key: const Key('rating-comment'),
                  controller: _comment,
                  maxLength: 500,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'Comentário (opcional)'),
                ),
                const SizedBox(height: 8),
                FilledButton(
                  key: const Key('rating-send'),
                  onPressed: _store == 0 || _sending ? null : _send,
                  child: const Text('Enviar avaliação'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

String issueStatusLabel(String status) => switch (status) {
  'in_progress' => 'Em tratamento',
  'resolved' || 'closed' => 'Resolvido',
  _ => 'Recebido',
};

/// "Preciso de ajuda" and the requests already made on this order.
class HelpSection extends ConsumerWidget {
  const HelpSection({super.key, required this.orderId});

  final int orderId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final issues = ref.watch(orderIssuesProvider(orderId)).valueOrNull ?? const <OrderIssue>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final issue in issues)
          Card(
            key: Key('issue-${issue.id}'),
            child: ListTile(
              title: Text(issueStatusLabel(issue.status)),
              subtitle: Text(
                issue.resolution == null ? issue.description : '${issue.description}\n\nResposta: ${issue.resolution}',
              ),
              isThreeLine: issue.resolution != null,
            ),
          ),
        OutlinedButton.icon(
          key: const Key('order-help'),
          icon: const Icon(Icons.support_agent_outlined),
          label: const Text('Preciso de ajuda'),
          onPressed: () => showModalBottomSheet<void>(
            context: context,
            isScrollControlled: true,
            builder: (_) => HelpSheet(orderId: orderId),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'A nossa equipa responde o mais depressa possível.',
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }
}

class HelpSheet extends ConsumerStatefulWidget {
  const HelpSheet({super.key, required this.orderId});

  final int orderId;

  @override
  ConsumerState<HelpSheet> createState() => _HelpSheetState();
}

class _HelpSheetState extends ConsumerState<HelpSheet> {
  IssueCategory? _category;
  final _description = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  bool get _valid => _category != null && _description.text.trim().length >= 5;

  Future<void> _send() async {
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    setState(() => _sending = true);

    try {
      await ref.read(orderRepositoryProvider).openIssue(
        widget.orderId,
        category: _category!,
        description: _description.text,
      );
      ref.invalidate(orderIssuesProvider(widget.orderId));
      navigator.pop();
      messenger.showSnackBar(const SnackBar(content: Text('Recebemos o seu pedido de ajuda.')));
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Em que podemos ajudar?', style: Theme.of(context).textTheme.titleMedium),
            for (final category in IssueCategory.values)
              RadioListTile<IssueCategory>(
                key: Key('issue-${category.apiValue}'),
                dense: true,
                title: Text(category.label),
                value: category,
                groupValue: _category,
                onChanged: (v) => setState(() => _category = v),
              ),
            TextField(
              key: const Key('issue-description'),
              controller: _description,
              maxLength: 1000,
              maxLines: 3,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(labelText: 'Conte-nos o que aconteceu'),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                key: const Key('issue-send'),
                onPressed: _valid && !_sending ? _send : null,
                child: const Text('Enviar'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
