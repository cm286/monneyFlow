/// Đổi bằng: flutter run --dart-define=API_URL=http://192.168.1.10:8000
/// (iPhone thật phải dùng IP LAN của máy chạy backend, không dùng localhost)
const apiUrl = String.fromEnvironment('API_URL', defaultValue: 'http://localhost:8000');
const apiPrefix = '/api/v1';
