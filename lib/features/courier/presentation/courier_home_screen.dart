import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/format/money.dart';
import '../../../core/location/location_service.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/router/app_router.dart';
import '../../../core/session/session_controller.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/async_views.dart';
import '../../../core/widgets/theme_mode_widgets.dart';
import '../data/courier_models.dart';
import '../data/courier_repository.dart';
import 'courier_providers.dart';

/// Home of the courier app: online switch, offers and the delivery in progress.
class CourierHomeScreen extends ConsumerStatefulWidget {
  const CourierHomeScreen({super.key});

  @override
  ConsumerState<CourierHomeScreen> createState() => _CourierHomeScreenState();
}

class _CourierHomeScreenState extends ConsumerState<CourierHomeScreen> {
  Timer? _refresh;
  Timer? _location;
  bool _busy = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    _refresh = Timer.periodic(courierRefreshInterval, (_) => _reload());
    _location = Timer.periodic(courierLocationInterval, (_) => _sendLocation());
  }

  @override
  void dispose() {
    _refresh?.cancel();
    _location?.cancel();
    super.dispose();
  }

  void _reload() {
    if (!mounted) return;
    ref.invalidate(courierStatusProvider);
    ref.invalidate(courierOffersProvider);
    ref.invalidate(activeDeliveryProvider);
  }

  /// Sends the position while online. A failure is shown quietly; the next try is in 30 s.
  Future<void> _sendLocation({bool force = false}) async {
    final status = ref.read(courierStatusProvider).valueOrNull;
    if (!force && (status == null || !status.online)) return;

    try {
      final point = await ref.read(locationServiceProvider).current();
      await ref
          .read(courierRepositoryProvider)
          .sendLocation(point.latitude, point.longitude);
      if (mounted && _message != null) setState(() => _message = null);
    } on LocationException catch (e) {
      if (mounted) setState(() => _message = e.message);
    } on ApiException catch (e) {
      if (mounted && !e.isConnectivityProblem) setState(() => _message = e.message);
    }
  }

  Future<void> _toggle(bool online) async {
    setState(() {
      _busy = true;
      _message = null;
    });

    try {
      await ref.read(courierRepositoryProvider).setOnline(online);
      ref.invalidate(courierStatusProvider);
      if (online) unawaited(_sendLocation(force: true));
    } on ApiException catch (e) {
      if (mounted) setState(() => _message = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _answer(CourierOffer offer, {required bool accept}) async {
    setState(() {
      _busy = true;
      _message = null;
    });

    try {
      final repo = ref.read(courierRepositoryProvider);
      if (accept) {
        await repo.acceptOffer(offer.id);
      } else {
        await repo.declineOffer(offer.id);
      }
      _reload();
      if (accept && mounted) context.go(AppRoutes.activeDelivery);
    } on ApiException catch (e) {
      if (mounted) setState(() => _message = e.message);
      _reload();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = ref.watch(courierStatusProvider);
    final offers = ref.watch(courierOffersProvider);
    final active = ref.watch(activeDeliveryProvider);
    final cash = ref.watch(courierCashProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Yafika Entregador'),
        actions: [
          IconButton(
            key: const Key('courier-earnings'),
            tooltip: 'Ganhos',
            icon: const Icon(Icons.payments_outlined),
            onPressed: () => context.go(AppRoutes.earnings),
          ),
          const ThemeModeButton(),
          IconButton(
            key: const Key('home-logout'),
            tooltip: 'Sair',
            icon: const Icon(Icons.logout_rounded),
            onPressed: () => ref.read(sessionControllerProvider.notifier).logout(),
          ),
        ],
      ),
      body: status.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ErrorView(
          error: e,
          onRetry: () => ref.invalidate(courierStatusProvider),
        ),
        data: (s) => RefreshIndicator(
          onRefresh: () async => _reload(),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _OnlineCard(
                online: s.online,
                child: SwitchListTile(
                  key: const Key('courier-online'),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 8,
                  ),
                  title: Text(
                    s.online ? 'Está online' : 'Está offline',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: s.online ? Colors.white : null,
                    ),
                  ),
                  subtitle: Text(
                    s.online
                        ? 'Pode receber entregas.'
                        : 'Fique online para receber entregas.',
                    style: TextStyle(color: s.online ? Colors.white70 : null),
                  ),
                  value: s.online,
                  thumbColor: WidgetStatePropertyAll(
                    s.online ? Colors.white : null,
                  ),
                  trackColor: WidgetStateProperty.resolveWith(
                    (states) => states.contains(WidgetState.selected)
                        ? AppColors.gold
                        : null,
                  ),
                  onChanged: _busy ? null : _toggle,
                ),
              ),
              if (_message != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    _message!,
                    key: const Key('courier-message'),
                    style: TextStyle(color: Theme.of(context).colorScheme.error),
                  ),
                ),
              if (cash.valueOrNull case final info? when info.heldMinor > 0)
                _CashCard(info: info),
              const SizedBox(height: 8),
              switch (active) {
                AsyncData(value: final delivery?) => _ActiveCard(delivery: delivery),
                _ => const SizedBox.shrink(),
              },
              if (offers.valueOrNull case final list? when list.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text('Ofertas', style: Theme.of(context).textTheme.titleMedium),
                for (final offer in list)
                  OfferCard(
                    key: ValueKey('offer-${offer.id}'),
                    offer: offer,
                    busy: _busy,
                    onAccept: () => _answer(offer, accept: true),
                    onDecline: () => _answer(offer, accept: false),
                    onExpired: _reload,
                  ),
              ] else if (s.online && active.valueOrNull == null) ...[
                const SizedBox(height: 48),
                const EmptyView(
                  message: 'À espera de entregas. Fique com a app aberta.',
                  icon: Icons.hourglass_empty_rounded,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Cartão grande do estado: degradé da marca quando está online, neutro quando não.
class _OnlineCard extends StatelessWidget {
  const _OnlineCard({required this.online, required this.child});

  final bool online;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      decoration: BoxDecoration(
        gradient: online ? AppColors.brandGradient : null,
        color: online
            ? null
            : Theme.of(context).colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(24),
        border: online
            ? null
            : Border.all(color: Theme.of(context).colorScheme.outlineVariant),
        boxShadow: online ? AppColors.softShadow : null,
      ),
      child: Material(type: MaterialType.transparency, child: child),
    );
  }
}

class _CashCard extends StatelessWidget {
  const _CashCard({required this.info});

  final CashInfo info;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: info.overLimit ? Theme.of(context).colorScheme.errorContainer : null,
      child: ListTile(
        key: const Key('courier-cash'),
        leading: const Icon(Icons.account_balance_wallet_outlined),
        title: Text('Numerário consigo: ${formatMoney(info.heldMinor)}'),
        subtitle: Text(
          info.overLimit
              ? 'Entregue o dinheiro à Yafika para voltar a receber entregas em numerário.'
              : 'Entregue-o à Yafika quando combinado.',
        ),
      ),
    );
  }
}

class _ActiveCard extends StatelessWidget {
  const _ActiveCard({required this.delivery});

  final ActiveDelivery delivery;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Theme.of(context).colorScheme.primaryContainer,
      child: ListTile(
        key: const Key('courier-active'),
        leading: const Icon(Icons.delivery_dining_rounded),
        title: Text('Entrega em curso · ${delivery.orderNumber}'),
        subtitle: Text(deliveryStepLabel(delivery.status)),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () => context.go(AppRoutes.activeDelivery),
      ),
    );
  }
}

