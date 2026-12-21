import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/api.dart';

enum AuthStatus { unknown, out, locked, signedIn }

const faceIdPrefKey = 'face_id_enabled';

class AuthNotifier extends StateNotifier<AuthStatus> {
  AuthNotifier() : super(AuthStatus.unknown) {
    onUnauthorized = logout;
    _init();
  }

  final _auth = LocalAuthentication();

  Future<void> _init() async {
    final token = await readToken();
    if (token == null) {
      state = AuthStatus.out;
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(faceIdPrefKey) ?? false) {
      state = AuthStatus.locked;
      await unlock();
    } else {
      state = AuthStatus.signedIn;
    }
  }

  Future<bool> deviceSupportsBiometrics() async {
    try {
      return await _auth.isDeviceSupported() && await _auth.canCheckBiometrics;
    } catch (_) {
      return false;
    }
  }

  Future<void> unlock() async {
    try {
      final ok = await _auth.authenticate(
        localizedReason: 'Mở khóa MoneyFlow',
        options: const AuthenticationOptions(biometricOnly: false, stickyAuth: true),
      );
      if (ok) state = AuthStatus.signedIn;
    } catch (_) {
      // giữ trạng thái locked, người dùng có thể thử lại
    }
  }

  Future<void> _authenticate(String path, Map<String, dynamic> body) async {
    final r = await dio.post(path, data: body);
    await saveToken(r.data['access_token'] as String);
    state = AuthStatus.signedIn;
  }

  Future<void> login(String email, String password) =>
      _authenticate('/auth/login', {'email': email, 'password': password});

  Future<void> register(String email, String password, String name) =>
      _authenticate('/auth/register', {'email': email, 'password': password, 'display_name': name});

  Future<void> logout() async {
    await clearToken();
    state = AuthStatus.out;
  }
}

final authProvider = StateNotifierProvider<AuthNotifier, AuthStatus>((ref) => AuthNotifier());
