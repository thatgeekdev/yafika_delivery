import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:yafika_delivery/core/network/api_exception.dart';
import 'package:yafika_delivery/core/session/session_controller.dart';
import 'package:yafika_delivery/features/auth/data/auth_user.dart';

const testUser = AuthUser(
  id: 12,
  name: 'Maria Joaquina',
  phone: '+258841234567',
  status: 'active',
  roles: ['cliente'],
);

/// A session controller that never touches storage or the network.
class FakeSession extends SessionController {
  FakeSession(this.initial, {this.error});

  final SessionState initial;

  /// When set, login/register throw it.
  final ApiException? error;

  final List<Map<String, String>> calls = [];

  @override
  SessionState build() => initial;

  @override
  Future<void> login({required String phone, required String password}) async {
    calls.add({'action': 'login', 'phone': phone, 'password': password});
    if (error != null) throw error!;
    state = const SignedIn(testUser);
  }

  @override
  Future<void> register({
    required String name,
    required String phone,
    required String password,
    required String otpCode,
  }) async {
    calls.add({
      'action': 'register',
      'name': name,
      'phone': phone,
      'password': password,
      'otp_code': otpCode,
    });
    if (error != null) throw error!;
    state = const SignedIn(testUser);
  }

  @override
  Future<void> updateAvatar(String path) async {
    calls.add({'action': 'updateAvatar', 'path': path});
    if (error != null) throw error!;
    state = const SignedIn(AuthUser(
      id: 12,
      name: 'Maria Joaquina',
      phone: '+258841234567',
      status: 'active',
      roles: ['cliente'],
      avatarUrl: 'http://api.test/media/1/abcdef123456',
    ));
  }

  @override
  Future<void> removeAvatar() async {
    calls.add({'action': 'removeAvatar'});
    if (error != null) throw error!;
    state = const SignedIn(testUser);
  }

  @override
  Future<void> logout() async {
    calls.add({'action': 'logout'});
    state = const SignedOut();
  }
}

Override signedInSession() =>
    sessionControllerProvider.overrideWith(() => FakeSession(const SignedIn(testUser)));
