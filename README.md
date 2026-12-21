# MoneyFlow – Quản lý tài chính cá nhân

Flutter (iPhone) + FastAPI + PostgreSQL. **Trạng thái hiện tại: Phase 1 (MVP).**

| Hạng mục | Trạng thái |
|---|---|
| Backend: auth JWT, tài khoản, giao dịch (thu/chi/chuyển khoản/hoàn tiền/điều chỉnh), danh mục, ngân sách 70/90/100%, báo cáo, xuất CSV | ✅ có 12 test pytest đang pass |
| Phân loại tự động theo luật + học luật từ chỉnh sửa của người dùng | ✅ |
| Flutter: Dashboard, Giao dịch, Thêm/Sửa, Danh mục, Ngân sách, Báo cáo, Tài khoản, Cài đặt, Dark mode, Face ID | ✍️ đã viết, **chưa được compile** – chạy `flutter analyze` rồi gửi lỗi (nếu có) để sửa |
| Phase 2 (import CSV/Excel), Phase 3 (SePay/webhook, Mock Provider), Phase 4 (AI) | ⏳ chưa làm |

Lưu ý thiết kế: số dư tài khoản luôn tính từ `opening_balance + giao dịch` nên không bao giờ lệch. Chuyển khoản nội bộ và điều chỉnh số dư **không** tính vào thu/chi; hoàn tiền trừ vào chi tiêu của danh mục gốc.

## 1. Chạy Backend

```bash
cd backend
python3 -m venv .venv && source .venv/bin/activate
pip install -r requirements.txt
cp .env.example .env        # sửa SECRET_KEY
export $(grep -v '^#' .env | xargs)
uvicorn app.main:app --host 0.0.0.0 --port 8000 --reload
```
Mở http://localhost:8000/docs để thử API. Bảng và danh mục mặc định được tạo tự động khi khởi động (dev dùng SQLite).

### Database PostgreSQL / Supabase
1. Tạo project Supabase → *Project Settings → Database → Connection string* (dùng **Session pooler**).
2. Đặt `DATABASE_URL=postgresql+psycopg2://USER:PASS@HOST:5432/postgres` trong `.env`.
3. Vào SQL editor bật RLS cho mọi bảng (chặn truy cập trực tiếp qua Supabase REST/anon key):
   ```sql
   do $$ declare t text; begin
     for t in select tablename from pg_tables where schemaname='public' loop
       execute format('alter table public.%I enable row level security', t);
     end loop; end $$;
   ```
   Backend kết nối bằng tài khoản chủ nên không bị RLS chặn; **phân quyền theo `user_id` được thực hiện trong code** và có test cô lập dữ liệu giữa user.
4. Bật backup tự động trong Supabase (hoặc dịch vụ Postgres bạn dùng).

> Hiện chưa dùng Alembic: schema tạo bằng `create_all`. Trước khi sửa schema trên dữ liệu thật hãy thêm Alembic.

### Kiểm thử
```bash
cd backend && pytest -q
```

## 2. Chạy Flutter

Repo chỉ chứa `lib/`, `test/`, `pubspec.yaml`. Tạo phần nền tảng một lần:
```bash
cd mobile
flutter create . --project-name moneyflow --org com.yourname --platforms ios,android
flutter pub get
flutter analyze
flutter test
```
Chạy (backend đang chạy):
```bash
# iOS Simulator
flutter run --dart-define=API_URL=http://localhost:8000
# iPhone thật: dùng IP LAN của máy chạy backend
flutter run --dart-define=API_URL=http://192.168.1.10:8000
```

### Cấu hình iOS bắt buộc (`ios/Runner/Info.plist`)
```xml
<key>NSFaceIDUsageDescription</key>
<string>Dùng Face ID để mở khóa MoneyFlow</string>
<!-- Chỉ khi test qua HTTP trong mạng LAN; production phải dùng HTTPS -->
<key>NSAppTransportSecurity</key>
<dict><key>NSAllowsLocalNetworking</key><true/></dict>
```
Nếu iOS yêu cầu, thêm `NSLocalNetworkUsageDescription`. Với `flutter_secure_storage` cần iOS deployment target ≥ 12.

## 3. Biến môi trường
| Biến | Ý nghĩa |
|---|---|
| `DATABASE_URL` | SQLite (dev) hoặc Postgres |
| `SECRET_KEY` | Khóa ký JWT – **bắt buộc đổi**, dài và ngẫu nhiên |
| `TOKEN_MINUTES` | Thời hạn token (mặc định 30 ngày) |

Flutter không chứa secret nào; token lưu trong Keychain (Secure Storage). Mật khẩu băm PBKDF2-SHA256, không bao giờ ghi vào log.

## 4. Triển khai backend
Dùng bất kỳ cloud có HTTPS (Render, Railway, Fly.io, VPS + Caddy/Nginx). Lệnh khởi động:
`uvicorn app.main:app --host 0.0.0.0 --port $PORT`. Đặt biến môi trường trên dashboard của dịch vụ, rồi build app với `--dart-define=API_URL=https://api.ten-mien-cua-ban.com`. Nên giới hạn CORS về domain của bạn trước khi production (hiện đang `*` cho dev).

