import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/format/money.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/router/app_router.dart';
import '../../../core/widgets/async_views.dart';
import '../data/courier_models.dart';
import '../data/courier_repository.dart';
import 'courier_home_screen.dart' show deliveryStepLabel;
import 'courier_providers.dart';

/// The delivery in progress, with the next step as the main button.
class ActiveDeliveryScreen extends ConsumerStatefulWidget {
  const ActiveDeliveryScreen({super.key});

  @override
  ConsumerState<ActiveDeliveryScreen> createState() => _ActiveDeliveryScreenState();
}

class _ActiveDeliveryScreenState extends ConsumerState<ActiveDeliveryScreen> {
  final _code = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function(CourierRepository repo) action) async {
    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      await action(ref.read(courierRepositoryProvider));
      ref.invalidate(activeDeliveryProvider);
      ref.invalidate(courierCashProvider);
    } on ApiException catch (e) {
      final left = e.details['attempts_left'];
      if (mounted) {
        setState(() => _error = left == null ? e.message : '${e.message} Restam $left tentativas.');
      }
      ref.invalidate(activeDeliveryProvider);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _complete(ActiveDelivery delivery) async {
    final code = _code.text.trim();
    if (!RegExp(r'^\d{4}$').hasMatch(code)) {
      setState(() => _error = 'O código tem 4 dígitos. Peça-o ao cliente.');
      return;
    }

    await _run((repo) => repo.complete(delivery.id, code));

    if (!mounted || _error != null) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Entrega concluída. Bom trabalho!')),
    );
    context.go(AppRoutes.home);
  }

  Future<void> _fail(ActiveDelivery delivery) async {
    final result = await showModalBottomSheet<({String reason, String? note})>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _FailSheet(),
    );
    if (result == null || !mounted) return;

    await _run((repo) => repo.fail(delivery.id, result.reason, note: result.note));

    if (!mounted || _error != null) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Registado. A Yafika vai tratar do pedido.')),
    );
    context.go(AppRoutes.home);
  }

  @override
  Widget build(BuildContext context) {
    final active = ref.watch(activeDeliveryProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Entrega em curso')),
      body: active.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ErrorView(
          error: e,
          onRetry: () => ref.invalidate(activeDeliveryProvider),
        ),
        data: (delivery) => delivery == null
            ? Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Não tem nenhuma entrega em curso.'),
                    const SizedBox(height: 12),
                    FilledButton(
                      key: const Key('delivery-back'),
                      onPressed: () => context.go(AppRoutes.home),
                      child: const Text('Voltar'),
                    ),
                  ],
                ),
              )
            : _body(context, delivery),
      ),
    );
  }

  Widget _body(BuildContext context, ActiveDelivery delivery) {
    final theme = Theme.of(context);

    return RefreshIndicator(
      onRefresh: () => ref.refresh(activeDeliveryProvider.future),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(delivery.orderNumber, style: theme.textTheme.titleLarge),
          Text(
            deliveryStepLabel(delivery.status),
            key: const Key('delivery-step'),
            style: theme.textTheme.titleMedium?.copyWith(color: theme.colorScheme.primary),
          ),
          const SizedBox(height: 16),
          _Place(
            title: 'Loja',
            lines: [delivery.storeName, delivery.storeAddress],
            latitude: delivery.storeLatitude,
            longitude: delivery.storeLongitude,
            emphasised: !delivery.goingToCustomer,
            keyPrefix: 'store',
          ),
          _Place(
            title: 'Cliente',
            lines: [
              if (delivery.customerName != null) delivery.customerName!,
              delivery.neighborhood,
              if (delivery.referencePoint.isNotEmpty) 'Ponto de referência: ${delivery.referencePoint}',
              if (delivery.instructions != null && delivery.instructions!.isNotEmpty)
                'Indicações: ${delivery.instructions}',
            ],
            latitude: delivery.destinationLatitude,
            longitude: delivery.destinationLongitude,
            emphasised: delivery.goingToCustomer,
            keyPrefix: 'customer',
            phone: delivery.customerPhone,
          ),
          Card(
            child: ListTile(
              title: Text(
                'Ganha ${formatMoney(delivery.courierAmountMinor, currency: delivery.currency)}',
              ),
              subtitle: delivery.collectCashMinor > 0
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Cobrar ao cliente: ${formatMoney(delivery.collectCashMinor, currency: delivery.currency)}',
                          key: const Key('delivery-cash'),
                        ),
                        if (delivery.collectsDeliveryOnly)
                          const Text(
                            'Só a entrega, em numerário. Os produtos o cliente já pagou à loja.',
                            key: Key('delivery-cash-scope'),
                          ),
                      ],
                    )
                  : const Text('Já pago. Não cobre nada ao cliente.'),
            ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                _error!,
                key: const Key('delivery-error'),
                style: TextStyle(color: theme.colorScheme.error),
              ),
            ),
          const SizedBox(height: 8),
          ..._actions(delivery),
        ],
      ),
    );
  }

  List<Widget> _actions(ActiveDelivery delivery) {
    switch (delivery.status) {
      case DeliveryStep.assigned:
        return [
          _primary(
            'delivery-arrived-store',
            'Cheguei à loja',
            () => _run((repo) => repo.arrivedAtStore(delivery.id)),
          ),
        ];
      case DeliveryStep.atStore:
        return [
          if (!delivery.orderReady)
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Text(
                'A loja ainda está a preparar o pedido. O botão abre quando estiver pronto.',
                key: Key('delivery-not-ready'),
              ),
            ),
          _primary(
            'delivery-picked-up',
            'Recolhi o pedido',
            delivery.orderReady ? () => _run((repo) => repo.pickedUp(delivery.id)) : null,
          ),
        ];
      case DeliveryStep.pickedUp:
        return [
          _primary(
            'delivery-arrived-destination',
            'Cheguei ao cliente',
            () => _run((repo) => repo.arrivedAtDestination(delivery.id)),
          ),
          _failButton(delivery),
        ];
      case DeliveryStep.atDestination:
        return [
          const Text('Peça ao cliente o código de 4 dígitos.'),
          const SizedBox(height: 8),
          TextField(
            key: const Key('delivery-code'),
            controller: _code,
            keyboardType: TextInputType.number,
            maxLength: 4,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineMedium,
            decoration: const InputDecoration(
              labelText: 'Código do cliente',
              counterText: '',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          _primary('delivery-complete', 'Confirmar entrega', () => _complete(delivery)),
          _failButton(delivery),
        ];
      default:
        return const [];
    }
  }

  Widget _primary(String key, String label, VoidCallback? onPressed) {
    return SizedBox(
      width: double.infinity,
      child: FilledButton(
        key: Key(key),
        onPressed: _busy ? null : onPressed,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: _busy
              ? const SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(label),
        ),
      ),
    );
  }

  Widget _failButton(ActiveDelivery delivery) {
    return TextButton(
      key: const Key('delivery-fail'),
      onPressed: _busy ? null : () => _fail(delivery),
      child: const Text('Não consegui entregar'),
    );
  }
}

