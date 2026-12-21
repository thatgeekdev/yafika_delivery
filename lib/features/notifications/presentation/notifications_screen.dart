import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/format/dates.dart';
import '../../../core/router/app_router.dart';
import '../../../core/widgets/async_views.dart';
import '../data/notification_models.dart';
import '../data/notification_repository.dart';
import 'notification_providers.dart';

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  Future<void> _open(BuildContext context, WidgetRef ref, AppNotification n) async {
    final router = GoRouter.of(context);

    if (!n.isRead) {
      try {
        await ref.read(notificationRepositoryProvider).markRead(n.id);
      } catch (_) {
        // Reading it is still allowed when marking fails.
      }
      ref.invalidate(notificationsProvider);
      ref.invalidate(unreadNotificationsProvider);
    }

    if (n.orderId != null) {
      unawaited(router.push('${AppRoutes.orders}/${n.orderId}'));
    } else if (n.type == 'offer_received') {
      router.go(AppRoutes.home);
    }
  }

  Future<void> _readAll(WidgetRef ref) async {
    await ref.read(notificationRepositoryProvider).markAllRead();
    ref.invalidate(notificationsProvider);
    ref.invalidate(unreadNotificationsProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final page = ref.watch(notificationsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notificações'),
        actions: [
          if ((page.valueOrNull?.unreadCount ?? 0) > 0)
            TextButton(
              key: const Key('read-all'),
              onPressed: () => _readAll(ref),
              child: const Text('Marcar todas como lidas'),
            ),
        ],
      ),
      body: page.when(
        skipLoadingOnReload: true,
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(notificationsProvider)),
        data: (p) => p.items.isEmpty
            ? const Center(child: Text('Ainda não tem notificações.'))
            : RefreshIndicator(
                onRefresh: () => ref.refresh(notificationsProvider.future),
                child: ListView.separated(
                  itemCount: p.items.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final n = p.items[index];

                    return ListTile(
                      key: Key('notification-${n.id}'),
                      leading: Icon(
                        n.isRead ? Icons.notifications_none : Icons.notifications_active,
                        color: n.isRead ? null : Theme.of(context).colorScheme.primary,
                      ),
                      title: Text(
                        n.title,
                        style: TextStyle(fontWeight: n.isRead ? FontWeight.normal : FontWeight.w700),
                      ),
                      subtitle: Text('${n.body}\n${formatDateTime(n.createdAt)}'),
                      isThreeLine: true,
                      onTap: () => _open(context, ref, n),
                    );
                  },
                ),
              ),
      ),
    );
  }
}
