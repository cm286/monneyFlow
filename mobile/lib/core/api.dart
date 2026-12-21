import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'config.dart';

const storage = FlutterSecureStorage();
const _tokenKey = 'access_token';

Future<String?> readToken() => storage.read(key: _tokenKey);
Future<void> saveToken(String t) => storage.write(key: _tokenKey, value: t);
Future<void> clearToken() => storage.delete(key: _tokenKey);

/// Gọi khi API trả 401 (token hết hạn) để buộc đăng xuất.
void Function()? onUnauthorized;

final dio = Dio(BaseOptions(
  baseUrl: '$apiUrl$apiPrefix',
  connectTimeout: const Duration(seconds: 10),
  receiveTimeout: const Duration(seconds: 20),
))
  ..interceptors.add(InterceptorsWrapper(
    onRequest: (o, h) async {
      final t = await readToken();
      if (t != null) o.headers['Authorization'] = 'Bearer $t';
      h.next(o);
    },
    onError: (e, h) {
      final isAuthCall = e.requestOptions.path.startsWith('/auth/');
      if (e.response?.statusCode == 401 && !isAuthCall) onUnauthorized?.call();
      h.next(e);
    },
  ));

/// Chuyển lỗi Dio thành thông điệp tiếng Việt cho người dùng.
String errMsg(Object e) {
  if (e is DioException) {
    final d = e.response?.data;
    if (d is Map && d['detail'] != null) {
      final detail = d['detail'];
      if (detail is String) return detail;
      if (detail is List && detail.isNotEmpty) {
        final first = detail.first;
        return first is Map ? (first['msg'] ?? 'Dữ liệu không hợp lệ').toString() : 'Dữ liệu không hợp lệ';
      }
    }
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.connectionError:
        return 'Không kết nối được máy chủ. Kiểm tra mạng và địa chỉ API.';
      default:
        return 'Có lỗi xảy ra (${e.response?.statusCode ?? 'không rõ'}).';
    }
  }
  return 'Có lỗi xảy ra.';
}
