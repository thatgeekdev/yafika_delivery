import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/session/session_controller.dart';
import '../data/auth_repository.dart';
import 'auth_widgets.dart';

/// Two steps on one screen: name + phone → code + password.
class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _resendKey = GlobalKey<ResendCodeButtonState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _code = TextEditingController();
  final _password = TextEditingController();

  OtpRequested? _otp;
  bool _busy = false;
  String? _error;
  Map<String, List<String>> _fieldErrors = const {};

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _code.dispose();
    _password.dispose();
    super.dispose();
  }

  String? _field(String name) {
    final messages = _fieldErrors[name];
    return messages == null || messages.isEmpty ? null : messages.first;
  }

  Future<void> _sendCode() async {
    final otp = await ref
        .read(authRepositoryProvider)
        .requestOtp(_phone.text.trim(), OtpPurpose.register);
    if (!mounted) return;
    setState(() => _otp = otp);
    _resendKey.currentState?.restart(otp.resendIn);
  }

  Future<void> _submit() async {
    if (_busy || !_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
      _fieldErrors = const {};
    });

    try {
      if (_otp == null) {
        await _sendCode();
      } else {
        await ref
            .read(sessionControllerProvider.notifier)
            .register(
              name: _name.text.trim(),
              phone: _phone.text.trim(),
              password: _password.text,
              otpCode: _code.text.trim(),
            );
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _fieldErrors = e.fieldErrors;
        });
      }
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
      title: 'Criar conta',
      subtitle: otp == null
          ? 'Enviamos um código por SMS para confirmar o seu número.'
          : 'Escreva o código que enviámos para ${otp.maskedPhone}.',
      children: [
        if (_error != null) ErrorBanner(_error!),
        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                key: const Key('register-name'),
                controller: _name,
                enabled: otp == null,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                validator: AuthValidators.name,
                decoration: InputDecoration(
                  labelText: 'Nome',
                  errorText: _field('name'),
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                key: const Key('register-phone'),
                controller: _phone,
                enabled: otp == null,
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.done,
                validator: AuthValidators.phone,
                decoration: InputDecoration(
                  labelText: 'Telefone',
                  hintText: '84 123 4567',
                  prefixText: '+258 ',
                  errorText: _field('phone'),
                ),
              ),
              if (otp != null) ...[
                const SizedBox(height: 16),
                TextFormField(
                  key: const Key('register-code'),
                  controller: _code,
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  textInputAction: TextInputAction.next,
                  validator: AuthValidators.otp,
                  decoration: InputDecoration(
                    labelText: 'Código de 6 dígitos',
                    counterText: '',
                    errorText: _field('otp_code'),
                  ),
                ),
                const SizedBox(height: 16),
                PasswordField(
                  key: const Key('register-password'),
                  controller: _password,
                  label: 'Palavra-passe',
                  validator: AuthValidators.password,
                  errorText: _field('password'),
                  textInputAction: TextInputAction.done,
                  onSubmitted: _submit,
                ),
                const SizedBox(height: 4),
                Text(
                  'Mínimo 8 caracteres, com letras e números.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 24),
        FilledButton(
          key: const Key('register-submit'),
          onPressed: _busy ? null : _submit,
          child: _busy
              ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(otp == null ? 'Enviar código' : 'Criar conta'),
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
