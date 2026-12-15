import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_flavor.dart';

/// Which app is running. Always overridden in `bootstrap()`.
final appFlavorProvider = Provider<AppFlavor>(
  (ref) => throw UnimplementedError(
    'appFlavorProvider must be overridden in bootstrap().',
  ),
);