String deliveryStepLabel(String status) => switch (status) {
  DeliveryStep.assigned => 'A caminho da loja',
  DeliveryStep.atStore => 'Na loja, à espera do pedido',
  DeliveryStep.pickedUp => 'A caminho do cliente',
  DeliveryStep.atDestination => 'No cliente',
  DeliveryStep.delivered => 'Entregue',
  DeliveryStep.failed => 'Não entregue',
  _ => 'Em curso',
};

/// An offer with a countdown. Ticks once a second and calls [onExpired] at zero.
class OfferCard extends StatefulWidget {
  const OfferCard({
    super.key,
    required this.offer,
    required this.busy,
    required this.onAccept,
    required this.onDecline,
    required this.onExpired,
    this.clock = DateTime.now,
  });

  final CourierOffer offer;
  final bool busy;
  final VoidCallback onAccept;
  final VoidCallback onDecline;
  final VoidCallback onExpired;
  final DateTime Function() clock;

  @override
  State<OfferCard> createState() => _OfferCardState();
}

class _OfferCardState extends State<OfferCard> {
  Timer? _tick;
  bool _expiredReported = false;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {});
      if (widget.offer.secondsLeft(widget.clock()) == 0 && !_expiredReported) {
        _expiredReported = true;
        widget.onExpired();
      }
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final offer = widget.offer;
    final left = offer.secondsLeft(widget.clock());
    final expired = left == 0;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    offer.storeName,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                Chip(
                  key: const Key('offer-countdown'),
                  label: Text(expired ? 'Expirou' : '${left}s'),
                ),
              ],
            ),
            Text('Levantar: ${offer.storeAddress}'),
            Text('Entregar em: ${offer.neighborhood}'),
            if (offer.distanceMetres > 0)
              Text('Distância: ${(offer.distanceMetres / 1000).toStringAsFixed(1)} km'),
            const SizedBox(height: 8),
            Text(
              'Ganha ${formatMoney(offer.courierAmountMinor, currency: offer.currency)}',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
            if (offer.isCash)
              Text(
                'Cobrar ao cliente: ${formatMoney(offer.collectCashMinor, currency: offer.currency)}'
                '${offer.collectsDeliveryOnly ? ' (só a entrega)' : ''}',
                key: const Key('offer-cash'),
              ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    key: const Key('offer-decline'),
                    onPressed: widget.busy || expired ? null : widget.onDecline,
                    child: const Text('Recusar'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    key: const Key('offer-accept'),
                    onPressed: widget.busy || expired ? null : widget.onAccept,
                    child: const Text('Aceitar'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