class _Place extends ConsumerWidget {
  const _Place({
    required this.title,
    required this.lines,
    required this.latitude,
    required this.longitude,
    required this.emphasised,
    required this.keyPrefix,
    this.phone,
  });

  final String title;
  final List<String> lines;
  final double? latitude;
  final double? longitude;
  final bool emphasised;
  final String keyPrefix;
  final String? phone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);

    return Card(
      shape: emphasised
          ? RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: theme.colorScheme.primary, width: 2),
            )
          : null,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            for (final line in lines) Text(line),
            Wrap(
              spacing: 8,
              children: [
                if (latitude != null && longitude != null)
                  TextButton.icon(
                    key: Key('$keyPrefix-navigate'),
                    icon: const Icon(Icons.navigation_outlined),
                    label: const Text('Abrir navegação'),
                    onPressed: () =>
                        ref.read(mapLauncherProvider).open(latitude!, longitude!),
                  ),
                if (phone != null)
                  TextButton.icon(
                    key: Key('$keyPrefix-call'),
                    icon: const Icon(Icons.call_outlined),
                    label: const Text('Ligar'),
                    onPressed: () => ref.read(phoneLauncherProvider).call(phone!),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _FailSheet extends StatefulWidget {
  const _FailSheet();

  @override
  State<_FailSheet> createState() => _FailSheetState();
}

class _FailSheetState extends State<_FailSheet> {
  static const reasons = {
    'customer_absent': 'Cliente ausente',
    'wrong_address': 'Morada errada',
    'customer_refused': 'Cliente recusou',
    'other': 'Outro motivo',
  };

  String? _reason;
  final _note = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _submit() {
    final note = _note.text.trim();
    if (_reason == null) {
      setState(() => _error = 'Escolha o motivo.');
      return;
    }
    if (_reason == 'other' && note.length < 3) {
      setState(() => _error = 'Explique em poucas palavras o que aconteceu.');
      return;
    }
    Navigator.of(context).pop((reason: _reason!, note: note.isEmpty ? null : note));
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        16,
        16,
        16 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Porque não entregou?', style: Theme.of(context).textTheme.titleMedium),
            for (final entry in reasons.entries)
              RadioListTile<String>(
                key: Key('fail-${entry.key}'),
                value: entry.key,
                groupValue: _reason,
                onChanged: (v) => setState(() {
                  _reason = v;
                  _error = null;
                }),
                title: Text(entry.value),
              ),
            TextField(
              key: const Key('fail-note'),
              controller: _note,
              maxLength: 500,
              decoration: const InputDecoration(labelText: 'Nota (opcional)'),
            ),
            if (_error != null)
              Text(
                _error!,
                key: const Key('fail-error'),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                key: const Key('fail-submit'),
                onPressed: _submit,
                child: const Text('Registar'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