## 5. Build iOS, cài lên iPhone
Cần máy Mac + Xcode.
1. `open ios/Runner.xcworkspace` → Runner → *Signing & Capabilities* → chọn Team (Apple ID), đặt Bundle Identifier duy nhất.
2. **Cài trực tiếp (miễn phí):** cắm iPhone, bật Developer Mode, chọn thiết bị, nhấn Run. Bản cài bằng Apple ID miễn phí hết hạn sau 7 ngày.
3. **TestFlight** (cần Apple Developer Program, ~99 USD/năm):
   ```bash
   flutter build ipa --release --dart-define=API_URL=https://api.ten-mien-cua-ban.com
   ```
   Mở `build/ios/archive/Runner.xcarchive` trong Xcode → *Distribute App → App Store Connect → Upload*. Trên App Store Connect: tạo app cùng Bundle ID → tab TestFlight → chờ xử lý build → thêm bạn làm Internal Tester → cài app TestFlight trên iPhone và nhận build.
4. App Store: điền metadata, ảnh chụp, chính sách quyền riêng tư (ứng dụng tài chính cần mô tả dữ liệu thu thập) rồi *Submit for Review*.

## 6. Cấu trúc
```
backend/app/{api,services,models.py,schemas.py,security.py}   tests/
mobile/lib/{core,state,screens}   test/
```

## MoneyFlow Web (Giai đoạn 1)

Frontend React + TypeScript nằm trong thư mục `web/`, kết nối trực tiếp FastAPI hiện có.

### Chạy trên Windows PowerShell

1. Cài Node.js LTS (khuyến nghị Node 20 trở lên).
2. Mở PowerShell tại thư mục `moneyflow\web`.
3. Tạo file môi trường: `Copy-Item .env.example .env.local`.
4. Giữ `VITE_API_URL=http://127.0.0.1:8000` khi backend chạy trên cùng máy.
5. Cài dependencies: `npm install`.
6. Chạy frontend: `npm run dev` rồi mở `http://localhost:5173`.
7. Kiểm tra bản production: `npm run build`; chạy thử bằng `npm run preview`.

Backend cần chạy tại `http://127.0.0.1:8000`. Frontend gửi request tới prefix `/api/v1`, token JWT được lưu trong localStorage của trình duyệt. Không đặt secret ngân hàng hoặc SePay trong biến `VITE_*`.

### Ghi chú giai đoạn 1

- Đã thêm giao diện đăng nhập/đăng ký, tổng quan, giao dịch, thêm giao dịch, danh mục, ngân sách, báo cáo, tài khoản và cài đặt.
- Dashboard làm mới dữ liệu giao dịch định kỳ 15 giây.
- PWA manifest, icon, viewport-fit=cover và safe-area iPhone đã được cấu hình.
- Backend hiện tại chưa có API xóa/sửa danh mục và chưa có endpoint sync log, lọc source, hay thao tác phân loại giao dịch thành transfer. Các chức năng đó không được giả lập ở frontend; sẽ cần bổ sung backend có test ở giai đoạn phù hợp.
- Giao diện SePay hiện chỉ thể hiện trạng thái chưa kết nối; chưa có webhook ở giai đoạn 1.

## MoneyFlow Web (Giai đoạn 1)

Frontend React + TypeScript nằm trong thư mục `web/`, kết nối trực tiếp FastAPI hiện có.

### Chạy trên Windows PowerShell

1. Cài Node.js LTS (khuyến nghị Node 20 trở lên).
2. Mở PowerShell tại thư mục `moneyflow\web`.
3. Tạo file môi trường: `Copy-Item .env.example .env.local`.
4. Giữ `VITE_API_URL=http://127.0.0.1:8000` khi backend chạy trên cùng máy.
5. Cài dependencies: `npm install`.
6. Chạy frontend: `npm run dev` rồi mở `http://localhost:5173`.
7. Kiểm tra bản production: `npm run build`; chạy thử bằng `npm run preview`.

Backend cần chạy tại `http://127.0.0.1:8000`. Frontend gửi request tới prefix `/api/v1`, token JWT được lưu trong localStorage của trình duyệt. Không đặt secret ngân hàng hoặc SePay trong biến `VITE_*`.

### Ghi chú giai đoạn 1

- Đã thêm giao diện đăng nhập/đăng ký, tổng quan, giao dịch, thêm giao dịch, danh mục, ngân sách, báo cáo, tài khoản và cài đặt.
- Dashboard làm mới dữ liệu giao dịch định kỳ 15 giây.
- PWA manifest, icon, viewport-fit=cover và safe-area iPhone đã được cấu hình.
- Backend hiện tại chưa có API xóa/sửa danh mục và chưa có endpoint sync log, lọc source, hay thao tác phân loại giao dịch thành transfer. Các chức năng đó không được giả lập ở frontend; sẽ cần bổ sung backend có test ở giai đoạn phù hợp.
- Giao diện SePay hiện chỉ thể hiện trạng thái chưa kết nối; chưa có webhook ở giai đoạn 1.
#   m o n n e y F l o w  
 #   m o n n e y F l o w  
 