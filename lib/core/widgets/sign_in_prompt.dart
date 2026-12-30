import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../router/app_router.dart';
import '../theme/app_colors.dart';

/// Convite a entrar, para os separadores que precisam de conta (visitantes).
class SignInPrompt extends StatelessWidget {
  const SignInPrompt({
    super.key,
    required this.message,
    this.icon = Icons.lock_outline_rounded,
  });

  final String message;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 84,
              height: 84,
              decoration: const BoxDecoration(
                gradient: AppColors.brandGradient,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: Colors.white, size: 40),
            ),
            const SizedBox(height: 20),
            Text(
              message,
              key: const Key('sign-in-prompt-message'),
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 20),
            FilledButton(
              key: const Key('sign-in-prompt-login'),
              onPressed: () => context.push(AppRoutes.login),
              child: const Text('Entrar'),
            ),
            TextButton(
              key: const Key('sign-in-prompt-register'),
              onPressed: () => context.push(AppRoutes.register),
              child: const Text('Criar conta'),
            ),
          ],
        ),
      ),
    );
  }
}
