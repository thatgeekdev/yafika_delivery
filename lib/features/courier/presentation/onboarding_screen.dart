import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/session/session_controller.dart';
import '../../../core/widgets/theme_mode_widgets.dart';
import '../data/application_repository.dart';
import 'photo_picker.dart';

/// Application form: vehicle, plate and two photos. Also shown again after a rejection.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key, this.rejected});

  /// The rejected application, to show the reason above the form.
  final CourierApplication? rejected;

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  static final _plate = RegExp(r'^[A-Z0-9][A-Z0-9 -]{3,14}[A-Z0-9]$');

  final _plateController = TextEditingController();
  String _vehicle = 'mota';
  String? _documentPath;
  String? _facePath;
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _plateController.dispose();
    super.dispose();
  }

  Future<void> _pick(bool document) async {
    final source = await showModalBottomSheet<PhotoSource>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              key: const Key('photo-camera'),
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Tirar fotografia'),
              onTap: () => Navigator.of(context).pop(PhotoSource.camera),
            ),
            ListTile(
              key: const Key('photo-gallery'),
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Escolher da galeria'),
              onTap: () => Navigator.of(context).pop(PhotoSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null || !mounted) return;

    final path = await ref.read(photoPickerProvider).pick(source);
    if (path == null || !mounted) return;

    setState(() {
      if (document) {
        _documentPath = path;
      } else {
        _facePath = path;
      }
      _error = null;
    });
  }

  String? _validate() {
    if (vehicleNeedsPlate(_vehicle)) {
      final plate = _plateController.text.trim().toUpperCase();
      if (!_plate.hasMatch(plate)) return 'Indique a matrícula do veículo.';
    }
    if (_documentPath == null) return 'Envie a fotografia do documento de identificação.';
    if (_facePath == null) return 'Envie uma fotografia do seu rosto.';
    return null;
  }

  Future<void> _submit() async {
    final problem = _validate();
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      await ref.read(applicationRepositoryProvider).submit(
        vehicleType: _vehicle,
        plate: vehicleNeedsPlate(_vehicle) ? _plateController.text.trim().toUpperCase() : null,
        documentPhotoPath: _documentPath!,
        facePhotoPath: _facePath!,
      );
      ref.invalidate(courierApplicationProvider);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
      // Typically "already sent": show the real state.
      if (e.code == 'onboarding_already_submitted') ref.invalidate(courierApplicationProvider);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rejected = widget.rejected;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Seja entregador'),
        actions: [
          const ThemeModeButton(),
          IconButton(
            key: const Key('home-logout'),
            tooltip: 'Sair',
            icon: const Icon(Icons.logout_rounded),
            onPressed: () => ref.read(sessionControllerProvider.notifier).logout(),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (rejected != null)
            Card(
              color: theme.colorScheme.errorContainer,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'A candidatura anterior não foi aprovada.'
                  '${rejected.rejectionReason == null ? '' : ' Motivo: ${rejected.rejectionReason}'}'
                  ' Pode enviar de novo.',
                  key: const Key('application-rejected'),
                ),
              ),
            ),
          Text('Com que veículo vai entregar?', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final entry in courierVehicles.entries)
                ChoiceChip(
                  key: Key('vehicle-${entry.key}'),
                  label: Text(entry.value),
                  selected: _vehicle == entry.key,
                  onSelected: (_) => setState(() => _vehicle = entry.key),
                ),
            ],
          ),
          if (vehicleNeedsPlate(_vehicle)) ...[
            const SizedBox(height: 16),
            TextField(
              key: const Key('plate'),
              controller: _plateController,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(
                labelText: 'Matrícula',
                border: OutlineInputBorder(),
              ),
            ),
          ],
          const SizedBox(height: 16),
          _PhotoTile(
            keyName: 'document-photo',
            title: 'Documento de identificação',
            hint: 'Bilhete de identidade, passaporte ou carta de condução.',
            done: _documentPath != null,
            onTap: () => _pick(true),
          ),
          _PhotoTile(
            keyName: 'face-photo',
            title: 'Fotografia do rosto',
            hint: 'De frente, com boa luz.',
            done: _facePath != null,
            onTap: () => _pick(false),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                _error!,
                key: const Key('application-error'),
                style: TextStyle(color: theme.colorScheme.error),
              ),
            ),
          const SizedBox(height: 8),
          FilledButton(
            key: const Key('application-submit'),
            onPressed: _busy ? null : _submit,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: _busy
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Enviar candidatura'),
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Os seus documentos ficam guardados em segurança e só a equipa Yafika os vê.',
          ),
        ],
      ),
    );
  }
}

class _PhotoTile extends StatelessWidget {
  const _PhotoTile({
    required this.keyName,
    required this.title,
    required this.hint,
    required this.done,
    required this.onTap,
  });

  final String keyName;
  final String title;
  final String hint;
  final bool done;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        key: Key(keyName),
        leading: Icon(
          done ? Icons.check_circle_rounded : Icons.add_a_photo_outlined,
          color: done ? Colors.green : null,
        ),
        title: Text(title),
        subtitle: Text(done ? 'Fotografia escolhida. Toque para trocar.' : hint),
        onTap: onTap,
      ),
    );
  }
}
