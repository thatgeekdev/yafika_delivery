import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/config_providers.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/network/auth_interceptor.dart';
import '../../../core/network/network_providers.dart';
import '../../../core/session/token_store.dart';
import 'auth_user.dart';

enum OtpPurpose {
  register('register'),
  resetPassword('reset_password');

  const OtpPurpose(this.apiValue);

  final String apiValue;
}

/// What the server tells us after sending a code.
class OtpRequested {
  const OtpRequested({
    required this.maskedPhone,
    required this.expiresIn,
    required this.resendIn,
  });

  final String maskedPhone;
  final int expiresIn;
  final int resendIn;
}

/// Talks to `/auth/*` and `/me`, and owns the stored token.
class AuthRepository {
  AuthRepository({
    required ApiClient api,
    required TokenStore tokenStore,
    required String deviceName,
  }) : _api = api,
       _tokenStore = tokenStore,
       _deviceName = deviceName;

  final ApiClient _api;
  final TokenStore _tokenStore;
  final String _deviceName;

  static final Options _public = Options(
    extra: {AuthInterceptor.skipAuthKey: true},
  );

  Future<OtpRequested> requestOtp(String phone, OtpPurpose purpose) async {
    final response = await _api.post(
      '/auth/otp',
      data: {'phone': phone, 'purpose': purpose.apiValue},
      options: _public,
    );
    final data = response.dataAsMap;

    return OtpRequested(
      maskedPhone: data['phone']?.toString() ?? '',
      expiresIn: (data['expires_in'] as num?)?.toInt() ?? 300,
      resendIn: (data['resend_in'] as num?)?.toInt() ?? 60,
    );
  }

  Future<AuthUser> register({
    required String name,
    required String phone,
    required String password,
    required String otpCode,
  }) async {
    final response = await _api.post(
      '/auth/register',
      data: {
        'name': name,
        'phone': phone,
        'password': password,
        'otp_code': otpCode,
        'device_name': _deviceName,
      },
      options: _public,
    );

    return _startSession(response.dataAsMap);
  }

  Future<AuthUser> login({
    required String phone,
    required String password,
  }) async {
    final response = await _api.post(
      '/auth/login',
      data: {'phone': phone, 'password': password, 'device_name': _deviceName},
      options: _public,
    );

    return _startSession(response.dataAsMap);
  }

  Future<void> resetPassword({
    required String phone,
    required String otpCode,
    required String password,
  }) async {
    await _api.post(
      '/auth/password/reset',
      data: {'phone': phone, 'otp_code': otpCode, 'password': password},
      options: _public,
    );
  }

  /// The signed-in user if the stored token is still valid, otherwise null.
  /// Connectivity problems are rethrown: being offline is not being signed out.
  Future<AuthUser?> restore() async {
    final token = await _tokenStore.read();
    if (token == null || token.isEmpty) return null;

    try {
      final response = await _api.get('/me');
      return AuthUser.fromJson(response.dataAsMap);
    } on ApiException catch (e) {
      if (e.isUnauthenticated || e.code == 'account_suspended') {
        await _tokenStore.clear();
        return null;
      }
      rethrow;
    }
  }

  /// Sends a new profile photo (a file on the phone). The server crops it to a
  /// square and returns the updated account.
  Future<AuthUser> uploadAvatar(String path) async {
    final form = FormData.fromMap({
      'photo': await MultipartFile.fromFile(path, filename: 'perfil.jpg'),
    });
    final response = await _api.post('/me/avatar', data: form);

    return AuthUser.fromJson(response.dataAsMap);
  }

  Future<AuthUser> removeAvatar() async {
    final response = await _api.delete('/me/avatar');

    return AuthUser.fromJson(response.dataAsMap);
  }

  /// Ends the session on this device. The local token is always cleared, even
  /// if the server cannot be reached.
  Future<void> logout() async {
    try {
      await _api.post('/auth/logout');
    } on ApiException {
      // Already signed out on the server, or offline: nothing else to do.
    } finally {
      await _tokenStore.clear();
    }
  }

  Future<AuthUser> _startSession(Map<String, Object?> data) async {
    final token = data['token']?.toString();
    final user = data['user'];

    if (token == null || token.isEmpty || user is! Map) {
      throw const ApiException(
        code: ApiException.invalidResponse,
        message: 'O servidor respondeu de forma inesperada.',
      );
    }

    await _tokenStore.write(token);

    return AuthUser.fromJson(user.map((k, v) => MapEntry(k.toString(), v)));
  }
}

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  final flavor = ref.watch(appFlavorProvider);

  return AuthRepository(
    api: ref.watch(apiClientProvider),
    tokenStore: ref.watch(tokenStoreProvider),
    deviceName: flavor.appName,
  );
});
