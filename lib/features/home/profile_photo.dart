import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_exception.dart';
import '../../core/session/session_controller.dart';
import '../../core/widgets/user_avatar.dart';
import '../courier/presentation/photo_picker.dart';

/// The profile photo in the account header: tap to take a photo, choose one
/// from the gallery or remove it. The server crops it to a square.
class ProfilePhotoButton extends ConsumerStatefulWidget {
  const ProfilePhotoButton({super.key, required this.name, this.avatarUrl});

  final String name;
  final String? avatarUrl;

  @override
  ConsumerState<ProfilePhotoButton> createState() => _ProfilePhotoButtonState();
}

enum _Action { camera, gallery, remove }

class _ProfilePhotoButtonState extends ConsumerState<ProfilePhotoButton> {
  bool _busy = false;

  Future<void> _choose() async {
    if (_busy) return;

    final hasPhoto = (widget.avatarUrl ?? '').isNotEmpty;
    final action = await showModalBottomSheet<_Action>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              key: const Key('profile-photo-camera'),
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Tirar fotografia'),
              onTap: () => Navigator.of(context).pop(_Action.camera),
            ),
            ListTile(
              key: const Key('profile-photo-gallery'),
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Escolher da galeria'),
              onTap: () => Navigator.of(context).pop(_Action.gallery),
            ),
            if (hasPhoto)
              ListTile(
                key: const Key('profile-photo-remove'),
                leading: const Icon(Icons.delete_outline_rounded),
                title: const Text('Remover foto'),
                onTap: () => Navigator.of(context).pop(_Action.remove),
              ),
          ],
        ),
      ),
    );
    if (action == null || !mounted) return;

    final session = ref.read(sessionControllerProvider.notifier);

    String? path;
    if (action != _Action.remove) {
      try {
        path = await ref
            .read(photoPickerProvider)
            .pick(action == _Action.camera ? PhotoSource.camera : PhotoSource.gallery);
      } catch (_) {
        _say('Não foi possível abrir a câmara ou a galeria. Verifique as permissões da app.');
        return;
      }
      if (path == null || !mounted) return;
    }

    setState(() => _busy = true);
    try {
      if (path == null) {
        await session.removeAvatar();
        _say('Foto removida.');
      } else {
        await session.updateAvatar(path);
        _say('Foto atualizada.');
      }
    } on ApiException catch (e) {
      _say(e.message);
    } catch (_) {
      _say('Não foi possível guardar a foto. Tente outra vez.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _say(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Foto de perfil. Toque para mudar.',
      child: GestureDetector(
        key: const Key('profile-photo'),
        onTap: _choose,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            UserAvatar(name: widget.name, avatarUrl: widget.avatarUrl, radius: 30),
            if (_busy)
              const Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(color: Colors.black38, shape: BoxShape.circle),
                  child: Padding(
                    padding: EdgeInsets.all(18),
                    child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                  ),
                ),
              ),
            Positioned(
              right: -4,
              bottom: -4,
              child: Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.black12),
                ),
                child: const Icon(Icons.photo_camera_rounded, size: 14, color: Colors.black87),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
