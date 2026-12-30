import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/data/auth_repository.dart';
import '../../features/auth/data/auth_user.dart';
import '../network/api_exception.dart';

/// Where the user stands: we do not know yet, signed out, or signed in.
sealed class SessionState {
  const SessionState();
}

class SessionLoading extends SessionState {
  const SessionLoading();
}

class SignedOut extends SessionState {
  const SignedOut();
}

class SignedIn extends SessionState {
  const SignedIn(this.user);

  final AuthUser user;
}

/// The single source of truth for "is someone signed in?". The router and the
/// screens listen to it; the network layer calls [expire] on a 401.
class SessionController extends Notifier<SessionState> {
  @override
  SessionState build() {
    Future.microtask(restore);
    return const SessionLoading();
  }

  AuthRepository get _auth => ref.read(authRepositoryProvider);

  /// On app start: validates the stored token. Offline at launch keeps the
  /// user out of the login screen only when there is a token to retry with,
  /// so we treat a connectivity failure as signed out and let them retry.
  Future<void> restore() async {
    try {
      final user = await _auth.restore();
      state = user == null ? const SignedOut() : SignedIn(user);
    } on ApiException {
      state = const SignedOut();
    }
  }

  Future<void> login({required String phone, required String password}) async {
    final user = await _auth.login(phone: phone, password: password);
    state = SignedIn(user);
  }

  Future<void> register({
    required String name,
    required String phone,
    required String password,
    required String otpCode,
  }) async {
    final user = await _auth.register(
      name: name,
      phone: phone,
      password: password,
      otpCode: otpCode,
    );
    state = SignedIn(user);
  }

  Future<void> logout() async {
    await _auth.logout();
    state = const SignedOut();
  }

  /// Changes the profile photo and keeps the signed-in user up to date.
  /// Failures (too big, not an image, offline) are thrown as [ApiException].
  Future<void> updateAvatar(String path) async {
    final user = await _auth.uploadAvatar(path);
    state = SignedIn(user);
  }

  Future<void> removeAvatar() async {
    final user = await _auth.removeAvatar();
    state = SignedIn(user);
  }

  /// The server rejected our token (revoked, expired, suspended).
  void expire() => state = const SignedOut();
}

final sessionControllerProvider =
    NotifierProvider<SessionController, SessionState>(SessionController.new);
