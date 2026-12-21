import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api.dart';
import '../core/theme.dart';
import '../state/auth.dart';
import 'common.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});
  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _pass = TextEditingController();
  final _name = TextEditingController();
  bool _register = false, _busy = false, _hide = true;

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      final a = ref.read(authProvider.notifier);
      if (_register) {
        await a.register(_email.text.trim(), _pass.text, _name.text.trim());
      } else {
        await a.login(_email.text.trim(), _pass.text);
      }
    } catch (e) {
      if (mounted) snack(context, errMsg(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Form(
              key: _form,
              child: Column(children: [
                Container(
                  width: 72, height: 72,
                  decoration: BoxDecoration(color: navy, borderRadius: BorderRadius.circular(20)),
                  child: const Icon(Icons.account_balance_wallet, color: emerald, size: 38),
                ),
                const SizedBox(height: 16),
                const Text('MoneyFlow', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text('Quản lý tài chính cá nhân', style: TextStyle(color: Colors.grey.shade600)),
                const SizedBox(height: 32),
                if (_register) ...[
                  TextFormField(
                      controller: _name,
                      decoration: const InputDecoration(labelText: 'Tên hiển thị')),
                  const SizedBox(height: 12),
                ],
                TextFormField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  decoration: const InputDecoration(labelText: 'Email'),
                  validator: (v) =>
                      (v == null || !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v.trim()))
                          ? 'Email không hợp lệ'
                          : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _pass,
                  obscureText: _hide,
                  autofillHints: const [AutofillHints.password],
                  decoration: InputDecoration(
                    labelText: 'Mật khẩu',
                    suffixIcon: IconButton(
                        icon: Icon(_hide ? Icons.visibility : Icons.visibility_off),
                        onPressed: () => setState(() => _hide = !_hide)),
                  ),
                  validator: (v) => (v == null || v.length < 8) ? 'Tối thiểu 8 ký tự' : null,
                ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: _busy ? null : _submit,
                  child: _busy
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                      : Text(_register ? 'Tạo tài khoản' : 'Đăng nhập'),
                ),
                TextButton(
                  onPressed: () => setState(() => _register = !_register),
                  child: Text(_register ? 'Đã có tài khoản? Đăng nhập' : 'Chưa có tài khoản? Đăng ký'),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class LockedScreen extends ConsumerWidget {
  const LockedScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        body: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.lock, size: 56),
            const SizedBox(height: 16),
            const Text('MoneyFlow đã khóa'),
            const SizedBox(height: 16),
            FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: const Size(200, 48)),
              onPressed: () => ref.read(authProvider.notifier).unlock(),
              icon: const Icon(Icons.face),
              label: const Text('Mở khóa'),
            ),
            TextButton(
                onPressed: () => ref.read(authProvider.notifier).logout(),
                child: const Text('Đăng xuất')),
          ]),
        ),
      );
}

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});
  @override
  Widget build(BuildContext context) => const Scaffold(body: Center(child: CircularProgressIndicator()));
}
