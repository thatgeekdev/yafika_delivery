import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

/// Abre um endereço web no navegador do telemóvel (comprovativos, por exemplo).
abstract interface class UrlOpener {
  Future<bool> open(String url);
}

class ExternalUrlOpener implements UrlOpener {
  @override
  Future<bool> open(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null || !(uri.isScheme('https') || uri.isScheme('http'))) {
      return Future.value(false);
    }

    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}

/// Substituível nos testes.
final urlOpenerProvider = Provider<UrlOpener>((ref) => ExternalUrlOpener());
