import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/location/location_service.dart';
import '../../../core/network/api_exception.dart';
import '../../auth/presentation/auth_widgets.dart';
import '../data/address_repository.dart';

/// New address. The reference point is mandatory: many streets in Beira have
/// no name or number, so the courier finds the place by it.
class AddressFormScreen extends ConsumerStatefulWidget {
  const AddressFormScreen({super.key});

  @override
  ConsumerState<AddressFormScreen> createState() => _AddressFormScreenState();
}

class _AddressFormScreenState extends ConsumerState<AddressFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _label = TextEditingController(text: 'Casa');
  final _neighborhood = TextEditingController();
  final _reference = TextEditingController();
  final _instructions = TextEditingController();

  GeoPoint? _point;
  bool _locating = false;
  bool _saving = false;
  String? _error;
  Map<String, List<String>> _fieldErrors = const {};

  @override
  void dispose() {
    _label.dispose();
    _neighborhood.dispose();
    _reference.dispose();
    _instructions.dispose();
    super.dispose();
  }

  String? _field(String name) {
    final messages = _fieldErrors[name];
    return messages == null || messages.isEmpty ? null : messages.first;
  }

  Future<void> _locate() async {
    setState(() {
      _locating = true;
      _error = null;
    });

    try {
      final point = await ref.read(locationServiceProvider).current();
      if (mounted) setState(() => _point = point);
    } on LocationException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _save() async {
    if (_saving) return;

    if (!_formKey.currentState!.validate()) return;
    if (_point == null) {
      setState(() => _error = 'Toque em "Usar a minha localização" para marcar o ponto.');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
      _fieldErrors = const {};
    });

    try {
      await ref.read(addressRepositoryProvider).create(
        NewAddress(
          label: _label.text.trim(),
          neighborhood: _neighborhood.text.trim(),
          referencePoint: _reference.text.trim(),
          instructions: _instructions.text.trim(),
          latitude: _point!.latitude,
          longitude: _point!.longitude,
        ),
      );
      if (mounted) context.pop();
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _fieldErrors = e.fieldErrors;
        });
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final point = _point;

    return AuthScaffold(
      title: 'Nova morada',
      subtitle: 'Estando no local da entrega, marque o ponto e descreva como chegar.',
      children: [
        if (_error != null) ErrorBanner(_error!),
        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                key: const Key('address-label'),
                controller: _label,
                textInputAction: TextInputAction.next,
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Dê um nome à morada.' : null,
                decoration: InputDecoration(
                  labelText: 'Nome (Casa, Trabalho...)',
                  errorText: _field('label'),
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                key: const Key('address-neighborhood'),
                controller: _neighborhood,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                validator: (v) =>
                    (v == null || v.trim().length < 2) ? 'Indique o bairro.' : null,
                decoration: InputDecoration(
                  labelText: 'Bairro',
                  errorText: _field('neighborhood'),
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                key: const Key('address-reference'),
                controller: _reference,
                textInputAction: TextInputAction.next,
                minLines: 2,
                maxLines: 3,
                validator: (v) => (v == null || v.trim().length < 3)
                    ? 'Indique um ponto de referência para o entregador encontrar a morada.'
                    : null,
                decoration: InputDecoration(
                  labelText: 'Ponto de referência',
                  hintText: 'Ex.: portão azul, em frente à escola',
                  errorText: _field('reference_point'),
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                key: const Key('address-instructions'),
                controller: _instructions,
                decoration: const InputDecoration(
                  labelText: 'Instruções (opcional)',
                  hintText: 'Ex.: ligar ao chegar',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          key: const Key('use-location'),
          onPressed: _locating ? null : _locate,
          icon: _locating
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Icon(point == null ? Icons.my_location : Icons.check_circle),
          label: Text(
            point == null ? 'Usar a minha localização' : 'Localização marcada',
          ),
        ),
        const SizedBox(height: 24),
        FilledButton(
          key: const Key('address-save'),
          onPressed: _saving ? null : _save,
          child: const Text('Guardar morada'),
        ),
      ],
    );
  }
}
