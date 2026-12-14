import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/router/app_router.dart';
import '../data/auth_repository.dart';
import 'auth_widgets.dart';

/// Two steps: phone → code + new password.
class ResetPasswordScreen extends ConsumerStatefulWidget {
  const ResetPasswordScreen({super.key});

  @override
  ConsumerState<ResetPasswordScreen> createState() =>
      _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends ConsumerState<ResetPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _resendKey = GlobalKey<ResendCodeButtonState>();
  final _phone = TextEditingController();
  final _code = TextEditingController();
  final _password = TextEditingController();

  OtpRequested? _otp;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _phone.dispose();
    _code.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _sendCode() async {
    final otp = await ref
        .read(authRepositoryProvider)
        .requestOtp(_phone.text.trim(), OtpPurpose.resetPassword);
    if (!mounted) return;
    setState(() => _otp = otp);
    _resendKey.currentState?.restart(otp.resendIn);
  }

  Future<void> _submit() async {
    if (_busy || !_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      if (_otp == null) {
        await _sendCode();
      } else {
        await ref
            .read(authRepositoryProvider)
            .resetPassword(
              phone: _phone.text.trim(),
              otpCode: _code.text.trim(),
              password: _password.text,
            );
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Palavra-passe alterada. Já pode entrar.'),
          ),
        );
        context.go(AppRoutes.login);
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resend() async {
    try {
      await _sendCode();
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final otp = _otp;

    return AuthScaffold(
      title: 'Recuperar palavra-passe',
      subtitle: otp == null
          ? 'Indique o telefone da sua conta. Se existir, enviamos um código.'
          : 'Escreva o código recebido e escolha a nova palavra-passe.',
      children: [
        if (_error != null) ErrorBanner(_error!),
        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                key: const Key('reset-phone'),
                controller: _phone,
                enabled: otp == null,
                keyboardType: TextInputType.phone,
                validator: AuthValidators.phone,
                decoration: const InputDecoration(
                  labelText: 'Telefone',
                  hintText: '84 123 4567',
                  prefixText: '+258 ',
                ),
              ),
              if (otp != null) ...[
                const SizedBox(height: 16),
                TextFormField(
                  key: const Key('reset-code'),
                  controller: _code,
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  validator: AuthValidators.otp,
                  decoration: const InputDecoration(
                    labelText: 'Código de 6 dígitos',
                    counterText: '',
                  ),
                ),
                const SizedBox(height: 16),
                PasswordField(
                  key: const Key('reset-password'),
                  controller: _password,
                  label: 'Nova palavra-passe',
                  validator: AuthValidators.password,
                  textInputAction: TextInputAction.done,
                  onSubmitted: _submit,
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 24),
        FilledButton(
          key: const Key('reset-submit'),
          onPressed: _busy ? null : _submit,
          child: Text(otp == null ? 'Enviar código' : 'Guardar palavra-passe'),
        ),
        if (otp != null)
          ResendCodeButton(
            key: _resendKey,
            cooldownSeconds: otp.resendIn,
            onResend: _resend,
          ),
      ],
    );
  }
}
