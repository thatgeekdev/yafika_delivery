import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/router/app_router.dart';
import '../../../core/widgets/async_views.dart';
import '../data/address_repository.dart';

/// "As minhas moradas". In pick mode, tapping one returns it to the caller.
class AddressesScreen extends ConsumerWidget {
  const AddressesScreen({super.key, this.pick = false});

  final bool pick;

  Future<void> _run(
    BuildContext context,
    WidgetRef ref,
    Future<void> Function() action,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await action();
      ref.invalidate(addressesProvider);
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final addresses = ref.watch(addressesProvider);

    return Scaffold(
      appBar: AppBar(title: Text(pick ? 'Escolher morada' : 'As minhas moradas')),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('add-address'),
        onPressed: () async {
          await context.push(AppRoutes.addressNew);
          ref.invalidate(addressesProvider);
        },
        icon: const Icon(Icons.add_location_alt_outlined),
        label: const Text('Nova morada'),
      ),
      body: addresses.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ErrorView(
          error: e,
          onRetry: () => ref.invalidate(addressesProvider),
        ),
        data: (list) => list.isEmpty
            ? const EmptyView(
                message: 'Ainda não guardou nenhuma morada.',
                icon: Icons.home_outlined,
              )
            : ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                itemCount: list.length,
                separatorBuilder: (_, _) => const Divider(),
                itemBuilder: (context, index) {
                  final a = list[index];

                  return ListTile(
                    key: Key('address-${a.id}'),
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      a.isDefault ? Icons.home : Icons.place_outlined,
                    ),
                    title: Text(a.isDefault ? '${a.label} · predefinida' : a.label),
                    subtitle: Text(a.summary),
                    onTap: pick ? () => context.pop(a) : null,
                    trailing: pick
                        ? null
                        : PopupMenuButton<String>(
                            key: Key('address-menu-${a.id}'),
                            onSelected: (value) => _run(context, ref, () {
                              final repo = ref.read(addressRepositoryProvider);
                              return value == 'default'
                                  ? repo.makeDefault(a.id)
                                  : repo.delete(a.id);
                            }),
                            itemBuilder: (_) => [
                              if (!a.isDefault)
                                const PopupMenuItem(
                                  value: 'default',
                                  child: Text('Tornar predefinida'),
                                ),
                              const PopupMenuItem(
                                value: 'delete',
                                child: Text('Apagar'),
                              ),
                            ],
                          ),
                  );
                },
              ),
      ),
    );
  }
}
